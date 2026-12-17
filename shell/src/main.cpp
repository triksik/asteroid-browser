/*
 * Copyright (C) 2019 - Florent Revest <revestflo@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

/*
 * Open-url entry point (2026-12-17): anything on the watch can
 * open a URL in the browser, as the landing point for a future
 * phone share-sheet/BLE profile.
 *
 * Two routes, because invoker --single-instance drops arguments
 * when an instance is already running (it only raises the
 * window; mapplauncherd lock-file mechanism):
 *  - cold start: `asteroid-cosmic-surf https://example.org` — the
 *    runscript forwards "$@" through invoker, the booster calls
 *    main() with those arguments, and argv[1] becomes the
 *    initial URL (overriding last-URL restore);
 *  - already running: D-Bus org.asteroid.cosmicsurf
 *    /org/asteroid/cosmicsurf OpenUrl(s). The runscript tries this
 *    first when given a URL, so `asteroid-cosmic-surf <url>` works
 *    in both cases.
 *
 * Only http/https (and about:blank) are accepted; anything else
 * is rejected here and again in QML normalize().
 */

#include <asteroidapp.h>

#include <QDBusConnection>
#include <QFile>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickItem>
#include <QQuickView>
#include <QScreen>
#include <QUrl>

class BrowserBridge : public QObject
{
    Q_OBJECT
public:
    explicit BrowserBridge(QObject *parent = nullptr)
        : QObject(parent)
    {
    }

    static bool isAcceptable(const QString &url)
    {
        if (url == QStringLiteral("about:blank"))
            return true;
        const QUrl parsed(url);
        return parsed.isValid()
            && (parsed.scheme() == QStringLiteral("http")
                || parsed.scheme() == QStringLiteral("https"))
            && !parsed.host().isEmpty();
    }

public slots:
    // D-Bus: org.asteroid.cosmicsurf.OpenUrl(s) -> b
    bool OpenUrl(const QString &url)
    {
        if (!isAcceptable(url))
            return false;
        emit openUrlRequested(url);
        return true;
    }

signals:
    void openUrlRequested(const QString &url);
};

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(AsteroidApp::application(argc, argv));
    QScopedPointer<QQuickView> view(AsteroidApp::createView());

    BrowserBridge bridge;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        bus.registerService(QStringLiteral("org.asteroid.cosmicsurf"));
        bus.registerObject(QStringLiteral("/org/asteroid/cosmicsurf"), &bridge,
                           QDBusConnection::ExportAllSlots);
    }

    QString initialUrl;
    const QStringList args = app->arguments();
    if (args.size() > 1 && BrowserBridge::isAcceptable(args.at(1)))
        initialUrl = args.at(1);

    view->rootContext()->setContextProperty(QStringLiteral("browserBridge"),
                                            &bridge);

    // Same entry-point resolution as AsteroidApp::main().
    QString uri = app->applicationName();
    if (uri.startsWith(QStringLiteral("asteroid-")))
        uri = uri.mid(qstrlen("asteroid-"));
    if (!uri.isEmpty())
        uri[0] = uri[0].toUpper();
    const QString cachegenPath = QStringLiteral(":/") + uri
        + QStringLiteral("/main.qml");
    if (QFile::exists(cachegenPath))
        view->setSource(QUrl(QStringLiteral("qrc") + cachegenPath));
    else
        view->setSource(QUrl(QStringLiteral("qrc:/main.qml")));

    if (!initialUrl.isEmpty() && view->rootObject())
        view->rootObject()->setProperty("initialUrl", initialUrl);

    view->resize(app->primaryScreen()->size());
    view->show();
    return app->exec();
}

#include "main.moc"
