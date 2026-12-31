# tft-setup

A shell script that sets up a 3.5" SPI touchscreen (ILI9486 display, XPT2046/ADS7846 touch) on a Raspberry Pi 5.

<img width="1200" height="1600" alt="RPI-tft" src="https://github.com/user-attachments/assets/7b403cc3-8d70-49fb-83df-408760a3cca1" />

<img width="1200" height="1600" alt="tft" src="https://github.com/user-attachments/assets/b9d17cd0-46f9-4ec3-9759-0768a4182524" />



## ⚠️ Warning: this script modifies your operating system

⚠️ The script runs with root privileges and changes system files. Read it before you run it and use it at your own risk.

⚠️ **Limited testing.** The calibration app and the landscape setting have not been tested with this script.

⚠️ **Back up your SD card first.** A faulty configuration or an interrupted update can leave the system unbootable.

## What the script changes

| Target | Change |
| --- | --- |
| Installed packages | Runs `apt-get update` and `apt-get full-upgrade -y` (upgrades the whole system without asking) and installs `wlr-randr`, `git` and `python3-tk` |
| `/boot/firmware/config.txt` | Creates a timestamped backup, re-enables `vc4-kms-v3d` if commented out, removes existing `dtoverlay=piscreen` lines, enables SPI and adds the display overlay |
| `/usr/share/X11/xorg.conf.d/` | If `45-evdev.conf` exists and `10-evdev.conf` does not, renames it back and removes the `InvertX`/`InvertY` options |
| `~/.config/labwc/rc.xml` | Maps the touch input to the SPI display |
| `~/.config/labwc/autostart` | Sets the display to 30 Hz after login |
| `/etc/udev/rules.d/99-tft-touch.rules` | Written by the calibration app or the `touch` command; reset on each install to flip the vertical axis |
| `/opt/tft-calibrate/` and application menu | Installs the calibration app |
| User groups | Adds your user to the `input` group |

## Further risks

⚠️ The calibration app is third-party code downloaded from GitHub. It uses `sudo` to write the udev rule.


⚠️ The full upgrade can change the behavior of other software on your Pi.

⚠️ A display with a different controller will not work with this script.

⚠️ Mounting the display on the wrong GPIO pins can damage the display or the Pi. Power off the Pi before attaching it.

⚠️ A higher SPI speed than the default can cause display errors.

## Requirements

- Raspberry Pi 5
- Raspberry Pi OS Bookworm or Trixie with desktop (labwc, Wayland)
- Internet connection

## Usage

```bash
sudo bash tft-setup.sh
sudo reboot
```

Then open **Touch Calibration** from the application menu, tap the nine crosses and reboot. If the picture is upside down, set `ROTATE=180` in the script, install again and recalibrate.

As a manual alternative, try the values 1 to 6 and reboot after each:

```bash
sudo bash tft-setup.sh touch 2
sudo reboot
```

## Removal

```bash
sudo bash tft-setup.sh remove
sudo reboot
```

⚠️ Removal is only partial. It deletes the added display settings, the touch mapping and the udev rule. It does **not** undo the system upgrade, uninstall `wlr-randr`, `git` or `python3-tk`, remove your user from the `input` group, or revert the changes to `vc4-kms-v3d`, old `piscreen` lines or the X11 files. A copy of the old `config.txt` is stored next to the original as `config.txt.bak-<timestamp>`.

## Credits

The calibration app is `calibrate.py` from [ukbodypilot/mhs35-trixie](https://github.com/ukbodypilot/mhs35-trixie) (MIT license).

I made this with Claude AI because many sellers of this product giving you a old installation guide that mostly doesnt work anymore, i tested this shell script at my own device an it worked.
