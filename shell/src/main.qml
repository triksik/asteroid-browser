/*
 * AsteroidOS browser shell (draft, 2026-12-16).
 *
 * UI built from qml-asteroid / asteroid-launcher patterns, not
 * generic mobile-browser chrome (Achraf rejected the first
 * pill/card design as not AsteroidOS-looking):
 *  - Application FlatMesh background (#222222 center -> #000000),
 *    same colors the launcher panels use.
 *  - Start and address screens are AsteroidOS list pages:
 *    PageHeader (z: 5, gradient scrim, SemiCondensed Light
 *    Dims.l(7)) over a Flickable/Column with 20%-of-width
 *    spacers top and bottom, rows are real ListItems
 *    (Dims.h(21) tall, icon + Dims.l(9) label, HighlightBar
 *    press feedback). No cards, borders, or rounded containers.
 *  - Address screen is pushed on a LayerStack, so it slides in
 *    and swipe-right pops it, like settings/launcher layers.
 *  - Browsing chrome is bare white IconButtons over a soft
 *    bottom gradient scrim (PageHeader's gradient, inverted).
 *    Four buttons, not five: back, reload/stop, address, home.
 *    Forward is the least-used action and lives in the address
 *    page's list instead, which buys larger buttons. Round:
 *    Dims.l(15) buttons, Dims.l(2) spacing, Dims.l(9) bottom
 *    margin — glyph corners stay inside the inscribed circle
 *    (checked numerically, see ../README.md). Square screens
 *    get Dims.l(18) buttons and Dims.iconButtonMargin.
 *  - Address-page bottom actions (cancel / star / check) mirror
 *    BluetoothAgent.qml: bare outline IconButtons at the
 *    bottom, no container. Dims.l(16) with a raised round-screen
 *    margin so the outer glyphs stay inside the bezel.
 *
 * Broad by design: no model, screen-size, or RAM assumptions.
 * Layout scales with Dims and DeviceSpecs.hasRoundScreen; the
 * web view fills whatever screen it is given. One tab, one
 * web process. Engine: WPE WebKit via org.wpewebkit.qtwpe
 * (WPEView), the lightest engine that keeps modern-web compat.
 *
 * Run 2026-12-17 in qmlscene (SDK host tools, real qml-asteroid
 * controls, stubbed C++ types incl. WPEView): loads clean,
 * start/address/browsing render. Not yet run against the built
 * qtwpe plugin; engine build still pending (../SPIKE.md).
 * WPEView API audited 2026-12-17 against the full upstream
 * wpewebkit-2.54.5 qt6 sources (WPEQtView.h/.cpp,
 * WPEQtViewLoadRequest.h, plugin registration; WPEView 1.0 in
 * org.wpewebkit.qtwpe). Exposed: url, loading (not isLoading),
 * loadProgress, title, canGoBack/canGoForward; slots
 * goBack/goForward/reload/stop/loadHtml/runJavaScript; signal
 * loadingChanged(loadRequest) where loadRequest has url,
 * status (WPEView.LoadStarted/Stopped/Succeeded/FailedStatus)
 * and errorString — that is the load-failed path, used below
 * for the offline/error page. NOT exposed: zoom, find-in-page,
 * user agent, settings/context/cache objects, new-window
 * handling, scroll position, favicon. Settings are hardcoded
 * in createWebView() (enable-developer-extras only); webView()
 * returns a raw C++ pointer, unusable from QML. Zoom below is
 * therefore CSS zoom via the exposed runJavaScript(), labelled
 * as such; find-in-page is not faked. qml-asteroid control
 * properties (LayerStack
 * firstPage/push/pop, PageHeader text, ListItem title/iconName/
 * clicked, IconButton iconName/iconColor, TextField text/
 * previewText/enterKeyClicked, FlatMesh centerColor/outerColor/
 * animated) were read from the local qml-asteroid sources.
 */
import QtQuick
import Qt.labs.settings
import QtQuick.VirtualKeyboard.Settings
import org.asteroid.controls
import org.asteroid.utils
import org.asteroid.webview

Application {
    id: app
    centerColor: "#222222"
    outerColor: "#000000"

    property bool addressOpen: false
    // Set by main.cpp from argv[1] (open-url entry point);
    // empty in the qmlscene check harness unless injected.
    property string initialUrl: ""
    // main.cpp sets this after load (argv[1]); navigate then,
    // overriding any last-URL restore from onCompleted.
    onInitialUrlChanged: if (initialUrl !== "") openUrl(initialUrl)
    readonly property bool round: DeviceSpecs.hasRoundScreen
    // WPEView.url is a QUrl: in QML that is an object, so
    // web.url === "about:blank" is always false (verified by
    // running this shell in qmlscene 2026-12-17 — the start
    // page never showed). Compare/store the string form only.
    readonly property string currentUrl: web.url.toString()
    readonly property bool isHome: currentUrl === "" || currentUrl === "about:blank"

    // Local-only persistence. Qt.labs.settings is the standard
    // QML store; no AsteroidOS-specific equivalent exists in the
    // local sources (org.asteroid.settings is system settings).
    Settings {
        id: store
        property string lastUrl: ""
        property string historyJson: "[]"
        property string bookmarksJson: "[]"
        property real zoomFactor: 1.0
    }

    // Offline/error state lives in AsteroidWebView (the
    // reusable wrapper this app consumes); these mirror it.
    readonly property string failedUrl: web.failedUrl
    readonly property string loadError: web.errorString

    property var history: []
    property var bookmarks: []

    function loadStore() {
        try { history = JSON.parse(store.historyJson) } catch (e) { history = [] }
        try { bookmarks = JSON.parse(store.bookmarksJson) } catch (e) { bookmarks = [] }
    }

    function saveStore() {
        store.historyJson = JSON.stringify(history)
        store.bookmarksJson = JSON.stringify(bookmarks)
    }

    function normalize(input) {
        var s = input.trim()
        if (s === "")
            return ""
        if (s === "about:blank")
            return s
        if (/^https?:\/\//i.test(s))
            return s
        // host:port (dot before the colon) is a bare host, not
        // a scheme; any other scheme is rejected outright.
        if (/^[a-z][a-z0-9+-]*:/i.test(s))
            return "" // only http/https/about:blank, ever
        // Bare host (has a dot, no spaces) -> https; else search.
        if (s.indexOf(" ") === -1 && s.indexOf(".") !== -1)
            return "https://" + s
        return "https://duckduckgo.com/?q=" + encodeURIComponent(s)
    }

    function hostOf(url) {
        var m = /^[a-z][a-z0-9+.-]*:\/\/([^\/:?#]+)/i.exec(url)
        return m ? m[1] : url
    }

    function openAddress() {
        if (!addressOpen)
            stack.push(addressPage)
    }

    function closeAddress() {
        if (stack.layers.length > 0)
            stack.pop(stack.currentLayer)
    }

    // No zoom API in WPEView; CSS zoom through the exposed
    // runJavaScript() is the honest subset. Reapplied after
    // each successful load, persisted across launches.
    function applyZoom() {
        if (isHome)
            return
        web.runJavaScript(
            "document.documentElement.style.zoom = "
            + JSON.stringify(String(store.zoomFactor)))
    }

    function setZoom(factor) {
        store.zoomFactor = Math.max(0.5, Math.min(3.0, factor))
        applyZoom()
    }

    function openUrl(input) {
        var u = normalize(input)
        closeAddress()
        web.dismissError()
        if (u !== "")
            web.url = u
    }

    function goHome() {
        closeAddress()
        web.dismissError()
        store.lastUrl = ""
        web.url = "about:blank"
    }

    // Recorded only on LoadSucceededStatus (see WPEView
    // handler), so failed/stopped loads no longer pollute
    // history or last-URL restore.
    function recordVisit() {
        if (isHome)
            return
        store.lastUrl = currentUrl
        var entry = { title: web.title !== "" ? web.title : hostOf(currentUrl),
                      url: currentUrl }
        var next = [entry]
        for (var i = 0; i < history.length && next.length < 30; i++)
            if (history[i].url !== entry.url)
                next.push(history[i])
        history = next
        saveStore()
    }

    function isBookmarked(url) {
        for (var i = 0; i < bookmarks.length; i++)
            if (bookmarks[i].url === url)
                return true
        return false
    }

    function toggleBookmark() {
        if (isHome)
            return
        if (isBookmarked(currentUrl)) {
            bookmarks = bookmarks.filter(function (b) { return b.url !== currentUrl })
        } else {
            var next = [{ title: web.title !== "" ? web.title : hostOf(currentUrl),
                          url: currentUrl }]
            for (var i = 0; i < bookmarks.length && next.length < 50; i++)
                next.push(bookmarks[i])
            bookmarks = next
        }
        saveStore()
    }

    function clearHistory() {
        history = []
        saveStore()
    }

    Component.onCompleted: {
        // Onscreen keyboard: asteroid-virtualkeyboard's "watch"
        // style (declared package dependency; QT_IM_MODULE is
        // set by the launcher config, QT_VIRTUALKEYBOARD_STYLE
        // by runscript). Set in-process too because env
        // pass-through the invoker booster is unverified, and
        // before any TextField can raise the keyboard. The
        // wrapper deliberately does not do this: style is a
        // process-global the host app owns.
        VirtualKeyboardSettings.styleName = "watch"
        loadStore()
        // Open-url entry point: an initial URL passed by
        // main.cpp (argv[1] via runscript/invoker) wins over
        // last-URL restore. Context properties are absent in
        // the qmlscene check harness, hence the typeof guards.
        if (initialUrl !== "")
            web.url = initialUrl
        else if (store.lastUrl !== "")
            web.url = store.lastUrl
    }

    // Already-running route: D-Bus org.asteroid.cosmicsurf
    // OpenUrl(s), bridged from main.cpp. Scheme validation
    // happens in C++ and again in normalize() via openUrl().
    Connections {
        target: typeof browserBridge !== "undefined" ? browserBridge : null
        function onOpenUrlRequested(url) { app.openUrl(url) }
    }

    // The web view is always fullscreen underneath; AsteroidOS
    // pages (start, address) are layers over it. Chrome,
    // progress and the offline/error page come from
    // AsteroidWebView (qml/org/asteroid/webview), the reusable
    // wrapper other apps can embed — this app is its first
    // consumer, so there is one implementation.
    AsteroidWebView {
        id: web
        anchors.fill: parent
        url: "about:blank"
        chromeVisible: !app.isHome && !app.addressOpen
        onAddressRequested: app.openAddress()
        onHomeRequested: app.goHome()
        // Only success records history/zoom; failed loads show
        // the wrapper's error page, cancelled loads are ignored.
        onLoadSucceeded: {
            app.recordVisit()
            app.applyZoom()
        }
    }

    LayerStack {
        id: stack
        firstPage: startPage
        onLayersChanged: app.addressOpen = layers.length > 0
    }

    // Start page: an AsteroidOS list page over the blank web
    // view. PageHeader over a scrolling ListItem column with
    // the usual 20% spacers, like a settings page.
    Component {
        id: startPage

        Item {
            visible: app.isHome

            FlatMesh {
                anchors.fill: parent
                centerColor: "#222222"
                outerColor: "#000000"
                animated: false
            }

            PageHeader {
                text: qsTr("Cosmic Surf")
                z: 5
            }

            Flickable {
                anchors.fill: parent
                contentHeight: startColumn.height
                clip: true

                Column {
                    id: startColumn
                    width: parent.width

                    Item { width: parent.width; height: parent.width * 0.2 }

                    ListItem {
                        title: qsTr("Search")
                        iconName: "ios-search-outline"
                        onClicked: app.openAddress()
                    }
                    ListItem {
                        title: "Wikipedia"
                        iconName: "ios-book-outline"
                        onClicked: app.openUrl("https://en.wikipedia.org")
                    }
                    ListItem {
                        title: "AsteroidOS"
                        iconName: "ios-planet-outline"
                        onClicked: app.openUrl("https://asteroidos.org")
                    }
                    ListItem {
                        title: "DuckDuckGo"
                        iconName: "ios-globe-outline"
                        onClicked: app.openUrl("https://duckduckgo.com")
                    }

                    Repeater {
                        model: app.bookmarks
                        delegate: ListItem {
                            title: modelData.title
                            iconName: "ios-star"
                            onClicked: app.openUrl(modelData.url)
                        }
                    }
                    Repeater {
                        model: app.history
                        delegate: ListItem {
                            title: modelData.title
                            iconName: "ios-time-outline"
                            onClicked: app.openUrl(modelData.url)
                        }
                    }

                    Item { width: parent.width; height: parent.width * 0.2 }
                }
            }
        }
    }

    // Address page: pushed layer, swipe-right pops it. Same
    // list-page structure; the TextField is AsteroidOS's own
    // (white field, system keyboard), menu/bookmark/history
    // rows are ListItems, and cancel/star/check are bare
    // bottom IconButtons like BluetoothAgent's accept/reject.
    Component {
        id: addressPage

        Item {
            property var pop
            property int depth: 0

            FlatMesh {
                anchors.fill: parent
                centerColor: "#222222"
                outerColor: "#000000"
                animated: false
            }

            PageHeader {
                text: app.isHome ? qsTr("Address") : app.hostOf(app.currentUrl)
                z: 5
            }

            Flickable {
                anchors.fill: parent
                contentHeight: addressColumn.height
                clip: true

                Column {
                    id: addressColumn
                    width: parent.width

                    Item { width: parent.width; height: parent.width * 0.2 }

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        color: "#8e8e8e"
                        font.pixelSize: Dims.l(6)
                        elide: Text.ElideRight
                        visible: !app.isHome && web.title !== ""
                        text: web.title
                    }

                    Item {
                        width: parent.width
                        height: Dims.h(15)

                        TextField {
                            id: urlField
                            anchors.centerIn: parent
                            width: parent.width - Dims.w(app.round ? 30 : 20)
                            height: Dims.h(13)
                            fontPixelSize: Dims.l(6)
                            previewText: qsTr("example.org")
                            inputMethodHints: Qt.ImhUrlCharactersOnly
                            onEnterKeyClicked: app.openUrl(text)
                            Component.onCompleted:
                                text = app.isHome ? "" : app.currentUrl
                        }
                    }

                    ListItem {
                        title: qsTr("Reload")
                        iconName: "ios-refresh"
                        visible: !app.isHome
                        onClicked: {
                            app.closeAddress()
                            web.reload()
                        }
                    }
                    ListItem {
                        title: qsTr("Home")
                        iconName: "ios-home-outline"
                        visible: !app.isHome
                        onClicked: app.goHome()
                    }
                    ListItem {
                        title: qsTr("Forward")
                        iconName: "ios-arrow-forward"
                        visible: web.canGoForward
                        onClicked: {
                            app.closeAddress()
                            web.goForward()
                        }
                    }
                    ListItem {
                        title: qsTr("Zoom in")
                        iconName: "ios-add-circle-outline"
                        visible: !app.isHome
                        onClicked: app.setZoom(store.zoomFactor * 1.25)
                    }
                    ListItem {
                        title: qsTr("Zoom out")
                        iconName: "ios-remove-circle-outline"
                        visible: !app.isHome
                        onClicked: app.setZoom(store.zoomFactor / 1.25)
                    }
                    ListItem {
                        title: qsTr("Zoom %1%").arg(
                                   Math.round(store.zoomFactor * 100))
                        iconName: "ios-expand"
                        visible: !app.isHome
                        onClicked: app.setZoom(1.0)
                    }

                    Repeater {
                        model: app.bookmarks
                        delegate: ListItem {
                            title: modelData.title
                            iconName: "ios-star"
                            onClicked: app.openUrl(modelData.url)
                        }
                    }
                    Repeater {
                        model: app.history
                        delegate: ListItem {
                            title: modelData.title
                            iconName: "ios-time-outline"
                            onClicked: app.openUrl(modelData.url)
                        }
                    }

                    ListItem {
                        title: qsTr("Clear history")
                        iconName: "ios-trash-outline"
                        visible: app.history.length > 0
                        onClicked: app.clearHistory()
                    }

                    // Room for the bottom buttons + bezel spacer.
                    Item { width: parent.width; height: Dims.h(32) }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: app.round ? Dims.l(9)
                                                 : Dims.iconButtonMargin
                spacing: Dims.l(6)

                IconButton {
                    width: Dims.l(16)
                    height: width
                    iconName: "ios-close-circle-outline"
                    onClicked: app.closeAddress()
                }
                IconButton {
                    width: Dims.l(16)
                    height: width
                    iconName: app.isBookmarked(app.currentUrl) ? "ios-star"
                                                         : "ios-star-outline"
                    iconColor: app.isHome ? "#555555" : "#FFFFFF"
                    onClicked: app.toggleBookmark()
                }
                IconButton {
                    width: Dims.l(16)
                    height: width
                    iconName: "ios-checkmark-circle-outline"
                    onClicked: app.openUrl(urlField.text)
                }
            }
        }
    }
}
