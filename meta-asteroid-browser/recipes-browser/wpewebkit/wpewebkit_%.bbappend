# Trimmed WPE WebKit config for the AsteroidOS browser spike.
# Source: ~/workspace/asteroid-browser/wpewebkit-trim.md
# Broad by design: feature selection only, nothing device-specific.
# Keep compat-critical defaults (jit, video, webaudio, mediasource,
# woff2, avif, jpegxl, wpe-platform + wayland); drop the rest below.
PACKAGECONFIG:remove = "accessibility gamepad speech-synthesis \
    spellcheck webdriver sysprof libbacktrace mediastream \
    wpe-platform-drm wpe-platform-headless wpe-legacy-api"
PACKAGECONFIG:append = " qtwpe geolocation encryptedmedia"
# wpewebkit 2.54.5 do_configure requires gstreamer-mpegts-1.0
# (GSTREAMER_MPEGTS_LIBRARIES) with mediasource/video enabled.
# That library is in gstreamer1.0-plugins-bad, which upstream only
# pulls in via mediastream -- removed above -- so declare it here.
# Without this, CMake configure fails deterministically (run #15).
DEPENDS:append = " gstreamer1.0-plugins-bad"

# libpas pas_pair is __uint128_t under GCC, which does not exist on
# 32-bit targets (both qemux86/i686 and qemuarm/armv7): do_compile
# fails with "unknown type name '__uint128_t'" (run #21). Carry
# Debian's 32-bit pas_pair fix until upstream lands one
# (bugs.webkit.org 320568).
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"
SRC_URI:append = " file://0001-libpas-fix-pas_pair-on-32-bit.patch"
