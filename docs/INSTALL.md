# Installation Guide — Mainline Linux 7.2 on Nothing CMF Phone 2 Pro (`galaga`)

> **⚠️ WARNING:** Proceed strictly at your own risk. **NEVER flash anything to slot A (`_a`)** and never touch `lk_*`, `vendor_boot_*`, `dtbo_*`, or `vbmeta_*`. Flash **ONLY `boot_b`**.

---

## Prerequisites

1. Unlocked bootloader (`fastboot`).
2. A **microSD card** (16 GB or larger) for the Alpine Linux + Phosh rootfs.
3. Rooted Android (to format the microSD directly on the phone without a card reader) OR a PC microSD card reader.
4. Prebuilt files from `prebuilt/` in this repository:
   - `prebuilt/boot-galaga-7.2-allinone.img` (64 MB — U-Boot + Linux 7.2 + initramfs + DTB)
   - `prebuilt/galaga-7.2-alpine-seed.tar.gz` (clean Alpine seed + 7.2 modules + all fixes)
   - `prebuilt/galaga-72-runtime.tar.gz` (modules + configs overlay for updating an existing SD card)

---

## Step 1. Prepare the microSD Card (Clean Install)

### Option A — Directly on the phone from rooted Android (via ADB)
Verify your microSD is `/dev/block/mmcblk0p1` (`cat /proc/partitions`), then run:

```bash
adb push prebuilt/galaga-7.2-alpine-seed.tar.gz /data/local/tmp/
adb shell 'su -c "
  umount /mnt/pass_through/0/* 2>/dev/null || true
  umount /mnt/media_rw/* 2>/dev/null || true
  mke2fs -t ext4 -F -L alpine-galaga /dev/block/mmcblk0p1 &&
  mkdir -p /data/local/tmp/sd &&
  mount -t ext4 /dev/block/mmcblk0p1 /data/local/tmp/sd &&
  tar -xzf /data/local/tmp/galaga-7.2-alpine-seed.tar.gz -C /data/local/tmp/sd &&
  sync &&
  umount /data/local/tmp/sd &&
  echo === SD CARD READY ===
"'
```

### Option B — On a PC with a microSD card reader
```bash
sudo mkfs.ext4 -F -L alpine-galaga /dev/sdX1
sudo mount /dev/sdX1 /mnt
sudo tar -xzf prebuilt/galaga-7.2-alpine-seed.tar.gz -C /mnt
sudo sync && sudo umount /mnt
```

---

## Step 2. Flash `boot_b`

Reboot into `fastboot` (bootloader) and flash **ONLY `boot_b`**:

```bash
fastboot flash boot_b prebuilt/boot-galaga-7.2-allinone.img
fastboot set_active b
fastboot reboot
```

---

## Step 3. Bootstrap Alpine + Phosh (First-Time Clean Install Only)

On first boot with a fresh seed card, the phone boots into initramfs with USB networking at `172.16.42.1` (Telnet port `2324`).

1. **Share internet from your Linux PC over USB (in bash):**
```bash
USB_IF=$(ip -br link | awk '/^(enx|enp0s26|usb)/{print $1; exit}')
UPLINK=$(ip route | awk '/^default/{print $5; exit}')
sudo ip addr replace 172.16.42.2/24 dev "$USB_IF"
sudo ip link set "$USB_IF" up
sudo sysctl -w net.ipv4.ip_forward=1
sudo iptables -t nat -A POSTROUTING -s 172.16.42.0/24 -o "$UPLINK" -j MASQUERADE
sudo iptables -A FORWARD -i "$USB_IF" -o "$UPLINK" -j ACCEPT
sudo iptables -A FORWARD -i "$UPLINK" -o "$USB_IF" -m state --state RELATED,ESTABLISHED -j ACCEPT
```

2. **Connect via Telnet and run the installer:**
```bash
telnet 172.16.42.1 2324
```
Inside the phone shell:
```sh
ip route replace default via 172.16.42.2
mount -t ext4 /dev/mmcblk0p1 /newroot
chown -R 0:0 /newroot
mount --bind /dev /newroot/dev
mount --bind /proc /newroot/proc
mount --bind /sys /newroot/sys
chroot /newroot /root/setup-alpine-phosh.sh
sync
reboot -f
```

After reboot, the phone boots straight into **Alpine Linux + Phosh** (120 Hz, default PIN & `root`/`alpine` password: `1234`, SSH: `root@172.16.42.1`).

---

## Updating an Existing SD Card (No Reformat Needed)

Flash the new `prebuilt/boot-galaga-7.2-allinone.img` to `boot_b`, boot into Phosh, and run:
```bash
./scripts/apply-72-rootfs.sh
```

---

## Building from Source / Forking

1. Fork [karagos01/linux](https://github.com/karagos01/linux) and apply `src/galaga-7.2.patch` with `git am src/galaga-7.2.patch` (or push the `galaga-7.2` branch directly).
2. Compile with LLVM:
   ```bash
   make -j$(nproc) ARCH=arm64 LLVM=1 Image.gz dtbs modules
   ```
3. Pack images and runtime tarball using `scripts/pack-72.sh` and `scripts/build-72-seed.sh`.

---

## Safe Rollback to Android

Android on slot A is completely untouched. At any time, enter `fastboot` and run:
```bash
fastboot set_active a
fastboot reboot
```
