# Hardware Support Status — Nothing CMF Phone 2 Pro (`galaga`)

**Kernel:** Mainline Linux `7.2.0-galaga+`  
**Bootloader:** U-Boot (flashed to `boot_b`, dual-boot with Android on `slot a`)  
**Userspace:** Alpine Linux Edge + Phosh + PipeWire + NetworkManager

| Подсистема | Статус | Примечания |
|---|---|---|
| **Загрузка (U-Boot + Dual-boot A/B)** | ✅ Работает | `boot_b` + rootfs на microSD (`/dev/mmcblk0p1`). Android на слоте A не затронут. |
| **Экран (BOE RM69220, 1080×2392, 120 Гц)** | ✅ Работает | Нативный MT6878 video-mode (884 Mbps, DSC 8bpc, 120 Гц, sleep/wake). Без артефактов и без наложения Orange State. |
| **3D GPU (Mali-G615 MC2)** | ✅ Работает | `panthor 1.8.0` + `gpufreq` + Mesa GLES2 в Phosh. |
| **Тачскрин (FocalTech FT3683G)** | ✅ Работает | SPI-тач, мультитач работает из коробки. |
| **Wi-Fi (MT6631 + MT7921 SoC)** | ✅ Работает | 2.4 / 5 ГГц (до 1170 Мбит/с), NVRAM извлекается read-only со стоковых разделов, DNS починен в NetworkManager. |
| **Bluetooth (BGF `btmtk_connsys`)** | ⚠️ Частично | `hci0` поднимается и виден в BlueZ/Phosh, спаривание/аудио требует доп. тестов. |
| **Верхний динамик (Earpiece) + Микрофон** | ✅ Работает | `mt6878-mt6369` + PipeWire + WirePlumber + UCM2 (`hw:0,0` / `hw:0,1`). |
| **Нижний динамик (NXP TFA9873)** | 🧪 В тестировании | Чип (`rev=0x0b73` на `i2c6@0x34`) и ALSA-устройство (`hw:0,2`) определяются; в Build #15 добавлен фикс мастер-клока `ETDM_IN4/OUT4`. |
| **5G/LTE Модем (`mtk-ccci`)** | ⚠️ Частично | С RF GPIO Galaga (`34/36/3/37`) модем стабильно доходит до `state=ready` за ~1с (`wwan0at0`). Для звонков/LTE в Phosh нужен плагин ModemManager `mm-plugin-mtk-ccci`. |
| **Вибромотор (RT6010)** | ✅ Работает | `rt6010` пробится и работает. |
| **Сенсоры (SCP RV55)** | ✅ Работает | 25 датчиков через `mt6878-scp-rv55`. |
| **USB Gadget (NCM сеть + ACM консоль)** | ✅ Работает | `172.16.42.1` (SSH `root@172.16.42.1` / Telnet `:2324` в initramfs). |
| **Хранилище (UFS 128 GB + microSD)** | ✅ Работает | microSD используется под rootfs; UFS доступен (разделы Android не трогаются). |
| **Камеры (`s5kgn9` / `gc16b3` / `gc08a8`)** | ❌ Не готово | Драйверы портированы в дерево ядра, но `seninf`/`camsv4` пайплайн ещё не включался. |
| **Зарядка / Батарея (MT6375)** | ✅ Работает | `mt6375-charger` + `mt6375-gauge` + TCPC. |
