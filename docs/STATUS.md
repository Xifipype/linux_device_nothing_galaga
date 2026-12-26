# Hardware Support Status — Nothing CMF Phone 2 Pro (`galaga`)

**Kernel:** Mainline Linux `7.2.0-galaga+` (Build #22, `LLVM=1` Clang + `CONFIG_CFI=y`)  
**Bootloader:** U-Boot (flashed to `boot_b`, dual-boot with Android on `slot a`)  
**Userspace:** Alpine Linux Edge + **KDE Plasma Mobile** (or Phosh) + PipeWire + WirePlumber + NetworkManager + ModemManager (`mtk-ccci`)

| Subsystem | Status | Notes |
|---|---|---|
| **Boot (U-Boot + A/B Dual-boot)** | ✅ Working | `boot_b` + microSD rootfs (`/dev/mmcblk0p1`). Android on slot A stays untouched. *(Cold boot without USB cable plugged in — USB at power-on triggers LK KPOC charger mode which skips loading modem/connsys firmware.)* |
| **Display (BOE RM69220, 1080×2392, 60/120 Hz)** | ✅ Working | Native MT6878 video mode (884 Mbps, DSC 8bpc, **60 Hz & 120 Hz** modes exposed, sleep/wake). Tear-free & flicker-free via `OVL_FME_CPL_INT` VBLANK sync. Hardware backlight capped at `2200/4095` in driver to prevent AMOLED HBM/HDR overdrive. |
| **3D GPU (Mali-G615 MC2)** | ✅ Working | `panthor 1.8.0` + `gpufreq` + Mesa GLES 3.1 in KDE Plasma Mobile (`kwin_wayland`, 120 FPS), GTK4 apps (Snapshot), and Phosh. |
| **Touchscreen (FocalTech FT3683G)** | ✅ Working | SPI touchscreen, multitouch works out of the box. |
| **Wi-Fi (MT6631 + MT7921 SoC)** | ✅ Working | 2.4 / 5 GHz stable (up to 433–1170 Mbps) with `ps_mdtim=0`, `wifi.powersave=2`, read-only NVRAM extraction, and permanent DNS fix in NetworkManager. |
| **Bluetooth (MT6631 BGF `btmtk_connsys`)** | ✅ Working | BLE + Classic BR/EDR discovery and devices work with power-save enabled (`psm=1`) after fixing MT6631 `WMT_OP_TSSI_CFG` firmware assert. |
| **Bottom Loudspeaker (NXP TFA9873)** | ✅ Working | `ETDM_OUT4`/`ETDM_IN4` APLL2 clock engine enabled (`hw:0,2`, `PLLS=1`, `AMPS=1`). Uses a `-5 dB` gain cap + PipeWire 280 Hz 4th-order high-pass filter (`configs/pipewire/60-galaga-speaker-protect.conf`) to protect the micro-speaker in non-DSP mode. |
| **Top Earpiece + Microphone** | ✅ Working | `mt6878-mt6369` + PipeWire + WirePlumber + UCM2 (`HiFi` + `Voice Call`, safe `0 dB` receiver cap) + hardware volume keys. |
| **5G/LTE Modem & Voice Calls (`mtk-ccci`)** | ✅ Working | Native MIPC radio/SIM bring-up on boot (`ccci-server.py --root /var/lib/modem --radio`), LTE data, **two-way cellular voice calls** (both Earpiece and Bottom Loudspeaker via `Hostless Speech DL → I2SOUT4` 16 kHz), and **wake-on-incoming-call from `s2idle`**. |
| **Flashlight / Torch (`SGM37864` / `OCP81375`)** | ✅ Working | Native mainline `leds-sgm37864` driver on `i2c6@0x63` (`HWEN=GPIO39`), exposes `/sys/class/leds/white:flash` (`max_brightness = 6`, stock-safe torch), works directly from Plasma Mobile Quick Settings. |
| **Sleep (`s2idle`)** | ✅ Working | `echo mem > /sys/power/state` suspends and resumes cleanly (`success=1, fail=0`) with display and Wi-Fi intact. |
| **Charging / Battery Gauge (MT6375)** | ✅ Working | `mt6375-charger` + `mt6375-gauge` + TCPC. Fixed 2× shunt scaling (`shunt-resistor-micro-ohms = <1000>`) and added boot-time hardware `FG_ZCV` (`0x40C`) anchoring for accurate SOC & current readings. |
| **Sensors (SCP RV55 + `iio-sensor-proxy`)** | ✅ Working | 25 sensors (`mtk-scp-accel`, `mtk-scp-als`, `mtk-scp-proximity`, `mtk-scp-magn`, gyro, etc.) working with `iio-sensor-proxy`. |
| **Haptics (RT6010)** | ⚠️ Partial | `rt6010` probes and works for basic effects; `FF_RUMBLE` strong / `FF_PERIODIC` need driver tuning. |
| **USB Gadget (NCM Network + ACM Serial)** | ✅ Working | `172.16.42.1` (SSH `root@172.16.42.1` / Telnet `:2324` in initramfs). |
| **Storage (UFS 128 GB + microSD)** | ✅ Working | microSD holds rootfs; UFS is accessible (Android partitions left untouched). |
| **Cameras (Main 50MP `s5kgn9` + Front 16MP `gc16b3`)** | ✅ Working | Both rear 50MP (`s5kgn9`, **MIPI C-PHY 3 trios 1.92 Gsps**) and front 16MP (`gc16b3`, D-PHY 4 lanes) stream live through `seninf` + `mtk-camsv4` (64-byte aligned zero-copy DMABuf stride) + `libcamera 0.8.0` SoftISP EGL GPU debayering on Mali-G615 in **GNOME Snapshot** and `qcam` (see `scripts/build-libcamera-galaga.sh` and `configs/libcamera/`). Ultrawide `gc08a8` and Telephoto `ov50d40` not yet wired. |
