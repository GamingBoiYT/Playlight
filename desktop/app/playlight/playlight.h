#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QUrl>

// Everything Playlight adds to the window: look, the PC link buttons,
// the last game played on each PC, and updates from GitHub.
class Playlight : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString theme READ theme WRITE setTheme NOTIFY themeChanged)
    Q_PROPERTY(bool dark READ dark NOTIFY themeChanged)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(QString updateVersion READ updateVersion NOTIFY updateChanged)
    Q_PROPERTY(bool updateReady READ updateReady NOTIFY updateChanged)

public:
    explicit Playlight(QObject* parent = nullptr);

    QString theme() const;
    void setTheme(const QString& theme);
    bool dark() const;
    QString version() const;
    QString updateVersion() const { return m_UpdateVersion; }
    bool updateReady() const { return !m_Download.isEmpty(); }

    Q_INVOKABLE QString link(const QString& key) const;
    Q_INVOKABLE void setLink(const QString& key, const QString& url);
    Q_INVOKABLE void openLink(const QString& key, const QString& done);

    Q_INVOKABLE QString setting(const QString& key, const QString& fallback) const;
    Q_INVOKABLE void setSetting(const QString& key, const QString& value);

    Q_INVOKABLE int lastAppId(const QString& pc) const;
    Q_INVOKABLE QString lastAppName(const QString& pc) const;
    Q_INVOKABLE void setLastApp(const QString& pc, int id, const QString& name);

    // Downloads a newer release in the background when there is one
    Q_INVOKABLE void checkForUpdates(bool asked);
    // Installs the downloaded update and starts the app again
    Q_INVOKABLE void restartToUpdate();

    // Installs a downloaded update as the app closes
    void installOnExit();

    static int versionCode(const QString& version);

signals:
    void themeChanged();
    void updateChanged();
    void message(const QString& text);

private:
    void download(const QUrl& url, const QString& version);
    bool install(bool relaunch);
    static QString assetName();

    QNetworkAccessManager m_Network;
    QString m_UpdateVersion;
    QString m_Download;
    bool m_Busy = false;
};
