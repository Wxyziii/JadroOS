#include <QApplication>
#include <QUrl>
#include <QWebEngineView>

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    if (argc != 2) {
        return 1;
    }

    const QUrl url(QString::fromLocal8Bit(argv[1]));
    if (url.scheme() != QStringLiteral("http") || url.host() != QStringLiteral("127.0.0.1")) {
        return 1;
    }

    QWebEngineView view;
    view.resize(850, 580);
    view.load(url);
    view.show();
    return app.exec();
}
