# Hardware Support Status — Nothing CMF Phone 2 Pro (`galaga`)

**Kernel:** Mainline Linux `7.2.0-galaga+`  
**Bootloader:** U-Boot (flashed to `boot_b`, dual-boot with Android on `slot a`)  
**Userspace:** Alpine Linux Edge + Phosh + PipeWire + NetworkManager

| Subsystem | Status | Notes |
|---|---|---|
| **Boot (U-Boot + A/B Dual-boot)** | ✅ Working | `boot_b` + microSD rootfs (`/dev/mmcblk0p1`). Android on slot A stays untouched. |
| **Display (BOE RM69220, 1080×2392, 120 Hz)** | ✅ Working | Native MT6878 video mode (884 Mbps, DSC 8bpc, 120 Hz, sleep/wake). No artifacts, no Orange State overlay. |
| **3D GPU (Mali-G615 MC2)** | ✅ Working | `panthor 1.8.0` + `gpufreq` + Mesa GLES2 in Phosh. |
| **Touchscreen (FocalTech FT3683G)** | ✅ Working | SPI touchscreen, multitouch works out of the box. |
| **Wi-Fi (MT6631 + MT7921 SoC)** | ✅ Working | 2.4 / 5 GHz (up to 1170 Mbps), read-only NVRAM extraction, permanent DNS fix in NetworkManager. |
| **Bluetooth (BGF `btmtk_connsys`)** | ⚠️ Partial | `hci0` comes up and is visible in BlueZ/Phosh; pairing/audio needs further testing. |
| **Top Earpiece + Microphone** | ✅ Working | `mt6878-mt6369` + PipeWire + WirePlumber + UCM2 (`hw:0,0` / `hw:0,1`). |
| **Bottom Loudspeaker (NXP TFA9873)** | 🧪 Testing | Amp (`rev=0x0b73` on `i2c6@0x34`) and ALSA `hw:0,2` probe cleanly; Build #15 adds shared `ETDM_IN4/OUT4` BCK/LRCK clock fix. |
| **5G/LTE Modem (`mtk-ccci`)** | ⚠️ Partial | With Galaga RF GPIOs (`34/36/3/37`), modem reliably reaches `state=ready` in ~1s (`wwan0at0`). Full LTE/calls in Phosh require building `mm-plugin-mtk-ccci` for ModemManager. |
| **Haptics (RT6010)** | ✅ Working | `rt6010` probes and works. |
| **Sensors (SCP RV55)** | ✅ Working | 25 sensors via `mt6878-scp-rv55`. |
| **USB Gadget (NCM Network + ACM Serial)** | ✅ Working | `172.16.42.1` (SSH `root@172.16.42.1` / Telnet `:2324` in initramfs). |
| **Storage (UFS 128 GB + microSD)** | ✅ Working | microSD holds rootfs; UFS is accessible (Android partitions left untouched). |
| **Charging / Battery (MT6375)** | ✅ Working | `mt6375-charger` + `mt6375-gauge` + TCPC. |
| **Cameras (`s5kgn9` / `gc16b3` / `gc08a8`)** | ❌ Not Ready | Sensor drivers ported to kernel tree, `seninf`/`camsv4` pipeline not enabled yet. |
