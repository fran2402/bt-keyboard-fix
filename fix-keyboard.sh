#!/usr/bin/env bash
# Reconnects a Bluetooth keyboard on Arch Linux without needing any typing.
# Only the Bluetooth keyboard itself is ever asked for input (a pairing code).

SCAN_SECONDS=${SCAN_SECONDS:-120}
HOLD_SECONDS=${HOLD_SECONDS:-60}
AGENT_PID=

# Started by tapping the file: reopen in a terminal so the pairing code is visible.
if [ ! -t 1 ] && [ -z "$KB_FIX_CHILD" ] && [ -f "$0" ]; then
    export KB_FIX_CHILD=1
    self=$(realpath "$0")
    for t in "xdg-terminal-exec" "konsole -e" "kgx --" "ptyxis --" "gnome-terminal --" \
             "kitty" "foot" "alacritty -e" "xfce4-terminal -x" "xterm -e"; do
        # $t is split on purpose: program name, then its option.
        command -v "${t%% *}" >/dev/null && exec $t bash "$self"
    done
fi

say() { printf '\n\033[1;36m==> %s\033[0m\n' "$*"; }
bt()  { timeout 20 bluetoothctl "$@" </dev/null 2>/dev/null; }
has() { bt info "$1" | grep -q "$2"; }
name_of() { bt info "$1" | sed -n 's/^[[:space:]]*Name: //p' | head -n1; }

finish() {
    if [ -n "$AGENT_PID" ]; then
        { echo "scan off"; echo quit; } >&3 2>/dev/null
        exec 3>&-
        wait "$AGENT_PID" 2>/dev/null
    fi
    say "$1"
    echo "This window closes in $HOLD_SECONDS seconds."
    sleep "$HOLD_SECONDS"
    exit "$2"
}

keyboards() {
    local mac
    bt devices | awk '$1 == "Device" {print $2}' | while read -r mac; do
        has "$mac" 'Icon: input-keyboard' && echo "$mac"
    done
}

wait_connected() {
    local i
    for i in 1 2 3 4 5 6 7 8; do
        has "$1" 'Connected: yes' && return 0
        sleep 1
    done
    return 1
}

prepare() {
    if ! command -v bluetoothctl >/dev/null; then
        say "Installing the Bluetooth tools (needs your password)"
        sudo pacman -S --needed --noconfirm bluez bluez-utils ||
            finish "Could not install bluez and bluez-utils." 1
    fi
    if ! systemctl is-active --quiet bluetooth; then
        say "Starting the Bluetooth service (needs your password)"
        sudo systemctl enable --now bluetooth ||
            finish "Could not start the Bluetooth service." 1
        sleep 3
    fi
    rfkill unblock bluetooth 2>/dev/null
    sleep 1
    bt list | grep -q Controller ||
        finish "No Bluetooth adapter found. This is a driver or firmware problem on the tablet, not the keyboard." 1
    bt power on >/dev/null
    sleep 1
    bt show | grep -q 'Powered: yes' || finish "Bluetooth would not switch on." 1
}

main() {
    local mac fifo end cmd found=

    say "Switching Bluetooth on"
    prepare

    say "Trying keyboards that are already saved"
    for mac in $(keyboards); do
        has "$mac" 'Paired: yes' || continue
        bt connect "$mac" >/dev/null
        if wait_connected "$mac"; then
            bt trust "$mac" >/dev/null
            finish "Connected: $(name_of "$mac"). You can type now." 0
        fi
    done

    # None of them answered, so these entries are stale.
    for mac in $(keyboards); do
        echo "Removing old entry $mac"
        bt remove "$mac" >/dev/null
    done

    # One long session, so the pairing agent stays registered. Its output goes
    # straight to this window, which is where the pairing code is shown.
    fifo=$(mktemp -u) && mkfifo "$fifo" || finish "Could not create a temporary file." 1
    bluetoothctl <"$fifo" &
    AGENT_PID=$!
    exec 3>"$fifo"
    rm -f "$fifo"
    # bluetoothctl ignores commands sent before it has reached the service.
    sleep 3
    for cmd in "agent KeyboardDisplay" "default-agent" "scan on"; do
        echo "$cmd" >&3
        sleep 1
    done

    say "PUT THE KEYBOARD IN PAIRING MODE NOW (its light should blink quickly)"
    end=$((SECONDS + SCAN_SECONDS))
    while [ "$SECONDS" -lt "$end" ]; do
        for mac in $(keyboards); do
            # RSSI is only listed for devices heard during this scan.
            has "$mac" 'RSSI:' && { found=$mac; break 2; }
        done
        sleep 2
    done
    [ -n "$found" ] || finish "No keyboard found. Put it in pairing mode and run this again." 1

    echo "scan off" >&3
    sleep 1
    say "Found $(name_of "$found") ($found), pairing"
    say "IF A CODE APPEARS BELOW: type it on the Bluetooth keyboard and press Enter"
    echo "pair $found" >&3

    end=$((SECONDS + 60))
    while [ "$SECONDS" -lt "$end" ]; do
        if has "$found" 'Paired: yes'; then
            bt trust "$found" >/dev/null
            has "$found" 'Connected: yes' || bt connect "$found" >/dev/null
            wait_connected "$found" &&
                finish "Connected: $(name_of "$found"). You can type now." 0
            finish "Paired, but it did not connect. Switch the keyboard off and on again." 1
        fi
        sleep 1
    done
    finish "Pairing failed. Put the keyboard in pairing mode and run this again." 1
}

main
