# Cosmic Surf — QML shell (draft)

Named **Cosmic Surf** by Achraf on 2026-12-17 (package
`asteroid-cosmic-surf`, D-Bus `org.asteroid.cosmicsurf`);
previously `asteroid-browser`. The rename changes the Qt
application name, so previously saved settings (history,
bookmarks, last URL) do not carry over — acceptable
pre-release. The developer wrapper module stays
`org.asteroid.webview`.

Scaffolded 2026-12-16 from `asteroid-helloworld` (same CMake /
AsteroidApp6 structure, GPL-3.0), so the shell work is not blocked
on the engine build. Nothing here is pushed anywhere. Achraf
chose iterating on the shell over creating the public CI repo
(2026-12-16), so the engine build remains deferred.

## Redesign: actual AsteroidOS UI (2026-12-16)

Achraf reviewed the first preview and rejected it: "it is not
lipstick/sailfish os ui/asteroid os ui looking". He was right —
the chrome pill, rounded address pill, bordered rows, hand-drawn
icons and phone-browser start page read as a generic mobile
browser. This version is built from the real qml-asteroid /
asteroid-launcher sources (local checkouts read directly), and
the pill, cards, borders and rounded containers are gone:

- **Start page = AsteroidOS list page.** `PageHeader` ("Cosmic Surf",
  z: 5) over a `Flickable`/`Column` with 20%-of-width spacers
  top and bottom, rows are real `ListItem`s (Search, Wikipedia,
  AsteroidOS, DuckDuckGo, then bookmarks, then history) on the
  `Application` FlatMesh background (#222222 center → #000000).
  Mirrors a settings page; `ListItem` brings its own
  `HighlightBar` press feedback.
- **Address screen = pushed `LayerStack` layer.** Slides in,
  swipe-right pops it, like launcher/settings layers.
  `PageHeader` shows the host, page title above AsteroidOS's own
  `TextField` (white field, system keyboard — that white box is
  the real control, `TextBase.qml`), then `ListItem` rows:
  Reload / Home / Forward (when available), bookmarks, history,
  Clear history. Cancel / star / check are bare outline
  `IconButton`s at the bottom, mirroring `BluetoothAgent.qml`'s
  accept/reject. No pill input, no bordered rows.
- **Browsing chrome = bare `IconButton`s over a gradient
  scrim.** The scrim is `PageHeader`'s gradient inverted
  (transparent → #55000000 → #dd000000); no container, border or
  radius. Four buttons — back, reload/stop, address, home —
  instead of five small ones: forward is the least-used action
  and lives in the address page's list, which buys larger
  buttons. No auto-hide: the checked WPEView API has no scroll
  signal, so hiding would be timer/edge-tap guesswork.
- **Real proportions, from source** (the brief's remembered
  numbers were off; these are the actual qml-asteroid values):
  `ListItem` is `Dims.h(21)` tall with a ~`Dims.l(15)` icon at
  `Dims.w(18)` (round) / `Dims.w(12)` (square) left margin and a
  `Dims.l(9)` SemiCondensed Light label; `PageHeader` is
  `Dims.h(20)` with a `Dims.l(7)` SemiCondensed Light title and
  `Dims.w(25)` side padding on round screens; `IconButton`
  defaults to `Dims.l(20)` with `Dims.iconButtonMargin`
  (`Dims.l(3)`), shrunk only where round-bezel geometry forces
  it (below).
- **Geometry, checked numerically:** chrome is 4 × `Dims.l(15)`
  buttons, `Dims.l(2)` spacing, `Dims.l(9)` bottom margin on
  round — the worst glyph point (home icon's bottom corner)
  sits at radius 49.4% of the inscribed circle. Address-page
  buttons are 3 × `Dims.l(16)`, `Dims.l(6)` spacing, `Dims.l(9)`
  margin — worst glyph radius 48.3%. Square screens get
  `Dims.l(18)` chrome buttons at `Dims.iconButtonMargin`.
- **Preview icons are the real glyphs.** `preview.html` embeds
  path geometry extracted from the local `asteroid-icons-ion`
  SVGs (512 viewBox; stroke icons keep their source circle,
  r=199, stroke-width 18), at Dims scale on a 340px watch
  (`Dims.l(1)` = 3.4px), inline styles only. All 15 icon names
  used in the QML were verified to exist in asteroid-icons-ion.

Functionality is unchanged from the previous iteration:
fullscreen `WPEView`, load-progress bar, history (title+URL,
deduped, capped at 30, recorded on load finish), bookmarks
(star toggle, capped at 50), last URL restored on launch and
cleared by going home, bare hosts get `https://`, anything else
is a DuckDuckGo search. Persistence is `Qt.labs.settings`,
local only. Broad throughout — `Dims` sizing,
`DeviceSpecs.hasRoundScreen` adaptation, no model/screen/RAM
targeting, one tab / one web process.

## Verified vs unrun

- **Verified headlessly with node** (preview logic, which
  mirrors the QML functions): `normalize()` cases (empty, bare
  host, scheme, `about:blank`, search, localhost), navigation
  transitions (navigate/back/forward/home), history dedupe +
  30 cap, bookmark toggle + no-bookmark-on-home, clear-history,
  and the round-bezel geometry above (chrome 49.4%, address
  buttons 48.3%, both < 50%).
- **Verified by reading sources:** qml-asteroid control
  properties used (`LayerStack` firstPage/push/pop/layers,
  `PageHeader` text, `ListItem` title/iconName/clicked,
  `IconButton` iconName/iconColor, `TextField` text/previewText/
  inputMethodHints/enterKeyClicked/fontPixelSize, `FlatMesh`
  centerColor/outerColor/animated) and every icon name.
- **Run in qmlscene 2026-12-17** (AsteroidOS Qt6 SDK host
  tools, real qml-asteroid control QML from source, stubs only
  for the C++ types: `WPEView`, `FlatMesh`, `Icon`,
  `DeviceSpecs`, `Application_p`, VirtualKeyboard): the shell
  loads with zero QML errors, `qmllint` is clean apart from
  unqualified-access style warnings, and start/address/
  browsing states render as designed (screenshots in
  `~/workspace/proactivity/browser-shell-check/`). This found
  a real bug: `WPEView.url` is a QUrl, so
  `web.url === "about:blank"` was always false and the start
  page never showed — fixed by comparing/storing
  `web.url.toString()` (`currentUrl`) everywhere. Still not
  run against the built qtwpe plugin or on a device: whether
  the virtual keyboard covers the address list while typing,
  and real page rendering, need the engine build
  (`../SPIKE.md`, `../ci-draft/`).
- **Run in the official emulator 2026-12-17** (nightly
  qemux86/i686 image, SDK QEMU under TCG, guest llvmpipe;
  details in `../emulator/EMULATOR.md`): the shell, built
  i686 against the guest's Qt 6.11.3/libasteroidapp6 with
  the stub qtwpe plugin recompiled for the guest, ran on
  the real AsteroidOS stack and produced start/browsing/
  error screenshots (`../emulator/shots/`). Page content is
  the stub's, not the engine's. Findings: the nightly
  rootfs ships 100% full (resized +1G to work), and
  `asteroid-virtualkeyboard` is not in the image — the
  "watch" keyboard style falls back to default, so the
  declared dependency matters; address-page capture was
  covered by the fallback keyboard panel.
- `WPEView` API names were checked 2026-12-16 against upstream
  wpewebkit-2.54.5 (`Source/WebKit/UIProcess/API/wpe/qt6/
  WPEQtView.h`; registered as `WPEView` 1.0 in
  `org.wpewebkit.qtwpe`). One fix came out of it: the loading
  property is `loading`, not `isLoading` (that is only the C++
  getter). `url`, `title`, `loadProgress`,
  `canGoBack/canGoForward` and `goBack/goForward/reload/stop`
  all match as written. Still unrun against the built plugin.
- Runtime deps the image/recipe must provide:
  `wpewebkit-qtwpe-qml-plugin` (meta-webkit already packages it
  separately), plus whatever WPEPlatform/Wayland backend the
  trimmed config selects.

## WPEView API audit (2026-12-17)

Full audit against the wpewebkit-2.54.5 release tarball
(sha256 verified), `Source/WebKit/UIProcess/API/wpe/qt6/`:
`WPEQtView.h/.cpp`, `WPEQtViewLoadRequest.h`, plugin
registration. Registered types: `WPEView` 1.0 and uncreatable
`WPEViewLoadRequest` in `org.wpewebkit.qtwpe`.

Exposed to QML:

| Surface | Notes |
|---|---|
| `url` (QUrl, rw), `title`, `loading`, `loadProgress`, `canGoBack`, `canGoForward` | `loading` not `isLoading` |
| `goBack()`, `goForward()`, `reload()`, `stop()` | slots |
| `loadHtml(html, baseUrl)`, `runJavaScript(script, callback)` | slots |
| `loadingChanged(loadRequest)` | `loadRequest.url/status/errorString`; status is `WPEQtView::LoadStatus` (Started=0, Stopped=1, Succeeded=2, Failed=3). Cancelled loads report Stopped, real failures Failed with the GError message. This is the load-failed path — now used. |
| `webViewCreated()`, `urlChanged`, `titleChanged`, `loadProgressChanged` | signals |

Not exposed — none is faked:

- **Zoom**: no zoom property/method. The browser uses CSS
  zoom via the exposed `runJavaScript()`
  (`document.documentElement.style.zoom`), persisted,
  reapplied after each successful load, controlled from
  Zoom in/out/reset ListItems in the address page. It is not
  engine zoom and some sites will lay out oddly; labelled as
  such in code.
- **Find-in-page**: no find controller. `window.find()` via
  `runJavaScript` would give no match count/highlight
  control, so it is deferred rather than half-built.
- **User agent / settings / cache / data**: no settings or
  context object reaches QML. `createWebView()` hardcodes
  `webkit_settings_new_with_settings("enable-developer-extras",
  TRUE)` and a default-constructed web view — UA, cache caps
  and data directories are whatever WPE defaults to until
  upstream exposes them or we patch the plugin.
- **New-window handling**: no create/new-window signal;
  `target=_blank` behaviour is upstream-default, unverified.
- **Scroll position/signal, favicon**: absent, hence no
  scroll-aware chrome auto-hide.
- `webView()` is Q_INVOKABLE but returns a raw
  `WebKitWebView*` — unusable from QML.

Consequences now implemented: history/last-URL are recorded
only on LoadSucceeded (failed/stopped loads no longer pollute
them), and LoadFailed shows the offline/error page (below).

## Offline/error page

Watches are usually offline (WLAN is a manual ConnMan setup;
the browser never enables it). On LoadFailed the wrapper
shows an AsteroidOS list page: PageHeader "Can't load page",
`ios-wifi-outline`, the failed host, the engine's
`errorString` as-is, and Retry / Address / Home ListItems.
Verified icon names; rendered in qmlscene round + square
(`check/shots-round/error.png`, `check/shots-square/`).

## Developer wrapper: org.asteroid.webview

Achraf asked for the shell to double as a wrapper other
AsteroidOS developers can embed. `qml/org/asteroid/webview/`
is a pure-QML module (provisional name, pending any upstream
naming decision — not an upstream module) and the browser
app itself consumes it, so there is one implementation.

```qml
import org.asteroid.webview

AsteroidWebView {
    anchors.fill: parent
    url: "https://asteroidos.org"
    onAddressRequested: { /* host app's address screen */ }
    onHomeRequested: { /* host app's home action */ }
}
```

API: `url` (rw), `title`, `loading`, `loadProgress`,
`canGoBack`, `canGoForward` (readonly); `chromeVisible`
(scrim + back/reload-stop/address/home + progress bar,
default on), `errorPageVisible` (built-in offline page,
default on), `errorVisible`, `failedUrl`, `errorString`
(readonly); methods `goBack/goForward/reload/stop/loadHtml/
runJavaScript/retry/dismissError`; signals `loadStarted/
loadSucceeded/loadFailed(url, errorString)/loadStopped/
addressRequested/homeRequested`. Minimal example:
`examples/webview-example/main.qml` (verified in qmlscene,
`check/shots-example/example.png`).

Packaging: the module installs to
`/usr/lib/qml/org/asteroid/webview/` from this package today;
a split-out package can come later. Host apps build without
the engine (pure QML) and must declare the runtime dependency
`wpewebkit-qtwpe-qml-plugin` (meta-webkit package name) so
opkg pulls the plugin and, through it, wpewebkit. One view =
one web process; embed one, not many.

Onscreen keyboard: host apps with text entry should also
declare `asteroid-virtualkeyboard` (the QtQuick VirtualKeyboard
"watch" style) and select it — `QT_VIRTUALKEYBOARD_STYLE=watch`
in the runscript and/or `VirtualKeyboardSettings.styleName =
"watch"` at the app root, as the example does
(`QT_IM_MODULE=qtvirtualkeyboard` already comes from the
launcher/mapplauncherd config). The wrapper deliberately does
not set the style itself: it is a process-global, and forcing
it plus the Settings import on every embedder would break host
apps that manage their own keyboard. Honest limit: the
guaranteed keyboard path is native fields like the browser's
address `TextField`; whether web-page form inputs raise the
keyboard depends on WPE's input-method integration, unverified
until the engine runs on a device.

## Open-url entry point (2026-12-17)

Anything on the watch can open a URL in the browser — the
landing point for a future phone share-sheet/BLE profile:

    asteroid-cosmic-surf https://example.org

    dbus-send --session --print-reply \
        --dest=org.asteroid.cosmicsurf /org/asteroid/cosmicsurf \
        org.asteroid.cosmicsurf.OpenUrl string:https://example.org

How it works, verified against sources/image rather than
assumed: there is **no xdg-open** in the AsteroidOS image
(checked the emulator nightly rootfs), and the launcher starts
apps by name (`AppLauncher::launchApp`, QProcess::startDetached)
without parsing desktop `Exec` arguments — so the desktop file
declares `Exec=asteroid-cosmic-surf %u` and
`MimeType=x-scheme-handler/http;x-scheme-handler/https;` for
correctness/future handlers, but nothing consumes them yet.
The working routes are the runscript and D-Bus: invoker
`--single-instance` drops arguments when an instance is already
running (mapplauncherd lock file; it only raises the window),
so the runscript first tries D-Bus `OpenUrl` on the running
instance and only falls back to a cold invoker launch
forwarding `"$@"`; the booster calls `main()` with those
arguments and argv[1] becomes the initial URL, overriding
last-URL restore. Only http/https (and about:blank) are
accepted, validated in C++ and again in QML `normalize()`.

Security note: local callers are trusted (same user session).
A future phone-send path must confirm on the watch (tap a
notification) before opening, never auto-open.

For wrapper embedders: `AsteroidWebView` itself has no D-Bus
surface; host apps that want an open-url entry point should
register their own service and call `url = ...` / the
navigation methods, following the browser app's
`org.asteroid.cosmicsurf` pattern in `src/main.cpp`.

## Cross-build + IPK (2026-12-17)

Built with the AsteroidOS SDK
(`environment-setup-armv7vehf-neon-oe-linux-gnueabi`, ECM +
AsteroidApp6 from `~/workspace/toolchains/asteroid-deps`,
`asteroid-generate-desktop` on PATH; added
`i18n/asteroid-cosmic-surf.desktop.h` like Pocket Arcade):
`build/src/libasteroid-cosmic-surf.so` is ELF 32-bit ARM EABI5,
and CPack produced `build/asteroid-cosmic-surf-0.1.0.ipk`
(38 KB, `armv7vehf-neon`, configure with
`-DCMAKE_INSTALL_PREFIX=/usr` so the runscript's invoker path
matches the packaged library) containing the runscript,
`libasteroid-cosmic-surf.so`, the desktop file and the
`org.asteroid.webview` module, with
`Depends: libasteroidapp6-2, wpewebkit-qtwpe-qml-plugin,
asteroid-virtualkeyboard` (the onscreen keyboard's "watch"
style, selected via `QT_VIRTUALKEYBOARD_STYLE=watch` in the
runscript and `VirtualKeyboardSettings.styleName` in
`src/main.qml` — both, since env pass-through the invoker
booster is unverified; the Settings module adds no new failure
mode, as AsteroidOS's `TextField` already imports
`QtQuick.VirtualKeyboard`).
The qtwpe plugin is a runtime QML import, so the shell
builds and packages without the engine — but it will not
run on a watch until the engine build lands that plugin.
Maintainer is still the placeholder `bogus@example.org`.

## qmlscene check harness

`check/run.sh [round|square] [outdir] [qml-file]` runs the
shell/example with real qml-asteroid controls and a stub
`org.wpewebkit.qtwpe` C++ plugin (`check/stub-plugin/`,
mirrors the audited surface incl. `loadingChanged`
loadRequest; `offline.example` fails, other URLs succeed).
Screenshots in `check/shots-round/`, `check/shots-square/`,
`check/shots-example/` — start/browsing/address/error
inspected. Zero QML errors; qmllint warnings are stub-related
unqualified/unresolved-access only. The SDK host Qt lacks
libGLESv2, so the harness generates stub GL libs and uses
the software scene graph (animations don't tick there; the
harness settles the LayerStack slide manually).

## Remaining unknowns / follow-ups
- `Qt.labs.settings` storage location depends on the
  organization/app name AsteroidApp sets — verify on device
  that history/bookmarks/last-URL actually persist.
- Whether `TextField` focus/keyboard comes up automatically
  when the address layer is pushed, and whether web-page form
  inputs raise the asteroid-virtualkeyboard at all (WPE
  input-method integration, unverified until engine/device;
  the address field is the guaranteed path).
- Still to decide from on-device numbers, not guesses: cache
  caps scaled to RAM, suspend/kill of the web process on
  screen-off, mobile UA/viewport, JIT re-enable on armv7
  (see `../PLAN.md`). UA/cache are additionally blocked on
  the plugin exposing settings (audit above).
- `Qt.labs.settings` is deprecated in Qt 6.11 (qmlscene
  warns; use QtCore Settings) — migrate before it is removed.
- Package maintainer placeholder, and whether the wrapper
  ships inside this package or split out, are open.

## Next step

Look approved 2026-12-17. Next: keep iterating on the shell
/ wrapper, or create the public CI repo and start the engine
build so this runs against the real plugin on a watch. The
two are independent; CI stays parked until Achraf says go.
