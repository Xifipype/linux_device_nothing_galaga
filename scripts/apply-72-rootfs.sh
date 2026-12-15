#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${DIST:-$REPO_ROOT/prebuilt}"
TAR="$DIST/galaga-72-runtime.tar.gz"
test -f "$TAR" || { echo "Missing $TAR! Run scripts/pack-72.sh first."; exit 1; }

USB_IF=$(ip -br link | awk '/^(enx|enp0s26|usb)/{print $1; exit}')
if [ -n "${USB_IF:-}" ]; then
  sudo ip addr replace 172.16.42.2/24 dev "$USB_IF"
  sudo ip link set "$USB_IF" up
fi

echo "=== 1. PUSHING COMPLETE GALAGA 7.2 RUNTIME & CONFIGS TO PHONE ==="
cat "$TAR" | ssh -o StrictHostKeyChecking=no root@172.16.42.1 '
set -e
tar -xzf - -C /
chown -R 0:0 /lib/modules /usr/share/alsa/ucm2 /etc/modprobe.d /etc/modules-load.d \
  /etc/NetworkManager /etc/xdg/autostart /usr/local/lib/galaga-modem /usr/local/bin /etc/init.d
depmod -a

echo "=== 2. FIX DNS & NETWORKMANAGER ==="
rm -f /etc/resolv.conf
printf "nameserver 1.1.1.1\nnameserver 8.8.8.8\n" > /etc/resolv.conf
chmod 644 /etc/resolv.conf
if ip route show dev wlan0 2>/dev/null | grep -q "^default"; then
  ip route del default via 172.16.42.2 dev usb0 2>/dev/null || true
fi
rc-service networkmanager restart || true
sleep 2
cat /etc/resolv.conf
nslookup dl-cdn.alpinelinux.org || true

echo "=== 3. ENABLE OPENRC SERVICES & PERMISSIONS ==="
chmod 4755 /sbin/unix_chkpwd 2>/dev/null || true
chmod 4755 /usr/libexec/polkit-agent-helper-1 2>/dev/null || true
rc-update add galaga-audio default 2>/dev/null || true
rc-update add galaga-modem default 2>/dev/null || true
rc-update add bluetooth default 2>/dev/null || true
rc-update add networkmanager default 2>/dev/null || true
rc-update add dropbear default 2>/dev/null || true
rc-update add tinydm default 2>/dev/null || true
rc-service galaga-audio restart || true
rc-service galaga-modem restart || true

echo "=== 4. TEST BOTTOM LOUDSPEAKER (TFA9873 hw:0,2) ==="
timeout 2 speaker-test -D hw:0,2 -c 2 -r 48000 -F S32_LE -t sine -f 600 2>&1 || true
dmesg | grep -i tfa9873 | tail -n 8 || true

echo "=== 5. RESET WIREPLUMBER DEFAULTS & RESTART PIPEWIRE IN PHOSH ==="
rm -rf /home/alpine/.local/state/wireplumber
PHOSH_PID=$(pgrep -x phosh | head -n1 || true)
if [ -n "$PHOSH_PID" ]; then
  XDG_RT=$(tr "\0" "\n" < /proc/$PHOSH_PID/environ | grep ^XDG_RUNTIME_DIR= | cut -d= -f2-)
  DBUS_ADDR=$(tr "\0" "\n" < /proc/$PHOSH_PID/environ | grep ^DBUS_SESSION_BUS_ADDRESS= | cut -d= -f2-)
  pkill -u alpine -x wireplumber 2>/dev/null || true
  pkill -u alpine -x pipewire-pulse 2>/dev/null || true
  pkill -u alpine -x pipewire 2>/dev/null || true
  sleep 1
  su -s /bin/sh alpine -c "
    export XDG_RUNTIME_DIR=\"$XDG_RT\"
    export DBUS_SESSION_BUS_ADDRESS=\"$DBUS_ADDR\"
    /usr/local/bin/galaga-start-pipewire.sh
    sleep 2
    wpctl status
  " || true
fi

echo "=== 6. CHECK RC-STATUS & MODEM ==="
rc-status
sync
echo "=== ALL GALAGA 7.2 ROOTFS FIXES APPLIED! ==="
'
