# bt-keyboard-fix

Reconnects a Bluetooth keyboard on Arch Linux when you have no other way to type.

**[Download fix-keyboard.tar.gz](https://github.com/fran2402/bt-keyboard-fix/releases/latest/download/fix-keyboard.tar.gz)** (recommended: stays executable)
or **[fix-keyboard.sh](https://github.com/fran2402/bt-keyboard-fix/releases/latest/download/fix-keyboard.sh)**

1. Extract the archive in the file manager.
2. Tap `fix-keyboard.sh` and choose Execute / Run (GNOME: long-press, then "Run as a Program").
3. Put the keyboard in pairing mode when the window says so.
4. If a code appears, type it on the Bluetooth keyboard and press Enter.

If you downloaded the plain `.sh`, first allow it to run: Properties > Permissions > Executable.

Or in a terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/fran2402/bt-keyboard-fix/main/fix-keyboard.sh | bash
```

## What it does

It switches Bluetooth on and tries the saved keyboards. If none connects, it **removes the saved
keyboard pairings** and pairs the first keyboard it finds in pairing mode, so keep other keyboards
out of pairing mode. Other Bluetooth devices are left alone. It asks for your password only if the
Bluetooth tools are missing or the service is not running.
