#!/usr/bin/env bash
set -euo pipefail

SPEED=18000000
ROTATE=0

CONFIG=/boot/firmware/config.txt
UDEV=/etc/udev/rules.d/99-tft-touch.rules
START="# >>> tft-setup >>>"
END="# <<< tft-setup <<<"

die() { echo "ERROR: $*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Please run with sudo."
[[ -f $CONFIG ]] || die "$CONFIG not found."

TARGET_USER=${SUDO_USER:-}
[[ -n $TARGET_USER && $TARGET_USER != root ]] || die "Please run with sudo as a regular user."
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
LABWC=$TARGET_HOME/.config/labwc

remove_block() {
  [[ -f $1 ]] && sed -i "/tft-setup >>>/,/tft-setup <<</d" "$1"
  return 0
}

set_touch() {
  local m
  case $1 in
    1) m="1 0 0 0 1 0" ;;
    2) m="-1 0 1 0 -1 1" ;;
    3) m="-1 0 1 0 1 0" ;;
    4) m="1 0 0 0 -1 1" ;;
    5) m="0 1 0 1 0 0" ;;
    6) m="0 -1 1 -1 0 1" ;;
    *) die "Please enter a number from 1 to 6." ;;
  esac
  echo "ACTION==\"add|change\", KERNEL==\"event*\", ATTRS{name}==\"ADS7846 Touchscreen\", ENV{LIBINPUT_CALIBRATION_MATRIX}=\"$m\"" > "$UDEV"
  udevadm control --reload-rules
}

case ${1:-install} in
  touch)
    set_touch "${2:-}"
    echo "Saved. Now reboot: sudo reboot"
    exit 0
    ;;
  remove)
    remove_block "$CONFIG"
    remove_block "$LABWC/autostart"
    [[ -f $LABWC/rc.xml ]] && sed -i '/ADS7846 Touchscreen/d' "$LABWC/rc.xml"
    rm -rf "$UDEV" /opt/tft-calibrate /usr/share/applications/tft-calibrate.desktop
    echo "Removed. Now reboot: sudo reboot"
    exit 0
    ;;
  install) ;;
  *) die "Unknown command: $1" ;;
esac

echo "==> Updating system"
apt-get update
apt-get full-upgrade -y
apt-get install -y wlr-randr git python3-tk

[[ -f /boot/firmware/overlays/piscreen.dtbo ]] || die "Overlay 'piscreen' is missing."

echo "==> Editing config.txt"
cp "$CONFIG" "$CONFIG.bak-$(date +%Y%m%d-%H%M%S)"
remove_block "$CONFIG"
sed -i 's/^#\s*\(dtoverlay=vc4-kms-v3d.*\)$/\1/' "$CONFIG"
sed -i '/^dtoverlay=piscreen/d' "$CONFIG"
cat >> "$CONFIG" <<EOF
$START
[all]
dtparam=spi=on
dtoverlay=piscreen,drm,speed=$SPEED,rotate=$ROTATE
$END
EOF

X=/usr/share/X11/xorg.conf.d
if [[ -f $X/45-evdev.conf && ! -f $X/10-evdev.conf ]]; then
  cp "$X/45-evdev.conf" "$TARGET_HOME/45-evdev.conf.bak"
  mv "$X/45-evdev.conf" "$X/10-evdev.conf"
  sed -i '/Identifier "evdev touchscreen catchall"/,/EndSection/{/Option "Invert[XY]"/d}' "$X/10-evdev.conf"
fi

echo "==> Configuring desktop"
install -d -o "$TARGET_USER" -g "$(id -gn "$TARGET_USER")" "$TARGET_HOME/.config" "$LABWC"

TOUCH='  <touch deviceName="ADS7846 Touchscreen" mapToOutput="SPI-1" />'
RC=$LABWC/rc.xml
if [[ ! -f $RC ]]; then
  printf '<?xml version="1.0"?>\n<openbox_config xmlns="http://openbox.org/3.4/rc">\n%s\n</openbox_config>\n' "$TOUCH" > "$RC"
elif ! grep -q 'ADS7846 Touchscreen' "$RC"; then
  sed -i "s#</\(openbox_config\|labwc_config\)>#$TOUCH\n&#" "$RC"
fi

remove_block "$LABWC/autostart"
cat >> "$LABWC/autostart" <<'EOF'
# >>> tft-setup >>>
(sleep 3
 m=$(wlr-randr | awk '/^SPI-1/{f=1;next} /^[^ ]/{f=0} f && /current/{print $1; exit}')
 [ -n "$m" ] && wlr-randr --output SPI-1 --custom-mode "${m}@30Hz") &
# <<< tft-setup <<<
EOF
chown "$TARGET_USER": "$RC" "$LABWC/autostart"

echo "==> Installing touch calibration app"
APP=/opt/tft-calibrate
TMP=$(mktemp -d)
git clone -q https://github.com/ukbodypilot/mhs35-trixie "$TMP"
git -C "$TMP" checkout -q ecda57880d01b126429a33b61c4381f215c10ff0
install -D -m755 "$TMP/calibrate.py" "$APP/calibrate.py"
install -m644 "$TMP/LICENSE" "$APP/LICENSE"
rm -rf "$TMP"
sed -i "s#^RULE_PATH = .*#RULE_PATH = '$UDEV'#" "$APP/calibrate.py"
set_touch 4
usermod -aG input "$TARGET_USER"
cat > /usr/share/applications/tft-calibrate.desktop <<EOF
[Desktop Entry]
Type=Application
Name=Touch Calibration
Exec=sh -c "python3 $APP/calibrate.py; echo Press Enter to close; read x"
Terminal=true
Categories=Settings;
EOF

echo
echo "Done. Now reboot: sudo reboot"
echo "Then open Preferences > Touch Calibration, and reboot again."
