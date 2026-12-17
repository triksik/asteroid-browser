# Trimmed WPE WebKit config for the AsteroidOS browser spike.
# Source: ~/workspace/asteroid-browser/wpewebkit-trim.md
# Broad by design: feature selection only, nothing device-specific.
# Keep compat-critical defaults (jit, video, webaudio, mediasource,
# woff2, avif, jpegxl, wpe-platform + wayland); drop the rest below.
PACKAGECONFIG:remove = "accessibility gamepad speech-synthesis \
    spellcheck webdriver sysprof libbacktrace mediastream \
    wpe-platform-drm wpe-platform-headless wpe-legacy-api"
PACKAGECONFIG:append = " qtwpe geolocation encryptedmedia"
