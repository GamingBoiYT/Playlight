#include "playlight.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QPalette>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QStyleHints>

#include <stdio.h>

namespace {
const char* RELEASES_API = "https://api.github.com/repos/GamingBoiYT/Playlight/releases/latest";
const char* RELEASES_PAGE = "https://github.com/GamingBoiYT/Playlight/releases/latest";
}

Playlight::Playlight(QObject* parent)
    : QObject(parent)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
    connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged,
            this, &Playlight::themeChanged);
#endif
}

QString Playlight::theme() const
{
    return QSettings().value("playlight/theme", "dark").toString();
}

void Playlight::setTheme(const QString& theme)
{
    QSettings().setValue("playlight/theme", theme);
    emit themeChanged();
}

bool Playlight::dark() const
{
    QString choice = theme();
    if (choice == "system") {
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
        return QGuiApplication::styleHints()->colorScheme() != Qt::ColorScheme::Light;
#else
        return QGuiApplication::palette().color(QPalette::Window).lightness() < 128;
#endif
    }
    return choice != "light";
}

QString Playlight::version() const
{
    return QStringLiteral(PLAYLIGHT_VERSION);
}

QString Playlight::link(const QString& key) const
{
    return QSettings().value("playlight/link/" + key).toString();
}

void Playlight::setLink(const QString& key, const QString& url)
{
    QSettings().setValue("playlight/link/" + key, url.trimmed());
}

void Playlight::openLink(const QString& key, const QString& done)
{
    QUrl url(link(key), QUrl::StrictMode);
    if (url.scheme() != "http" && url.scheme() != "https") {
        emit message(tr("This button has no link yet. Add one in Settings."));
        return;
    }

    QNetworkRequest request(url);
    request.setTransferTimeout(15000);
    QNetworkReply* reply = m_Network.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, done]() {
        reply->deleteLater();
        emit message(reply->error() == QNetworkReply::NoError
                     ? done : tr("Couldn't reach the link. Check the network (and Tailscale)."));
    });
}

QString Playlight::setting(const QString& key, const QString& fallback) const
{
    return QSettings().value(key, fallback).toString();
}

void Playlight::setSetting(const QString& key, const QString& value)
{
    QSettings().setValue(key, value);
}

int Playlight::lastAppId(const QString& pc) const
{
    return QSettings().value("playlight/last/" + pc + "/id").toInt();
}

QString Playlight::lastAppName(const QString& pc) const
{
    return QSettings().value("playlight/last/" + pc + "/name").toString();
}

void Playlight::setLastApp(const QString& pc, int id, const QString& name)
{
    QSettings settings;
    settings.setValue("playlight/last/" + pc + "/id", id);
    settings.setValue("playlight/last/" + pc + "/name", name);
}

int Playlight::versionCode(const QString& version)
{
    QStringList parts = QString(version).remove(QChar('v')).split('.');
    if (parts.size() != 3) {
        return 0;
    }
    bool a, b, c;
    int code = parts[0].toInt(&a) * 10000 + parts[1].toInt(&b) * 100 + parts[2].toInt(&c);
    return a && b && c ? code : 0;
}

QString Playlight::assetName()
{
#if defined(Q_OS_WIN)
    return "Playlight-windows-x64.zip";
#elif defined(Q_OS_DARWIN)
    return "Playlight-macos.zip";
#else
    return "Playlight-linux-x86_64.AppImage";
#endif
}

void Playlight::checkForUpdates(bool asked)
{
    if (m_Busy || updateReady()) {
        if (asked) {
            emit message(updateReady() ? tr("An update is ready. Restart to finish.")
                                       : tr("Already checking…"));
        }
        return;
    }
    m_Busy = true;

    QNetworkRequest request{QUrl(RELEASES_API)};
    request.setHeader(QNetworkRequest::UserAgentHeader, "Playlight");
    request.setTransferTimeout(15000);
    QNetworkReply* reply = m_Network.get(request);
    connect(reply, &QNetworkReply::finished, this, [this, reply, asked]() {
        reply->deleteLater();
        m_Busy = false;

        if (reply->error() != QNetworkReply::NoError) {
            if (asked) emit message(tr("Couldn't check for updates."));
            return;
        }

        QJsonObject release = QJsonDocument::fromJson(reply->readAll()).object();
        QString tag = release.value("tag_name").toString();
        if (versionCode(tag) <= versionCode(version())) {
            if (asked) emit message(tr("You have the newest version."));
            return;
        }

        for (const QJsonValue& value : release.value("assets").toArray()) {
            QJsonObject asset = value.toObject();
            if (asset.value("name").toString() == assetName()) {
                if (asked) emit message(tr("Downloading the update…"));
                download(QUrl(asset.value("browser_download_url").toString()), tag.remove(QChar('v')));
                return;
            }
        }
        if (asked) emit message(tr("The new version isn't ready for this computer yet."));
    });
}

void Playlight::download(const QUrl& url, const QString& version)
{
    m_Busy = true;

    QString folder = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + "/playlight-update";
    QDir(folder).removeRecursively();
    QDir().mkpath(folder);

    QFile* file = new QFile(folder + "/" + assetName(), this);
    if (!file->open(QIODevice::WriteOnly)) {
        delete file;
        m_Busy = false;
        return;
    }

    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader, "Playlight");
    QNetworkReply* reply = m_Network.get(request);
    connect(reply, &QNetworkReply::readyRead, this, [reply, file]() { file->write(reply->readAll()); });
    connect(reply, &QNetworkReply::finished, this, [this, reply, file, version]() {
        reply->deleteLater();
        file->write(reply->readAll());
        file->close();
        m_Busy = false;

        if (reply->error() == QNetworkReply::NoError) {
            m_Download = file->fileName();
            m_UpdateVersion = version;
            emit updateChanged();
        }
        else {
            file->remove();
        }
        file->deleteLater();
    });
}

void Playlight::restartToUpdate()
{
    if (install(true)) {
        QCoreApplication::quit();
    }
    else {
        QDesktopServices::openUrl(QUrl(RELEASES_PAGE));
    }
}

void Playlight::installOnExit()
{
    if (updateReady()) {
        install(false);
    }
}

bool Playlight::install(bool relaunch)
{
    if (m_Download.isEmpty()) {
        return false;
    }
    QString download = m_Download;
    qint64 pid = QCoreApplication::applicationPid();

#if defined(Q_OS_WIN)
    // Windows can't replace a running program, so a small script does it after we close
    QString appDir = QDir::toNativeSeparators(QCoreApplication::applicationDirPath());
    QString exe = QDir::toNativeSeparators(QCoreApplication::applicationFilePath());
    auto quoted = [](QString value) { return "'" + value.replace("'", "''") + "'"; };

    QFile script(QFileInfo(download).dir().filePath("update.ps1"));
    if (!script.open(QIODevice::WriteOnly)) {
        return false;
    }
    QString text = QString("Wait-Process -Id %1 -ErrorAction SilentlyContinue\r\n"
                           "Expand-Archive -LiteralPath %2 -DestinationPath %3 -Force\r\n")
                       .arg(pid)
                       .arg(quoted(QDir::toNativeSeparators(download)), quoted(appDir));
    if (relaunch) {
        text += "Start-Process " + quoted(exe) + "\r\n";
    }
    script.write("\xEF\xBB\xBF" + text.toUtf8());
    script.close();

    m_Download.clear();
    return QProcess::startDetached("powershell.exe",
                                   {"-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden",
                                    "-File", QDir::toNativeSeparators(script.fileName())});
#elif defined(Q_OS_DARWIN)
    // .../Playlight.app/Contents/MacOS
    QDir bundle(QCoreApplication::applicationDirPath());
    bundle.cdUp();
    bundle.cdUp();
    if (!bundle.absolutePath().endsWith(".app") || !QFileInfo(bundle.absolutePath() + "/..").isWritable()) {
        return false;
    }
    QString script = "while kill -0 \"$1\" 2>/dev/null; do sleep 0.5; done; "
                     "tmp=$(mktemp -d) && ditto -x -k \"$2\" \"$tmp\" && [ -d \"$tmp/Playlight.app\" ] "
                     "&& rm -rf \"$3\" && mv \"$tmp/Playlight.app\" \"$3\" "
                     "&& xattr -dr com.apple.quarantine \"$3\" 2>/dev/null; "
                     "[ \"$4\" = 1 ] && open \"$3\"";
    m_Download.clear();
    return QProcess::startDetached("/bin/sh", {"-c", script, "sh", QString::number(pid), download,
                                               bundle.absolutePath(), relaunch ? "1" : "0"});
#else
    Q_UNUSED(pid);
    QString appImage = qEnvironmentVariable("APPIMAGE");
    if (appImage.isEmpty()) {
        return false;
    }
    QString staged = appImage + ".new";
    QFile::remove(staged);
    if (!QFile::copy(download, staged)) {
        return false;
    }
    QFile::setPermissions(staged, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner |
                                  QFile::ReadGroup | QFile::ExeGroup | QFile::ReadOther | QFile::ExeOther);
    // A running program can be renamed over on Linux
    if (::rename(staged.toLocal8Bit().constData(), appImage.toLocal8Bit().constData()) != 0) {
        QFile::remove(staged);
        return false;
    }
    m_Download.clear();
    if (relaunch) {
        QProcess::startDetached(appImage, {});
    }
    return true;
#endif
}
