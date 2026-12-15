# Установка Mainline Linux 7.2 на Nothing CMF Phone 2 Pro (`galaga`)

> **⚠️ ВАЖНО:** Всё на ваш страх и риск. **Никогда не шейте ничего в слот A (`_a`)** и не трогайте `lk_*`, `vendor_boot_*`, `dtbo_*`, `vbmeta_*`. Шьётся **ТОЛЬКО `boot_b`**.

---

## Что нужно заранее

1. Разблокированный загрузчик (`fastboot`).
2. Карта памяти **microSD** (от 16 ГБ) — на ней будет жить Alpine Linux + Phosh.
3. Root-доступ в Android (для первичной разметки microSD без картридера) либо картридер на ПК.
4. Файлы из раздела **Releases** (или собранные локально через `scripts/pack-72.sh` и `scripts/build-72-seed.sh`):
   - `boot-galaga-7.2-allinone.img` (64 МБ, U-Boot + ядро Linux 7.2 + initramfs + DTB)
   - `galaga-7.2-alpine-seed.tar.gz` (чистый seed-образ Alpine + модули 7.2 + все фиксы)
   - `galaga-72-runtime.tar.gz` (только обновление модулей и конфигов для уже установленной SD)

---

## Шаг 1. Подготовка microSD (чистая установка)

### Вариант А — прямо на телефоне из-под Android (через root ADB)
Убедитесь, что microSD определяется как `/dev/block/mmcblk0p1` (`cat /proc/partitions`), затем:

```bash
adb push galaga-7.2-alpine-seed.tar.gz /data/local/tmp/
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

### Вариант Б — на ПК через картридер
Отформатируйте первый раздел microSD в `ext4` с меткой `alpine-galaga` и распакуйте туда `galaga-7.2-alpine-seed.tar.gz` от `root`:
```bash
sudo mkfs.ext4 -F -L alpine-galaga /dev/sdX1
sudo mount /dev/sdX1 /mnt
sudo tar -xzf galaga-7.2-alpine-seed.tar.gz -C /mnt
sudo sync && sudo umount /mnt
```

---

## Шаг 2. Прошивка ядра в `boot_b`

Переведите телефон в `fastboot` (bootloader) и прошейте **только `boot_b`**:

```bash
fastboot flash boot_b boot-galaga-7.2-allinone.img
fastboot set_active b
fastboot reboot
```

---

## Шаг 3. Первичная установка пакетов Alpine + Phosh (только при чистой установке)

При первом запуске на пустой seed-флешке телефон загрузится в initramfs с USB-сетью `172.16.42.1` (Telnet `:2324`).

1. **Раздайте интернет с ПК на телефон (в bash):**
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

2. **Подключитесь по Telnet и запустите установку:**
```bash
telnet 172.16.42.1 2324
```
Внутри телефона:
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

После перезагрузки телефон загрузится прямо в **Alpine Linux + Phosh** (120 Гц, PIN и пароль `root`/`alpine`: `1234`, SSH: `root@172.16.42.1`).

---

## Обновление существующей SD-карты (без форматирования)

Если Alpine + Phosh уже установлены, просто прошейте новый `boot-galaga-7.2-allinone.img` в `boot_b` и после загрузки запустите:
```bash
./scripts/apply-72-rootfs.sh
```

---

## Безопасный откат обратно на Android

Ваш Android на слоте A не тронут. В любой момент зайдите в `fastboot` и переключите активный слот:
```bash
fastboot set_active a
fastboot reboot
```
