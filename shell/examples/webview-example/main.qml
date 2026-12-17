/*
 * Minimal AsteroidWebView embedding example.
 *
 * Everything a host app needs: import the module, drop the
 * component in, set a url, handle address/home requests if
 * the chrome is on. History, bookmarks, zoom etc. are the
 * host app's business (see ../../src/main.qml, the browser).
 *
 * Package dependencies to declare: wpewebkit-qtwpe-qml-plugin
 * (the engine plugin), and asteroid-virtualkeyboard if your
 * app has text entry — then select its "watch" style as
 * below (and/or QT_VIRTUALKEYBOARD_STYLE=watch in your
 * runscript). The wrapper does not force the keyboard style;
 * it is a process-global the host app owns.
 */
import QtQuick
import QtQuick.VirtualKeyboard.Settings
import org.asteroid.controls
import org.asteroid.webview

Application {
    id: app
    centerColor: "#222222"
    outerColor: "#000000"

    Component.onCompleted:
        VirtualKeyboardSettings.styleName = "watch"

    AsteroidWebView {
        id: web
        anchors.fill: parent
        url: "https://asteroidos.org"

        // Chrome is on by default; set chromeVisible: false
        // for a bare view, errorPageVisible: false to handle
        // onLoadFailed yourself.
        onAddressRequested: web.url = "https://en.wikipedia.org"
        onHomeRequested: web.url = "https://asteroidos.org"
        onLoadFailed: function(url, errorString) {
            console.log("load failed", url, errorString)
        }
    }
}
