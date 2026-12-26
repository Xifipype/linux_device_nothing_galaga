# Mainline Linux 7.2 for Nothing CMF Phone 2 Pro (`galaga` / MT6878)

> [!CAUTION]
> **SEVERELY UNTESTED / SINGLE-DEVICE HACK-BUILD — READ BEFORE FLASHING**
>
> - **Tested on ONE single unit only** (my own daily/dev device, specific panel revision and partition layout). Just because it boots on my phone **does NOT mean it will boot on yours**.
> - **Tested ONLY with rootfs on a microSD card (`/dev/mmcblk0p1`) — booting rootfs from `super` (or internal UFS partitions) is COMPLETELY UNTESTED.** Do not attempt to flash or deploy rootfs to `super` unless you know exactly how to recover from a hard brick.
> - **Total hack-fest inside:** this repo is held together by duct tape, manual register pokes, workarounds, and half-baked scripts. Expect broken things, black/green screens, bootloops, and cursed edge cases.
> - **Different display modules (BOE vs. VXN) & hardware revisions are UNTESTED** and will very likely fail to initialize properly.
> - **ZERO support & ZERO responsibility:** if you flash this, **you** own the mess. I take **no responsibility** for bricked phones, nuked partitions, dead modems, or anything I hacked together here. Do **not** DM me asking to unbrick your device or debug why it didn't boot for you.
> - ***THIS IS NOT A DAILY DRIVER. DO NOT FLASH IF YOU EXPECT A WORKING PHONE FOR CALLS/CAMERAS/MODEM.***

### ⚠️ EXTREME EXPERIMENTAL WARNING — USE AT YOUR OWN RISK

**THIS IS HEAVY, BLEEDING-EDGE EXPERIMENTAL SOFTWARE. EVERYTHING YOU DO IS STRICTLY AT YOUR OWN RISK!**

- **The authors take ZERO responsibility** for bricked devices, blown speakers, broken modems, data loss, or sleepless nights in `fastboot`.
- **NEVER touch slot A** (`boot_a`, `vendor_boot_a`, `super`, `userdata`) or stock companion partitions (`lk_a`, `lk_b`, `dtbo_b`, `vbmeta_b`). This port flashes **ONLY to `boot_b`** and boots its rootfs from a microSD card (`/dev/mmcblk0p1`), keeping Android intact on slot A as your safety net.
- **Back up your important data** before doing anything.

---

## Overview

A **Mainline Linux 7.2** + **U-Boot** + **Alpine Linux (KDE Plasma Mobile / Phosh)** port for the **Nothing CMF Phone 2 Pro (`galaga`, MediaTek Dimensity 7300 Pro / MT6878)** featuring:
- Native **60/120 Hz** tear-free display (`Raydium RM69220 BOE`, 1080×2392, DSC 8bpc, 884 Mbps video mode, `OVL_FME_CPL_INT` VBLANK, safe `2200` SDR brightness cap, sleep/wake + `s2idle`)
- 3D GPU acceleration (**Mali-G615 MC2** via `panthor` + `gpufreq` + Mesa GLES2 at 120 FPS in KDE Plasma Mobile)
- Stable **Wi-Fi 6** (`mtk-connsys` MT6631 + `mt7921_soc`), **Bluetooth** BLE + Classic (`btmtk_connsys` with MT6631 TSSI fix)
- **5G/LTE Modem + Two-Way Voice Calls** (`mtk-ccci` + native MIPC auto-start + `mm-plugin-mtk-ccci` + `plinius-speechd` + `callaudiod`)
- **Dual Audio**: Bottom Loudspeaker (`NXP TFA9873` over `ETDM_OUT4` with APLL2 + PipeWire 280 Hz protection HPF) + Top Earpiece & Mic (`MT6369`)
- **Cameras (Main 50MP + Front 16MP)**: Rear 50MP `Samsung S5KGN9` (**MIPI C-PHY 3 trios**) + Front 16MP `GalaxyCore GC16B3` (D-PHY 4 lanes) + `ET5924A`/`DIO8016` camera PMICs + zero-copy 64-byte stride `mtk-camsv4` + `libcamera` SoftISP Mali-G615 GPU debayering in Snapshot
- **Flashlight / Torch**: Native `leds-sgm37864` (`SGM37864`/`OCP81375`) driver working from Plasma Mobile Quick Settings
- Accurate MT6375 battery gauge (`FG_ZCV` + calibrated shunt), Touch (`FT3683G`), Haptics (`RT6010`), 25 SCP sensors (`iio-sensor-proxy`), UFS + microSD.

- **Hardware Support Matrix:** [docs/STATUS.md](docs/STATUS.md)
- **Installation & Rollback Guide:** [docs/INSTALL.md](docs/INSTALL.md)

---

## 🙏 Credits & Huge Thanks

### 👑 The Savior of This Phone — [Andreyka445](https://github.com/Andreyka445)
This port **literally would not exist** without **[Andreyka445](https://github.com/Andreyka445)** — the absolute legend and savior of this phone and MT6878 Nothing ports.
When everything was dead and bootlooping on a flashing white screen, it was his reverse-engineering, drivers, and architecture for the twin device `galaxian` (Nothing Phone 3a Lite) that brought `galaga` back from the dead:
- Native 120 Hz MT6878 video-mode display stack (DRM/OVL/DSC/DSI/MIPI-TX) & `Raydium RM69220` (`BOE`/`VXN`) panel driver — [Andreyka445/linux](https://github.com/Andreyka445/linux)
- U-Boot bootloader & Nothing MT6878 image tooling (`galaxian_lk_image.py`) — [Andreyka445/u-boot](https://github.com/Andreyka445/u-boot)
- microSD dual-boot architecture, USB NCM/ACM initramfs, and Alpine + Phosh rootfs scripts — [Andreyka445/linux_device_nothing_Galaxian](https://github.com/Andreyka445/linux_device_nothing_Galaxian)
- Touch (`FT3683G`), haptics (`RT6010`), regulator, and camera driver bringup for Nothing MT6878.

Without his work, this phone would still be stuck on Android. Massive respect and endless gratitude!

### 🛠️ Linux 7.2 MT6878 Base — [Jan Benedikt (`karagos01`)](https://github.com/karagos01)
Huge thanks to **[Jan Benedikt (`karagos01`)](https://github.com/karagos01)** for the incredible upstream-oriented **Linux 7.2 MT6878 (Volla Phone Plinius)** stack:
- Linux 7.2 MT6878 kernel: Wi-Fi (`mtk-connsys` + `mt7921_soc`), Bluetooth (`btmtk_connsys`), 5G/LTE modem (`mtk-ccci`), AFE/MT6369/ETDM audio, `panthor` GPU + `gpufreq`, SCP sensors, APU, PM domains — [karagos01/linux](https://github.com/karagos01/linux)
- Modem userspace (`ccci-server.py`, `ccci_fs.py`), ALSA UCM2, and Wi-Fi configs — [karagos01/plinius-mainline](https://github.com/karagos01/plinius-mainline)

### 📦 Other Sources
- **Nothing OSS** — stock `galaga` kernel/module sources and factory `tfa98xx.cnt` tuning.
- **Alpine Linux**, **Phosh / wlroots**, and **Mesa Panthor**.

---

## Repository Contents

- `prebuilt/` — **ready-to-test binaries** (flash `boot-galaga-7.2-allinone.img` to `boot_b`, extract `galaga-7.2-alpine-seed.tar.gz` to microSD, or update an existing SD with `galaga-72-runtime.tar.gz`).
- `docs/INSTALL.md` — step-by-step installation, updating, and safe rollback to Android.
- `docs/STATUS.md` — detailed hardware status matrix.
- `src/` — standalone Galaga device trees, drivers (`tfa9873.c`, `panel-raydium-rm69220.c`), patched modem userspace (`ccci-server.py`), and `galaga-7.2.patch` (apply cleanly on top of `karagos01/linux` with `git am`).
- `scripts/` — build, packaging, camera `libcamera` build, and rootfs deployment scripts (`pack-72.sh`, `apply-72-rootfs.sh`, `build-72-seed.sh`, `build-libcamera-galaga.sh`, `galaga-extract-nvram.py`).
- `configs/` — ALSA UCM2, NetworkManager DNS/Wi-Fi/USB, OpenRC services (`galaga-audio`, `galaga-modem`), PipeWire/WirePlumber speaker protection & camera configs, `libcamera` SoftISP tuning & patches, udev rules, and TinyDM Wayland env.
