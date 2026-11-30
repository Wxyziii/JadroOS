import QtQuick
import QtWebEngine

Window {
    id: window
    readonly property string startUrl: Qt.application.arguments[Qt.application.arguments.length - 1]
    // Explicit user-provided HTTPS entry point, or the local benchmark server.
    readonly property var allowedOrigin: /^(https:\/\/[^/]+|http:\/\/127\.0\.0\.1:[0-9]+)(?:\/|$)/.exec(startUrl)
    width: 850
    height: 580
    visible: true
    title: web.title || "Qt WebEngine spike"

    WebEngineProfile {
        id: isolated
        storageName: "jadro-spike"
        offTheRecord: false
    }

    WebEngineView {
        id: web
        anchors.fill: parent
        profile: isolated
        url: window.allowedOrigin ? window.startUrl : "about:blank"

        onNavigationRequested: request => {
            const target = window.allowedOrigin ? window.allowedOrigin[1] : "";
            const location = request.url.toString();
            if (request.isMainFrame && location !== target && !location.startsWith(target + "/")) {
                request.reject();
                console.info("External top-level navigation declined");
            }
        }
        onNewWindowRequested: request => console.info("New window declined")
        onPermissionRequested: permission => permission.deny()
        onLoadingChanged: info => {
            if (info.status === WebEngineView.LoadSucceededStatus)
                console.info("SPIKE LOAD OK", web.title);
            if (info.status === WebEngineView.LoadFailedStatus)
                console.info("SPIKE LOAD FAILED", info.errorCode);
        }
    }
}
