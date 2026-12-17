/*
 * AsteroidWebView — reusable web view for AsteroidOS apps.
 *
 * Provisional module name (org.asteroid.webview) pending any
 * upstream naming decision; not an upstream AsteroidOS module.
 *
 * Wraps WPE WebKit's WPEView (org.wpewebkit.qtwpe) with the
 * AsteroidOS chrome other apps would otherwise reimplement:
 * bare IconButtons over a bottom gradient scrim (back,
 * reload/stop, address, home), load-progress bar, and an
 * offline/error page in list-page style. Chrome and the error
 * page can be turned off; address/home are signals so the
 * host app owns those screens.
 *
 * API surface is only what wpewebkit-2.54.5's WPEQtView
 * actually exposes (audited 2026-12-17): url/title/loading/
 * loadProgress/canGoBack/canGoForward, goBack/goForward/
 * reload/stop/loadHtml/runJavaScript, and loadingChanged's
 * loadRequest (url/status/errorString) mapped to
 * loadStarted/loadSucceeded/loadFailed below. There is no
 * zoom, find-in-page, user-agent, settings/cache, new-window
 * or scroll API in the plugin — none is faked here. (CSS zoom
 * via runJavaScript is possible; the browser app does that.)
 *
 * Broad by design: Dims sizing, round/square adaptation via
 * DeviceSpecs.hasRoundScreen, no model/screen/RAM assumptions.
 * One view = one web process; embed one, not many.
 *
 * Runtime dependency: wpewebkit-qtwpe-qml-plugin (meta-webkit).
 * The component is pure QML, so host apps build without the
 * engine and declare the plugin as a package dependency.
 *
 * Onscreen keyboard: if your app has text entry (its own
 * address field, or web-page forms), also declare
 * asteroid-virtualkeyboard and select its "watch" style —
 * QT_VIRTUALKEYBOARD_STYLE=watch in your runscript and/or
 * VirtualKeyboardSettings.styleName = "watch" at your app
 * root (QT_IM_MODULE=qtvirtualkeyboard comes from the
 * launcher config). This component deliberately does not set
 * the style itself: it is a process-global, and forcing it
 * (plus the Settings import) on every host app would break
 * embedders that manage their own keyboard.
 */
import QtQuick
import org.asteroid.controls
import org.asteroid.utils
import org.wpewebkit.qtwpe

Item {
    id: root

    // --- Public API ---
    property alias url: web.url
    readonly property alias title: web.title
    readonly property alias loading: web.loading
    readonly property alias loadProgress: web.loadProgress
    readonly property alias canGoBack: web.canGoBack
    readonly property alias canGoForward: web.canGoForward

    // Show the AsteroidOS chrome (scrim + buttons + progress).
    property bool chromeVisible: true
    // Show the built-in offline/error page on load failure.
    // Turn off to handle loadFailed yourself.
    property bool errorPageVisible: true
    readonly property bool errorVisible: errorOverlay.visible
    readonly property string failedUrl: internal.failedUrl
    readonly property string errorString: internal.errorString

    signal loadStarted(url url)
    signal loadSucceeded(url url)
    signal loadFailed(url url, string errorString)
    signal loadStopped(url url)
    // Chrome buttons the host app owns the screens for.
    signal addressRequested()
    signal homeRequested()

    function goBack() { web.goBack() }
    function goForward() { web.goForward() }
    function reload() { web.reload() }
    function stop() { web.stop() }
    function loadHtml(html, baseUrl) { web.loadHtml(html, baseUrl) }
    function runJavaScript(script, callback) {
        web.runJavaScript(script, callback)
    }
    function retry() {
        var u = internal.failedUrl
        internal.failedUrl = ""
        internal.errorString = ""
        if (u !== "" && u !== "about:blank")
            web.url = u
        else
            web.reload()
    }
    function dismissError() {
        internal.failedUrl = ""
        internal.errorString = ""
    }

    readonly property bool round: DeviceSpecs.hasRoundScreen

    QtObject {
        id: internal
        property string failedUrl: ""
        property string errorString: ""
        function hostOf(u) {
            var m = /^[a-z][a-z0-9+.-]*:\/\/([^\/:?#]+)/i.exec(u)
            return m ? m[1] : u
        }
    }

    WPEView {
        id: web
        anchors.fill: parent
        url: "about:blank"
        // loadingChanged carries a WPEViewLoadRequest
        // (url/status/errorString) — the plugin's load-failed
        // path. Cancelled loads arrive as LoadStoppedStatus.
        onLoadingChanged: function(loadRequest) {
            if (!loadRequest)
                return
            // WPEQtView::LoadStatus order from the header:
            // Started=0, Stopped=1, Succeeded=2, Failed=3.
            // Numeric comparison avoids depending on how the
            // plugin exposes the C++ enum to QML.
            var u = loadRequest.url.toString()
            if (loadRequest.status === 0) {
                root.loadStarted(loadRequest.url)
            } else if (loadRequest.status === 2) {
                internal.failedUrl = ""
                internal.errorString = ""
                root.loadSucceeded(loadRequest.url)
            } else if (loadRequest.status === 3) {
                internal.failedUrl = u
                internal.errorString = loadRequest.errorString
                root.loadFailed(loadRequest.url,
                                loadRequest.errorString)
            } else if (loadRequest.status === 1) {
                root.loadStopped(loadRequest.url)
            }
        }
    }

    // Browsing chrome: gradient scrim + bare IconButtons, no
    // container (PageHeader's gradient, inverted). Round:
    // Dims.l(15) buttons, Dims.l(2) spacing, Dims.l(9) bottom
    // margin — glyph corners stay inside the inscribed circle
    // (checked numerically). Square gets Dims.l(18) buttons.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Dims.h(30)
        visible: root.chromeVisible && !errorOverlay.visible
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#00000000" }
            GradientStop { position: 0.2; color: "#55000000" }
            GradientStop { position: 0.8; color: "#dd000000" }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.round ? Dims.l(9)
                                         : Dims.iconButtonMargin
        spacing: Dims.l(root.round ? 2 : 5)
        visible: root.chromeVisible && !errorOverlay.visible

        IconButton {
            width: Dims.l(root.round ? 15 : 18)
            height: width
            iconName: "ios-arrow-back"
            iconColor: web.canGoBack ? "#FFFFFF" : "#555555"
            onClicked: if (web.canGoBack) web.goBack()
        }
        IconButton {
            width: Dims.l(root.round ? 15 : 18)
            height: width
            iconName: web.loading ? "ios-close" : "ios-refresh"
            onClicked: web.loading ? web.stop() : web.reload()
        }
        IconButton {
            width: Dims.l(root.round ? 15 : 18)
            height: width
            iconName: "ios-search-outline"
            onClicked: root.addressRequested()
        }
        IconButton {
            width: Dims.l(root.round ? 15 : 18)
            height: width
            iconName: "ios-home-outline"
            onClicked: root.homeRequested()
        }
    }

    // Load progress: thin white bar at the very top edge.
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        height: Math.max(2, Dims.l(0.8))
        width: parent.width * Math.min(web.loadProgress, 100) / 100
        color: "#FFFFFF"
        visible: root.chromeVisible && web.loading
    }

    // Offline/error page: AsteroidOS list page over the view.
    // The usual case is simply no network (WLAN is a manual
    // ConnMan setup; nothing here turns it on). The engine's
    // errorString is shown as-is, no invented error codes.
    Item {
        id: errorOverlay
        anchors.fill: parent
        visible: root.errorPageVisible && internal.failedUrl !== ""

        FlatMesh {
            anchors.fill: parent
            centerColor: "#222222"
            outerColor: "#000000"
            animated: false
        }

        PageHeader {
            text: qsTr("Can't load page")
            z: 5
        }

        Flickable {
            anchors.fill: parent
            contentHeight: errorColumn.height
            clip: true

            Column {
                id: errorColumn
                width: parent.width

                Item { width: parent.width; height: parent.width * 0.2 }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Dims.l(20)
                    height: width
                    name: "ios-wifi-outline"
                    color: "#FFFFFF"
                }

                Label {
                    width: parent.width - Dims.w(root.round ? 30 : 20)
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: "#FFFFFF"
                    font.pixelSize: Dims.l(7)
                    text: internal.failedUrl !== ""
                          ? internal.hostOf(internal.failedUrl)
                          : qsTr("No connection")
                }

                Label {
                    width: parent.width - Dims.w(root.round ? 30 : 20)
                    anchors.horizontalCenter: parent.horizontalCenter
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: "#8e8e8e"
                    font.pixelSize: Dims.l(5.5)
                    visible: internal.errorString !== ""
                    text: internal.errorString
                }

                ListItem {
                    title: qsTr("Retry")
                    iconName: "ios-refresh"
                    onClicked: root.retry()
                }
                ListItem {
                    title: qsTr("Address")
                    iconName: "ios-search-outline"
                    onClicked: root.addressRequested()
                }
                ListItem {
                    title: qsTr("Home")
                    iconName: "ios-home-outline"
                    onClicked: root.homeRequested()
                }

                Item { width: parent.width; height: parent.width * 0.2 }
            }
        }
    }
}
