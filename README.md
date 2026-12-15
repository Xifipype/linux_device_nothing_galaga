# Mainline Linux 7.2 for Nothing CMF Phone 2 Pro (`galaga` / MT6878)

> **⚠️ WARNING / ДИСКЛЕЙМЕР (ЭКСПЕРИМЕНТАЛЬЩИНА)**
>
> **ЭТО МАКСИМАЛЬНО ЭКСПЕРИМЕНТАЛЬНЫЙ ПОРТ. ВСЁ ДЕЛАЕТСЯ ИСКЛЮЧИТЕЛЬНО НА ВАШ СТРАХ И РИСК!**
>
> - Авторы не несут никакой ответственности за окирпиченные телефоны, сгоревшие динамики, отвалившийся модем, потерю данных или бессонные ночи с `fastboot`.
> - **НИКОГДА не трогайте слот A (`boot_a`, `vendor_boot_a`, `super`, `userdata`) и стоковые служебные разделы (`lk_a`, `lk_b`, `dtbo_b`, `vbmeta_b`).** Порт шьётся **ТОЛЬКО в `boot_b`**, а rootfs живёт на microSD (`/dev/mmcblk0p1`), чтобы Android на слоте A оставался живым как страховка.
> - Сделайте полный бэкап важных данных до любых действий.

---

## О проекте

Порт **Mainline Linux 7.2** + **U-Boot** + **Alpine Linux (Phosh)** для **Nothing CMF Phone 2 Pro (`galaga`, MediaTek Dimensity 7300 Pro / MT6878)** с нативным 120 Гц дисплеем (`Raydium RM69220 BOE`), 3D-ускорением Mali-G615 (`panthor`), Wi-Fi 6 (`mt7921_soc`), Bluetooth (`btmtk_connsys`), 5G/LTE модемом (`mtk-ccci`), звуком (`MT6369` + `TFA9873`), тачем (`FT3683G`), вибро (`RT6010`) и 25 сенсорами SCP.

- **Подробный статус железа (что работает / что нет):** [docs/STATUS.md](docs/STATUS.md)
- **Пошаговая инструкция по установке и откату:** [docs/INSTALL.md](docs/INSTALL.md)

---

## 🙏 Credits & Благодарности

### 👑 Главная благодарность — [Andreyka445](https://github.com/Andreyka445)
Этот порт **вообще не существовал бы** без титанической работы **[Andreyka445](https://github.com/Andreyka445)** — буквально спасителя этого телефона и мессии MT6878 Nothing-портов.
Когда всё выглядело мёртвым и моргало белым экраном в ребут, именно его наработки, реверс-инжиниринг и готовые драйверы для братского `galaxian` (Nothing Phone 3a Lite) вытащили `galaga` с того света:
- Нативный 120 Гц видеорежим MT6878 (DRM/OVL/DSC/DSI/MIPI-TX) и драйвер панели `Raydium RM69220` (`BOE`/`VXN`) — [Andreyka445/linux](https://github.com/Andreyka445/linux)
- Загрузчик U-Boot и утилита упаковки образов для MT6878 Nothing (`galaxian_lk_image.py`) — [Andreyka445/u-boot](https://github.com/Andreyka445/u-boot)
- Архитектура загрузки с microSD, initramfs с USB NCM/ACM и сборка Alpine + Phosh — [Andreyka445/linux_device_nothing_Galaxian](https://github.com/Andreyka445/linux_device_nothing_Galaxian)
- Реверс драйверов тача (`FT3683G`), вибро (`RT6010`), регуляторов и камер Nothing MT6878.

Без его кода этот телефон так и остался бы на Android. Огромный респект и низкий поклон!

### 🛠️ База Linux 7.2 MT6878 — [Jan Benedikt (`karagos01`)](https://github.com/karagos01)
Огромная благодарность **[Jan Benedikt (`karagos01`)](https://github.com/karagos01)** за потрясающую upstream-ориентированную базу **Linux 7.2 для MT6878 (Volla Phone Plinius)**:
- Ядро Linux 7.2 MT6878: Wi-Fi (`mtk-connsys` + `mt7921_soc`), Bluetooth (`btmtk_connsys`), 5G/LTE модем (`mtk-ccci`), аудио AFE/MT6369/ETDM, GPU `panthor` + `gpufreq`, SCP-сенсоры, APU, PM-домены — [karagos01/linux](https://github.com/karagos01/linux)
- Userspace-демоны модема (`ccci-server.py`, `ccci_fs.py`), ALSA UCM2 и конфиги Wi-Fi — [karagos01/plinius-mainline](https://github.com/karagos01/plinius-mainline)

### 📦 Прочие источники
- **Nothing OSS** — стоковые исходники ядра/модулей `galaga` и заводская калибровка `tfa98xx.cnt`.
- **Alpine Linux** & **Phosh / wlroots / Mesa Panthor** — за легковесную мобильную ОС и открытый графический стек.

---

## Структура репозитория

- `docs/INSTALL.md` — установка на `boot_b` + microSD и безопасный откат на Android (`slot a`).
- `docs/STATUS.md` — актуальная матрица работоспособности подсистем.
- `scripts/` — скрипты упаковки ядра (`pack-72.sh`), заливки rootfs-фиксов (`apply-72-rootfs.sh`), сборки seed-архива (`build-72-seed.sh`).
- `configs/` — готовые конфиги для `galaga` (ALSA UCM2, NetworkManager DNS/Wi-Fi/USB, OpenRC-сервисы `galaga-audio` и `galaga-modem`, XDG autostart для PipeWire).
