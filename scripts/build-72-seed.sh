#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${OUT:-$REPO_ROOT/out}"
DIST="${DIST:-$REPO_ROOT/prebuilt}"
BASE_SEED="${BASE_SEED:-$DIST/galaga-7.2-alpine-seed.tar.gz}"
RUNTIME="${RUNTIME:-$DIST/galaga-72-runtime.tar.gz}"
WORK="$OUT/seed72-root"
mkdir -p "$OUT" "$DIST"

test -f "$BASE_SEED" || { echo "Missing $BASE_SEED"; exit 1; }
test -f "$RUNTIME" || { echo "Missing $RUNTIME"; exit 1; }

rm -rf "$WORK"
mkdir -p "$WORK"
tar -xzf "$BASE_SEED" -C "$WORK"
rm -rf "$WORK/lib/modules"/*
tar -xzf "$RUNTIME" -C "$WORK"

cat > "$WORK/root/setup-alpine-phosh.sh" << 'EOF'
#!/bin/sh
set -eux

PIN="${GALAGA_PIN:-1234}"
rm -f /etc/resolv.conf
printf "nameserver 1.1.1.1\nnameserver 8.8.8.8\n" > /etc/resolv.conf
chmod 644 /etc/resolv.conf

cat > /etc/apk/repositories << 'REPOEOF'
http://dl-cdn.alpinelinux.org/alpine/edge/main
http://dl-cdn.alpinelinux.org/alpine/edge/community
http://dl-cdn.alpinelinux.org/alpine/edge/testing
REPOEOF

apk update
apk add --no-cache \
  ca-certificates alpine-base openrc eudev udev-init-scripts-openrc dbus dbus-openrc \
  elogind elogind-openrc polkit-elogind polkit-openrc openrc-settingsd openrc-settingsd-openrc \
  udisks2 udisks2-openrc bash shadow doas linux-pam python3 libgpiod \
  iproute2 iw wireless-regdb wpa_supplicant networkmanager networkmanager-wifi networkmanager-openrc \
  modemmanager modemmanager-openrc bluez bluez-openrc chrony chrony-openrc dropbear dropbear-openrc \
  alsa-utils alsa-ucm-conf pipewire pipewire-openrc wireplumber wireplumber-openrc \
  pipewire-pulse pipewire-alsa pipewire-spa-bluez pipewire-tools pulseaudio-utils \
  mesa-dri-gallium mesa-egl mesa-gles \
  phosh phoc squeekboard tinydm tinydm-openrc xdg-user-dirs grim \
  gnome-control-center gnome-console nautilus firefox

echo "galaga-alpine" > /etc/hostname
touch /etc/galaga-openrc

for grp in wheel video audio input plugdev netdev bluetooth dialout seat; do
  getent group "$grp" >/dev/null 2>&1 || addgroup "$grp"
done

if ! id alpine >/dev/null 2>&1; then
  adduser -D -s /bin/bash -g "Nothing CMF Phone 2 Pro" alpine
fi
echo "alpine:$PIN" | chpasswd
echo "root:$PIN" | chpasswd
for grp in wheel video audio input plugdev netdev bluetooth dialout seat; do
  addgroup alpine "$grp" 2>/dev/null || true
done

chmod 4755 /sbin/unix_chkpwd 2>/dev/null || true
chmod 4755 /usr/libexec/polkit-agent-helper-1 2>/dev/null || true

mkdir -p /etc/doas.d
printf 'permit persist :wheel\npermit nopass root\n' > /etc/doas.d/doas.conf
chmod 600 /etc/doas.d/doas.conf

mkdir -p /etc/pam.d /etc/elogind/logind.conf.d /etc/tinydm.d/env-wayland.d \
  /etc/wireplumber/wireplumber.conf.d /etc/NetworkManager/conf.d /etc/modules-load.d

cat > /etc/pam.d/autologin << 'PAMEOF'
auth     sufficient pam_permit.so
account  required   pam_unix.so
session  required   pam_unix.so
session  required   pam_elogind.so
session  optional   pam_gnome_keyring.so auto_start
PAMEOF

cat > /etc/pam.d/phosh << 'PAMEOF'
auth     required   pam_unix.so nullok
auth     optional   pam_gnome_keyring.so
account  required   pam_unix.so
password required   pam_unix.so
session  required   pam_unix.so
session  optional   pam_elogind.so
session  optional   pam_gnome_keyring.so auto_start
PAMEOF
cp /etc/pam.d/phosh /etc/pam.d/login

cat > /etc/elogind/logind.conf.d/10-galaga.conf << 'ELOGEOF'
[Login]
HandlePowerKey=ignore
HandleSuspendKey=ignore
HandleHibernateKey=ignore
ELOGEOF

cat > /etc/machine-info << 'MIEOF'
PRETTY_HOSTNAME="Nothing CMF Phone 2 Pro"
CHASSIS="handset"
HARDWARE_VENDOR="Nothing"
HARDWARE_MODEL="CMF Phone 2 Pro (galaga)"
MIEOF

UID_ALPINE=$(id -u alpine)
sed -i "s/^#* *AUTOLOGIN_UID=.*/AUTOLOGIN_UID=$UID_ALPINE/" /etc/conf.d/tinydm
tinydm-set-session -f -s /usr/share/wayland-sessions/phosh.desktop
cat > /etc/tinydm.d/env-wayland.d/10-galaga.conf << 'TDMEOF'
export HOME=/home/alpine
export USER=alpine
export LOGNAME=alpine
export XDG_DATA_DIRS=/usr/local/share:/usr/share
export XDG_CONFIG_DIRS=/etc/xdg
export WLR_BACKENDS=drm,libinput
export WLR_RENDERER=gles2
export MOZ_ENABLE_WAYLAND=1
TDMEOF

sed -i '/^export HOME=\/root$/d' /etc/profile
sed -i 's|^tty1::respawn:/sbin/getty 38400 tty1|#tty1::respawn:/sbin/getty 38400 tty1|' /etc/inittab

cat > /etc/fstab << 'FSTABEOF'
/dev/mmcblk0p1  /       ext4    rw,noatime              0 1
tmpfs           /tmp    tmpfs   defaults,nosuid,nodev   0 0
FSTABEOF

# Extract Wi-Fi & Modem NVRAM read-only from stock UFS partitions if present
/usr/local/bin/galaga-extract-nvram.py || true

for s in devfs dmesg udev udev-trigger udev-settle cgroups galaga-usb; do rc-update add "$s" sysinit 2>/dev/null || true; done
for s in modules sysctl hostname bootmisc root localmount loopback hwclock seedrng; do rc-update add "$s" boot 2>/dev/null || true; done
for s in dbus elogind polkit openrc-settingsd udisks2 networkmanager bluetooth chronyd dropbear galaga-audio galaga-modem modemmanager tinydm; do rc-update add "$s" default 2>/dev/null || true; done
for s in killprocs mount-ro savecache; do rc-update add "$s" shutdown 2>/dev/null || true; done

depmod -a 2>/dev/null || true
echo "=== GALAGA 7.2 ALPINE + PHOSH READY ON /dev/mmcblk0p1! ==="
EOF
chmod 0755 "$WORK/root/setup-alpine-phosh.sh"

tar -czf "$DIST/galaga-7.2-alpine-seed.tar.gz" -C "$WORK" .
rm -rf "$WORK"
ls -lh "$DIST/galaga-7.2-alpine-seed.tar.gz"
