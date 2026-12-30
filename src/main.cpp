// SPDX-License-Identifier: GPL-3.0-or-later
#include <QApplication>
#include <QCommandLineParser>
#include <QIcon>
#include <QLocale>
#include <QQmlApplicationEngine>
#include <QTranslator>

int main(int argc, char *argv[])
{
    QApplication app(argc, argv); // the file dialogs of Plasma need the one with widgets
    app.setApplicationName(QStringLiteral("waldrich-connect"));
    app.setApplicationVersion(QStringLiteral(APP_VERSION));
    app.setDesktopFileName(QStringLiteral(APP_ID));
    app.setApplicationDisplayName(QStringLiteral("Connect"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral(APP_ID), QIcon(QStringLiteral(":/icon.svg"))));

    QTranslator translator;
    if (translator.load(QLocale(), QStringLiteral("waldrich-connect"), QStringLiteral("_"), QStringLiteral(":/i18n")))
        app.installTranslator(&translator);

    QCommandLineParser parser;
    parser.addHelpOption();
    parser.addVersionOption();
    const QCommandLineOption device(QStringLiteral("device"), QCoreApplication::translate("main", "Open this device"), QStringLiteral("id"));
    parser.addOption(device);
    parser.process(app);

    QQmlApplicationEngine engine;
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app, [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.setInitialProperties({{QStringLiteral("wanted"), parser.value(device)}});
    engine.loadFromModule("WaldrichConnect", "Main");
    return app.exec();
}
