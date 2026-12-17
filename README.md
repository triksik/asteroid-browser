# Cosmic Surf — browser for AsteroidOS

**Cosmic Surf** is a web browser for
[AsteroidOS](https://asteroidos.org) smartwatches,
built broadly for the platform — any watch, round or square screen,
runtime capability scaling, no per-model targeting.

Three parts:

- **`shell/`** — the browser app: a Qt6/QML shell in the
  qml-asteroid / asteroid-launcher design language (`PageHeader`,
  `ListItem`, `LayerStack`, bare `IconButton`s over a gradient
  scrim), with start page, address/history/bookmarks, offline error
  page and zoom. It also contains **`org.asteroid.webview`**, a
  reusable developer wrapper (`AsteroidWebView`) so other AsteroidOS
  apps can embed web content with the same chrome — see
  `shell/examples/` and `shell/README.md`.
- **`meta-asteroid-browser/`** — a Yocto layer with a trimmed
  `wpewebkit` bbappend (WPE WebKit via
  [meta-webkit](https://github.com/Igalia/meta-webkit), Qt6 `qtwpe`
  QML plugin). WPE WebKit is the lightest engine that keeps modern
  web compatibility and still supports 32-bit ARM userlands, unlike
  Chromium/QtWebEngine.
- **`.github/workflows/wpewebkit.yml`** — CI that builds the engine
  for generic armv7 (`qemuarm`) on GitHub-hosted runners, resuming
  from cached sstate/downloads across runs.

## Status (honest)

- The shell QML runs in qmlscene and inside the official AsteroidOS
  emulator nightly — but with a **stub** web view. Page content in
  those tests is fake; controls, fonts, layout, persistence and the
  error flow are the real stack.
- The shell cross-builds to an `.ipk` (armv7vehf-neon) declaring:
  `libasteroidapp6-2`, `wpewebkit-qtwpe-qml-plugin`,
  `asteroid-virtualkeyboard` (the watch-style onscreen keyboard;
  it is not in the stock nightly image).
- The engine itself has **not** been built yet. The cold build is
  332 recipes / 4,478 tasks; CI is expected to need 2–4 resumed
  runs to first green. Nothing has run on real hardware yet.
- JavaScriptCore JIT is disabled on armv7 by the upstream recipe;
  re-enabling and measuring it is a known follow-up.

## Opening a URL from another app

    asteroid-cosmic-surf https://example.org

works whether or not the browser is already running (the
runscript tries D-Bus `org.asteroid.cosmicsurf` `OpenUrl` first,
then a cold invoker launch; only http/https accepted). This is
the landing point for a future phone share-sheet/BLE profile,
which should confirm on the watch before opening. Details in
`shell/README.md`.

## Running the engine CI

Actions tab → **"Build WPE WebKit (generic armv7)"** → Run workflow.
It is manual-only (`workflow_dispatch`). Each run caches sstate and
downloads (including failed/timed-out runs), so re-run until green,
then download the `wpewebkit-ipks-qemuarm` artifact. The produced
ipks are a build proof for generic armv7, not a per-device package;
real AsteroidOS integration would build the same layer inside the
AsteroidOS tree per machine.

## License

GPL-3.0. See `LICENSE`.
