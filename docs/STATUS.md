# Hardware Support Status — Nothing CMF Phone 2 Pro (`galaga`)

**Kernel:** Mainline Linux `7.2.0-galaga+` (`LLVM=1` Clang + `CONFIG_CFI=y`)  
**Bootloader:** U-Boot (flashed to `boot_b`, dual-boot with Android on `slot a`)  
**Userspace:** Alpine Linux Edge + Phosh + PipeWire + WirePlumber + NetworkManager + ModemManager (`mtk-ccci`)

| Subsystem | Status | Notes |
|---|---|---|
| **Boot (U-Boot + A/B Dual-boot)** | ✅ Working | `boot_b` + microSD rootfs (`/dev/mmcblk0p1`). Android on slot A stays untouched. *(Note: cold boot from power-off without USB cable plugged in — USB at power-on triggers LK KPOC charger mode which skips loading modem/connsys firmware.)* |
| **Display (BOE RM69220, 1080×2392, 120 Hz)** | ✅ Working | Native MT6878 video mode (884 Mbps, DSC 8bpc, 120 Hz, sleep/wake). No artifacts, no Orange State overlay. |
| **3D GPU (Mali-G615 MC2)** | ✅ Working | `panthor 1.8.0` + `gpufreq` + Mesa GLES2 in Phosh. *(Use `GSK_RENDERER=cairo` for GTK4 apps like `gnome-calls` to avoid `panthor CS_FAULT`.)* |
| **Touchscreen (FocalTech FT3683G)** | ✅ Working | SPI touchscreen, multitouch works out of the box. |
| **Wi-Fi (MT6631 + MT7921 SoC)** | ✅ Working | 2.4 / 5 GHz stable (up to 433–1170 Mbps) with `ps_mdtim=0`, `wifi.powersave=2`, read-only NVRAM extraction, and permanent DNS fix in NetworkManager. |
| **Bluetooth (MT6631 BGF `btmtk_connsys`)** | ✅ Working | BLE + Classic BR/EDR discovery and devices work with power-save enabled (`psm=1`) after fixing MT6631 `WMT_OP_TSSI_CFG` firmware assert. |
| **Bottom Loudspeaker (NXP TFA9873)** | ✅ Working | `ETDM_OUT4`/`ETDM_IN4` APLL2 clock engine enabled (`hw:0,2`, `PLLS=1`, `AMPS=1`). Uses a `-5 dB` gain cap + PipeWire 280 Hz 4th-order high-pass filter (`configs/pipewire/60-galaga-speaker-protect.conf`) to protect the micro-speaker in non-DSP mode. |
| **Top Earpiece + Microphone** | ✅ Working | `mt6878-mt6369` + PipeWire + WirePlumber + UCM2 (`hw:0,0` / `hw:0,1`) + hardware volume keys. |
| **5G/LTE Modem & Voice Calls (`mtk-ccci`)** | ✅ Working | LTE registration & **two-way cellular voice calls** verified (`mm-plugin-mtk-ccci` built into ModemManager + `plinius-speechd` + UCM2 `Voice Call` + `AT+CFUN=1` on boot + `/var/lib/modem` NVRAM extracted locally from user's own device). |
| **Haptics (RT6010)** | ⚠️ Partial | `rt6010` probes and works for basic effects; `FF_RUMBLE` strong / `FF_PERIODIC` need driver tuning. |
| **Sensors (SCP RV55)** | ✅ Working | 25 sensors via `mt6878-scp-rv55`. |
| **USB Gadget (NCM Network + ACM Serial)** | ✅ Working | `172.16.42.1` (SSH `root@172.16.42.1` / Telnet `:2324` in initramfs). |
| **Storage (UFS 128 GB + microSD)** | ✅ Working | microSD holds rootfs; UFS is accessible (Android partitions left untouched). |
| **Charging / Battery (MT6375)** | ✅ Working | `mt6375-charger` + `mt6375-gauge` + TCPC. |
| **Cameras (`s5kgn9` / `gc16b3` / `gc08a8`)** | ❌ Not Ready | Sensor drivers ported to kernel tree, `seninf`/`camsv4` pipeline not enabled yet. |
