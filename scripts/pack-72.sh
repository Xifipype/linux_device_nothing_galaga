#!/bin/bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KSRC="${KSRC:?Set KSRC=/path/to/linux (galaga-7.2 branch)}"
KOUT="${KOUT:-$KSRC}"
OUT="${OUT:-$REPO_ROOT/out}"
DIST="${DIST:-$REPO_ROOT/prebuilt}"
BOOT_DIR="${BOOT_DIR:-$REPO_ROOT/boot}"
mkdir -p "$OUT" "$DIST"

KVER=$(cat "$KOUT/include/config/kernel.release")
echo "=== Packing Linux 7.2 release: $KVER ==="

# 1. Copy Image.gz & DTB
cp "$KOUT/arch/arm64/boot/Image.gz" "$DIST/Image.gz"
cp "$KOUT/arch/arm64/boot/dts/mediatek/mt6878-nothing-galaga.dtb" "$DIST/mt6878-nothing-galaga.dtb"

# 2. Pack FIT image (galaga-7.2.itb) compatible with existing U-Boot bootcmd (#native-boe)
cat > "$OUT/galaga-7.2.its" << EOF
/dts-v1/;

/ {
	description = "Nothing CMF Phone 2 Pro (galaga / MT6878) Mainline Linux ${KVER}";
	#address-cells = <1>;

	images {
		kernel {
			description = "Linux ${KVER} arm64 (galaga)";
			data = /incbin/("${DIST}/Image.gz");
			type = "kernel";
			arch = "arm64";
			os = "linux";
			compression = "gzip";
			load = <0x40080000>;
			entry = <0x40080000>;
			hash-1 { algo = "sha256"; };
		};

		ramdisk {
			description = "Galaga Alpine initramfs (ACM+NCM+microSD)";
			data = /incbin/("${BOOT_DIR}/initramfs-galaga.cpio.gz");
			type = "ramdisk";
			arch = "arm64";
			os = "linux";
			compression = "none";
			load = <0x46000000>;
			hash-1 { algo = "sha256"; };
		};

		fdt-galaga {
			description = "MT6878 Nothing CMF Phone 2 Pro (Linux 7.2 Native BOE + WiFi/BT/Modem/Audio)";
			data = /incbin/("${DIST}/mt6878-nothing-galaga.dtb");
			type = "flat_dt";
			arch = "arm64";
			compression = "none";
			load = <0x45f00000>;
			hash-1 { algo = "sha256"; };
		};
	};

	configurations {
		default = "native-boe";

		native-boe {
			description = "Galaga Mainline 7.2 (Native BOE 120Hz + Full MT6878)";
			kernel = "kernel";
			ramdisk = "ramdisk";
			fdt = "fdt-galaga";
		};

		simplefb {
			description = "Galaga Mainline 7.2 (alias)";
			kernel = "kernel";
			ramdisk = "ramdisk";
			fdt = "fdt-galaga";
		};
	};
};
EOF

mkimage -f "$OUT/galaga-7.2.its" "$DIST/galaga-7.2.itb" >/dev/null

# 3. Pack all-in-one 64 MiB boot_b image (0..2MiB existing working U-Boot + 2MiB.. galaga-7.2.itb + AVB footer)
UBOOT_SZ=$(stat -c %s "$BOOT_DIR/uboot_part.img")
FIT_SZ=$(stat -c %s "$DIST/galaga-7.2.itb")
echo "uboot_part.img=$UBOOT_SZ bytes, galaga-7.2.itb=$FIT_SZ bytes"
test "$UBOOT_SZ" -le $((2 * 1024 * 1024))
test $((2 * 1024 * 1024 + FIT_SZ)) -lt $((63 * 1024 * 1024))

cp "$BOOT_DIR/uboot_part.img" "$DIST/boot-galaga-7.2-allinone.img"
truncate -s $((2 * 1024 * 1024)) "$DIST/boot-galaga-7.2-allinone.img"
cat "$DIST/galaga-7.2.itb" >> "$DIST/boot-galaga-7.2-allinone.img"

avbtool add_hash_footer \
  --image "$DIST/boot-galaga-7.2-allinone.img" \
  --partition_size 67108864 \
  --partition_name boot \
  --algorithm NONE

# Also pack standalone Android boot v2 image for fastboot boot testing
mkbootimg \
  --header_version 2 \
  --kernel "$DIST/Image.gz" \
  --ramdisk "$BOOT_DIR/initramfs-galaga.cpio.gz" \
  --dtb "$DIST/mt6878-nothing-galaga.dtb" \
  --base 0x40000000 \
  --kernel_offset 0x00080000 \
  --ramdisk_offset 0x06000000 \
  --dtb_offset 0x05f00000 \
  --cmdline "clk_ignore_unused console=tty0 console=ttyS0,921600 loglevel=4 printk.devkmsg=on cma=256M" \
  --output "$DIST/boot-linux-7.2-galaga.img"

# 4. Build runtime overlay tarball (modules + UCM2 + Wi-Fi/BT/Modem configs & scripts)
RT="$OUT/runtime72-root"
rm -rf "$RT"
mkdir -p \
  "$RT/lib/modules" \
  "$RT/usr/share/alsa/ucm2/conf.d/mt6878-mt6369" \
  "$RT/etc/modprobe.d" \
  "$RT/etc/modules-load.d" \
  "$RT/etc/NetworkManager/conf.d" \
  "$RT/etc/NetworkManager/dispatcher.d" \
  "$RT/etc/xdg/autostart" \
  "$RT/usr/local/lib/galaga-modem" \
  "$RT/usr/local/bin" \
  "$RT/etc/init.d"

make -C "$KSRC" O="$KOUT" ARCH=arm64 LLVM=1 \
  INSTALL_MOD_PATH="$RT" INSTALL_MOD_STRIP=1 modules_install >/dev/null

# Decompress .ko.zst -> .ko so Alpine BusyBox modprobe/depmod loads them natively!
find "$RT/lib/modules" -name '*.ko.zst' -exec zstd -d --rm -q {} +

# ALSA UCM2 for Galaga (MT6878 + MT6369 Earpiece/Mic + TFA9873 Bottom Loudspeaker)
cat > "$RT/usr/share/alsa/ucm2/conf.d/mt6878-mt6369/mt6878-mt6369.conf" << 'EOF'
Syntax 4

SectionUseCase."HiFi" {
	File "HiFi.conf"
	Comment "Default"
}
EOF

cat > "$RT/usr/share/alsa/ucm2/conf.d/mt6878-mt6369/HiFi.conf" << 'EOF'
SectionVerb {
	EnableSequence [
		cset "name='ADDA DL Playback Volume' 41"
		cset "name='ADDA_DL_CH1 DL0_CH1' 1"
		cset "name='ADDA_DL_CH2 DL0_CH2' 1"
		cset "name='I2SOUT4_CH1 DL1_CH1' 1"
		cset "name='I2SOUT4_CH2 DL1_CH2' 1"
		cset "name='VUL9_CH1 ADDA_UL_CH1' 1"
		cset "name='VUL9_CH2 ADDA_UL_CH2' 1"
	]
	DisableSequence [
		cset "name='VUL9_CH2 ADDA_UL_CH2' 0"
		cset "name='VUL9_CH1 ADDA_UL_CH1' 0"
		cset "name='I2SOUT4_CH2 DL1_CH2' 0"
		cset "name='I2SOUT4_CH1 DL1_CH1' 0"
		cset "name='ADDA_DL_CH2 DL0_CH2' 0"
		cset "name='ADDA_DL_CH1 DL0_CH1' 0"
	]
	Value {
		TQ "HiFi"
	}
}

Define.EarpiecePriority 100
Include.devices.File "devices.conf"
EOF

cat > "$RT/usr/share/alsa/ucm2/conf.d/mt6878-mt6369/devices.conf" << 'EOF'
SectionDevice."Speaker" {
	Comment "Loudspeaker (TFA9873)"
	ConflictingDevice [
		"Earpiece"
	]
	Value {
		PlaybackPCM "hw:${CardId},2"
		PlaybackPriority 300
		PlaybackMixerElem "Speaker"
	}
}

SectionDevice."Earpiece" {
	Comment "Earpiece (MT6369 Receiver)"
	ConflictingDevice [
		"Speaker"
	]
	EnableSequence [
		cset "name='Receiver Switch Switch' 1"
	]
	DisableSequence [
		cset "name='Receiver Switch Switch' 0"
	]
	Value {
		PlaybackPCM "hw:${CardId},0"
		PlaybackPriority "${var:EarpiecePriority}"
		PlaybackMixerElem "Receiver"
		PlaybackMasterElem "ADDA DL"
	}
}

SectionDevice."Mic" {
	Comment "Microphone"
	Value {
		CapturePCM "hw:${CardId},1"
		CapturePriority 100
		CaptureMixerElem "Mic"
	}
}
EOF

# OpenRC service to set ALSA DPCM routes before Phosh/PipeWire starts
cat > "$RT/etc/init.d/galaga-audio" << 'EOF'
#!/sbin/openrc-run
name="galaga-audio"
description="Configure MT6878/MT6369/TFA9873 ALSA DPCM routes"

depend() {
    need localmount
    before tinydm
}

start() {
    ebegin "Configuring Galaga ALSA audio routes"
    amixer -c 0 cset name="ADDA DL Playback Volume" 41 >/dev/null 2>&1 || true
    amixer -c 0 cset name="Receiver Playback Volume" 18 >/dev/null 2>&1 || true
    amixer -c 0 cset name="Speaker Playback Volume" 12 >/dev/null 2>&1 || true
    amixer -c 0 cset name="ADDA_DL_CH1 DL0_CH1" 1 >/dev/null 2>&1 || true
    amixer -c 0 cset name="ADDA_DL_CH2 DL0_CH2" 1 >/dev/null 2>&1 || true
    amixer -c 0 cset name="I2SOUT4_CH1 DL1_CH1" 1 >/dev/null 2>&1 || true
    amixer -c 0 cset name="I2SOUT4_CH2 DL1_CH2" 1 >/dev/null 2>&1 || true
    amixer -c 0 cset name="VUL9_CH1 ADDA_UL_CH1" 1 >/dev/null 2>&1 || true
    amixer -c 0 cset name="VUL9_CH2 ADDA_UL_CH2" 1 >/dev/null 2>&1 || true
    amixer -c 0 cset name="Receiver Switch Switch" 1 >/dev/null 2>&1 || true
    eend 0
}
EOF
chmod 0755 "$RT/etc/init.d/galaga-audio"

# PipeWire + WirePlumber XDG autostart inside Phosh's D-Bus session
cat > "$RT/usr/local/bin/galaga-start-pipewire.sh" << 'EOF'
#!/bin/sh
pgrep -u "$(id -u)" -x pipewire >/dev/null 2>&1 || (pipewire >/tmp/pipewire.log 2>&1 &)
sleep 0.5
pgrep -u "$(id -u)" -x pipewire-pulse >/dev/null 2>&1 || (pipewire-pulse >/tmp/pipewire-pulse.log 2>&1 &)
pgrep -u "$(id -u)" -x wireplumber >/dev/null 2>&1 || (wireplumber >/tmp/wireplumber.log 2>&1 &)
EOF
chmod 0755 "$RT/usr/local/bin/galaga-start-pipewire.sh"

cat > "$RT/etc/xdg/autostart/galaga-pipewire.desktop" << 'EOF'
[Desktop Entry]
Type=Application
Name=Galaga PipeWire Audio
Exec=/usr/local/bin/galaga-start-pipewire.sh
OnlyShowIn=Phosh;GNOME;
X-GNOME-Autostart-Phase=Initialization
EOF

# Wi-Fi power save, module options, permanent DNS, and unmanaged USB gadget
cp "$REPO_ROOT/configs/modprobe.d/mt7921-soc.conf" "$RT/etc/modprobe.d/"
cp "$REPO_ROOT/configs/NetworkManager/conf.d/30-galaga-wifi-powersave.conf" \
  "$RT/etc/NetworkManager/conf.d/30-galaga-wifi-powersave.conf"

cat > "$RT/etc/NetworkManager/conf.d/10-galaga-dns.conf" << 'EOF'
[main]
dns=default
rc-manager=file

[global-dns-domain-*]
servers=1.1.1.1,8.8.8.8
EOF

cat > "$RT/etc/NetworkManager/conf.d/20-galaga-usb.conf" << 'EOF'
[keyfile]
unmanaged-devices=interface-name:usb0
EOF

cat > "$RT/etc/NetworkManager/dispatcher.d/99-galaga-dns" << 'EOF'
#!/bin/sh
IFACE="$1"
ACTION="$2"
if [ "$ACTION" = "up" ] || [ "$ACTION" = "dhcp4-change" ]; then
    # Remove any temporary USB NAT default route when Wi-Fi brings up a real gateway
    if [ "$IFACE" = "wlan0" ]; then
        ip route del default via 172.16.42.2 dev usb0 2>/dev/null || true
    fi
    # Ensure IPv4 DNS resolvers always exist in /etc/resolv.conf
    if ! grep -qE '^nameserver[[:space:]]+[0-9]+\.' /etc/resolv.conf 2>/dev/null; then
        printf "nameserver 1.1.1.1\nnameserver 8.8.8.8\n" >> /etc/resolv.conf
    fi
    chmod 644 /etc/resolv.conf 2>/dev/null || true
fi
EOF
chmod 0755 "$RT/etc/NetworkManager/dispatcher.d/99-galaga-dns"

# Auto-load core modules on boot
cat > "$RT/etc/modules-load.d/galaga.conf" << 'EOF'
panthor
mtk-connsys
mt7921-soc
btmtk_connsys
mtk-ccci
EOF

# Modem userspace servers (CCCI RPC + FS) patched with Galaga stock RF GPIOs (34/36/3/37)
cp "$REPO_ROOT/src/modem/ccci-server.py" "$REPO_ROOT/src/modem/ccci_fs.py" "$RT/usr/local/lib/galaga-modem/"
python3 - "$RT/usr/local/lib/galaga-modem/ccci-server.py" << 'PYEOF'
import sys
p = sys.argv[1]
txt = open(p).read()
txt = txt.replace(
"""MD_GPIOS = {
    'GPIO_FDD_Band_Support_Detection_1': (114, 114),
    'GPIO_FDD_Band_Support_Detection_2': (9, 9),
}""",
"""MD_GPIOS = {
    'GPIO_FDD_Band_Support_Detection_1': (34, 34),
    'GPIO_FDD_Band_Support_Detection_2': (36, 36),
    'GPIO_FDD_Band_Support_Detection_3': (3, 3),
    'GPIO_FDD_Band_Support_Detection_4': (37, 37),
}"""
)
txt = txt.replace(
"""    'GPIO_FDD_BAND_SUPPORT_DETECT_1ST_PIN': 114,
    'GPIO_FDD_BAND_SUPPORT_DETECT_2ND_PIN': 9,""",
"""    'GPIO_FDD_BAND_SUPPORT_DETECT_1ST_PIN': 34,
    'GPIO_FDD_BAND_SUPPORT_DETECT_2ND_PIN': 36,
    'GPIO_FDD_BAND_SUPPORT_DETECT_3RD_PIN': 3,
    'GPIO_FDD_BAND_SUPPORT_DETECT_4TH_PIN': 37,"""
)
txt = txt.replace(
"""def gpio_value(gpio):
    try:
        import gpiod
        with gpiod.request_lines('/dev/gpiochip0', consumer='ccci',
                                 config={gpio: None}) as req:
            return int(req.get_value(gpio).value)
    except Exception:
        return 0""",
"""def gpio_value(gpio):
    import subprocess
    for cmd in (['gpioget', '-c', 'gpiochip0', '--numeric', str(gpio)],
                ['gpioget', 'gpiochip0', str(gpio)]):
        try:
            out = subprocess.check_output(cmd, stderr=subprocess.DEVNULL, text=True).strip()
            for tok in out.replace('=', ' ').split():
                if tok in ('0', '1'):
                    return int(tok)
                if tok == 'active':
                    return 1
                if tok == 'inactive':
                    return 0
        except Exception:
            pass
    return 0"""
)
open(p, "w").write(txt)
PYEOF
chmod 0755 "$RT/usr/local/lib/galaga-modem/ccci-server.py"

# On-device read-only NVRAM extractor (Wi-Fi + Modem)
cat > "$RT/usr/local/bin/galaga-extract-nvram.py" << 'PYEOF'
#!/usr/bin/env python3
"""Read-only extraction of Galaga Wi-Fi & Modem NVRAM from stock UFS partitions."""
import glob, os, shutil, struct, subprocess

BIN_TABLE = 0x40
BIN_DATA = 0x20000
ENTRY = 0x8c

def find_part(name):
    for u in glob.glob('/sys/block/sdc/sdc*/uevent'):
        txt = open(u).read()
        if f'PARTNAME={name}\n' in txt:
            return '/dev/' + os.path.basename(os.path.dirname(u))
    return None

def extract_nvram_bin(dev, out_dir):
    with open(dev, 'rb') as f:
        d = f.read(0x4000000)
    table_size, data_size = struct.unpack_from('<II', d, 0)
    n = 0
    for i in range(table_size // ENTRY):
        off = BIN_TABLE + i * ENTRY
        kind, foff, size = struct.unpack_from('<III', d, off)
        path = d[off + 12:off + ENTRY].split(b'\0')[0].decode(errors='replace')
        if not path.startswith('/mnt/vendor/') or foff + size > data_size:
            continue
        dst = os.path.join(out_dir, path[len('/mnt/vendor/'):])
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with open(dst, 'wb') as f:
            f.write(d[BIN_DATA + foff:BIN_DATA + foff + size])
        n += 1
    print(f'Extracted {n} files from {dev} bin region into {out_dir}')

def copy_ro_ext4(part_name, src_sub, dst_dir):
    dev = find_part(part_name)
    if not dev:
        print(f'Partition {part_name} not found, skipping')
        return
    mnt = f'/tmp/mnt_{part_name}'
    os.makedirs(mnt, exist_ok=True)
    try:
        subprocess.run(['mount', '-o', 'ro,noload', dev, mnt], check=True)
        src = os.path.join(mnt, src_sub) if src_sub else mnt
        if os.path.exists(src):
            shutil.copytree(src, dst_dir, dirs_exist_ok=True)
            print(f'Copied {part_name}:{src_sub} -> {dst_dir}')
    except Exception as e:
        print(f'Warning reading {part_name} ({dev}): {e}')
    finally:
        subprocess.run(['umount', mnt], stderr=subprocess.DEVNULL)

def main():
    modem_dir = '/var/lib/modem'
    os.makedirs(modem_dir, exist_ok=True)
    nvram_dev = find_part('nvram')
    if nvram_dev:
        extract_nvram_bin(nvram_dev, modem_dir)
    copy_ro_ext4('nvdata', '', os.path.join(modem_dir, 'nvdata'))
    copy_ro_ext4('protect1', 'md', os.path.join(modem_dir, 'protect_f', 'md'))
    copy_ro_ext4('protect2', 'md', os.path.join(modem_dir, 'protect_s', 'md'))
    for d in ('nvdata/md', 'nvdata/md_cmn', 'protect_f/md', 'protect_s/md', 'nvcfg'):
        os.makedirs(os.path.join(modem_dir, d), exist_ok=True)

    # Install Wi-Fi NVRAM where mt7921-soc expects it
    os.makedirs('/lib/firmware/mediatek', exist_ok=True)
    for cand in (
        os.path.join(modem_dir, 'nvdata/APCFG/APRDEB/WIFI'),
        os.path.join(modem_dir, 'nvdata/APCFG/APRDEB/WIFI_CUSTOM'),
    ):
        if os.path.isfile(cand) and os.path.getsize(cand) > 0:
            shutil.copy2(cand, '/lib/firmware/mediatek/mt6878-wifi-nvram.bin')
            print(f'Installed /lib/firmware/mediatek/mt6878-wifi-nvram.bin from {cand} ({os.path.getsize(cand)} bytes)')
            break
    else:
        print('WARNING: Wi-Fi NVRAM file not found in nvdata/nvram!')

if __name__ == '__main__':
    main()
PYEOF
chmod 0755 "$RT/usr/local/bin/galaga-extract-nvram.py"

# OpenRC service for CCCI modem server
cat > "$RT/etc/init.d/galaga-modem" << 'RCEOF'
#!/sbin/openrc-run
name="galaga-modem"
description="MediaTek MT6878 CCCI RPC/FS modem daemon"
command="/usr/bin/python3"
command_args="/usr/local/lib/galaga-modem/ccci-server.py --root /var/lib/modem"
command_background=true
pidfile="/run/${RC_SVCNAME}.pid"
output_log="/dev/null"
error_log="/var/log/galaga-modem.log"

depend() {
    need localmount modules
    before modemmanager
}
RCEOF
chmod 0755 "$RT/etc/init.d/galaga-modem"

tar -czf "$DIST/galaga-72-runtime.tar.gz" -C "$RT" .
echo "=== DONE! Artifacts in $DIST ==="
ls -lh "$DIST/boot-galaga-7.2-allinone.img" "$DIST/boot-linux-7.2-galaga.img" "$DIST/galaga-72-runtime.tar.gz"
sha256sum "$DIST/boot-galaga-7.2-allinone.img"
