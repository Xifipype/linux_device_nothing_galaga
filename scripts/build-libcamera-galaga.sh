#!/bin/sh
# Build and install patched libcamera v0.8.0 for Nothing CMF Phone 2 Pro (galaga)
# Run on the phone as root inside Alpine Linux Edge.
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
REPO_DIR=$(dirname "$SCRIPT_DIR")
PATCH_DIR="$REPO_DIR/configs/libcamera/patches"

echo "=== 1. Install build dependencies + Snapshot + GStreamer plugins ==="
apk add --no-cache \
  build-base meson ninja curl pkgconf coreutils patch python3 \
  eudev-dev glib-dev gnutls-dev gst-plugins-base-dev libevent-dev \
  libunwind-dev libyuv-dev linux-headers yaml-dev \
  py3-jinja2 py3-ply py3-yaml \
  qt6-qtbase-dev qt6-qttools-dev \
  mesa-dev libdrm-dev \
  snapshot gst-plugins-good gst-plugins-bad libcamera-gstreamer \
  pipewire-spa-libcamera v4l-utils

echo "=== 2. Download & extract libcamera v0.8.0 ==="
BUILD_DIR=/tmp/galaga-libcamera-build
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"
curl -4 -fL -o libcamera-v0.8.0.tar.bz2 \
  https://gitlab.freedesktop.org/camera/libcamera/-/archive/v0.8.0/libcamera-v0.8.0.tar.bz2
tar -xjf libcamera-v0.8.0.tar.bz2
cd libcamera-v0.8.0

echo "=== 3. Apply MTK CAMSV + SoftISP size-limit patches ==="
patch -p1 < "$PATCH_DIR/0001-libcamera-software_isp-Allow-limiting-output-sizes.patch"
patch -p1 < "$PATCH_DIR/0003-pipeline-simple-Add-support-for-MediaTek-CAMSV.patch"

echo "=== 4. Apply EGL stats window fix, stopDevice() queuedRequests_ fix, & s5kgn9/gc16b3 helpers ==="
python3 - << "PYEOF"
# 1. debayer_egl.cpp stats window offset fix
p0 = "src/libcamera/software_isp/debayer_egl.cpp"
s0 = open(p0).read()
if "stats_->setWindow(Rectangle(window_.size()));" in s0:
    open(p0, "w").write(s0.replace("stats_->setWindow(Rectangle(window_.size()));", "stats_->setWindow(window_);", 1))

# 2. Fix SimplePipelineHandler::stopDevice() crash on camera switch
p0b = "src/libcamera/pipeline/simple/simple.cpp"
s0b = open(p0b).read()
anchor0b = "\tdata->clearIncompleteRequests();\n\tdata->conversionBuffers_.clear();"
fix0b = """\tdata->clearIncompleteRequests();
\twhile (!camera->_d()->queuedRequests_.empty())
\t\tcancelRequest(camera->_d()->queuedRequests_.front());
\tdata->conversionBuffers_.clear();"""
assert anchor0b in s0b
open(p0b, "w").write(s0b.replace(anchor0b, fix0b, 1))

# 3. camera_sensor_helper.cpp (gc16b3 + s5kgn9)
p = "src/ipa/libipa/camera_sensor_helper.cpp"
s = open(p).read()
anchor = 'REGISTER_CAMERA_SENSOR_HELPER("gc08a3", CameraSensorHelperGc08a3)'
add = anchor + """

class CameraSensorHelperGc16b3 : public CameraSensorHelper
{
public:
\tCameraSensorHelperGc16b3()
\t{
\t\tblackLevel_ = 4096;
\t\tgain_ = AnalogueGainLinear{ 1, 0, 0, 1024 };
\t}
};
REGISTER_CAMERA_SENSOR_HELPER("gc16b3", CameraSensorHelperGc16b3)

class CameraSensorHelperS5kgn9 : public CameraSensorHelper
{
public:
\tCameraSensorHelperS5kgn9()
\t{
\t\tblackLevel_ = 4096;
\t\tgain_ = AnalogueGainLinear{ 1, 0, 0, 32 };
\t}
};
REGISTER_CAMERA_SENSOR_HELPER("s5kgn9", CameraSensorHelperS5kgn9)"""
assert anchor in s
open(p, "w").write(s.replace(anchor, add, 1))

# 4. camera_sensor_properties.cpp (gc16b3 + s5kgn9)
p2 = "src/libcamera/sensor/camera_sensor_properties.cpp"
s2 = open(p2).read()
anchor2 = '\t\t{ "hi846", {'
add2 = """\t\t{ "gc16b3", {
\t\t\t.unitCellSize = { 1000, 1000 },
\t\t\t.testPatternModes = {
\t\t\t\t{ controls::draft::TestPatternModeOff, 0 },
\t\t\t},
\t\t\t.sensorDelays = {
\t\t\t\t.exposureDelay = 2,
\t\t\t\t.gainDelay = 2,
\t\t\t\t.vblankDelay = 2,
\t\t\t\t.hblankDelay = 2
\t\t\t},
\t\t} },
\t\t{ "s5kgn9", {
\t\t\t.unitCellSize = { 1000, 1000 },
\t\t\t.testPatternModes = {
\t\t\t\t{ controls::draft::TestPatternModeOff, 0 },
\t\t\t},
\t\t\t.sensorDelays = {
\t\t\t\t.exposureDelay = 2,
\t\t\t\t.gainDelay = 2,
\t\t\t\t.vblankDelay = 2,
\t\t\t\t.hblankDelay = 2
\t\t\t},
\t\t} },
""" + anchor2
assert anchor2 in s2
open(p2, "w").write(s2.replace(anchor2, add2, 1))
PYEOF

echo "=== 5. Build & install libcamera ==="
meson setup output \
  --prefix=/usr \
  --libdir=lib \
  --buildtype=release \
  -Dpipelines=simple \
  -Dipas=softisp \
  -Dgstreamer=enabled \
  -Dcam=enabled \
  -Dqcam=enabled \
  -Dv4l2=true \
  -Ddocumentation=disabled \
  -Dtest=false \
  -Dpycamera=disabled \
  -Dwerror=false
ninja -C output -j"$(nproc)"
ninja -C output install

echo "=== 6. Install Galaga camera udev, WirePlumber, & SoftISP tuning configs ==="
install -Dm644 "$REPO_DIR/configs/udev/82-galaga-camera.rules" /etc/udev/rules.d/82-galaga-camera.rules
install -Dm644 "$REPO_DIR/configs/wireplumber/51-galaga-cameras.conf" /etc/wireplumber/wireplumber.conf.d/51-galaga-cameras.conf
install -Dm644 "$REPO_DIR/configs/libcamera/s5kgn9.yaml" /usr/share/libcamera/ipa/softisp/s5kgn9.yaml
install -Dm644 "$REPO_DIR/configs/libcamera/gc16b3.yaml" /usr/share/libcamera/ipa/softisp/gc16b3.yaml
udevadm control --reload-rules && udevadm trigger --subsystem-match=dma_heap || true

rm -rf "$BUILD_DIR"
echo "=== DONE! Run 'cam -l' or reboot and open Snapshot. ==="
