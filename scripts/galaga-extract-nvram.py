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
