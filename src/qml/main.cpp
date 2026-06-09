#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickImageProvider>
#include <QTimer>
#include <QCache>
#include <QMutex>
#include <QIcon>
#include <QScreen>
#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QMimeData>
#include <QObject>
#include <QMimeDatabase>
#include <QProcess>
#include <QSettings>
#include <QPalette>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QVariant>

class FileOps : public QObject
{
    Q_OBJECT

public:
    using QObject::QObject;

    Q_INVOKABLE bool copyToClipboard(const QVariantList &paths, bool cut)
    {
        QClipboard *clipboard = QGuiApplication::clipboard();
        if (!clipboard) {
            return false;
        }

        QList<QUrl> urls;
        QStringList uriLines;

        for (const QVariant &pathValue : paths) {
            const QString path = localPath(pathValue.toString());
            if (path.isEmpty()) {
                continue;
            }

            const QUrl url = QUrl::fromLocalFile(path);
            urls.append(url);
            uriLines.append(url.toString());
        }

        if (urls.isEmpty()) {
            return false;
        }

        auto *mimeData = new QMimeData();
        mimeData->setUrls(urls);
        mimeData->setText(uriLines.join(QLatin1Char('\n')));

        QStringList gnomeLines;
        gnomeLines.append(cut ? QStringLiteral("cut") : QStringLiteral("copy"));
        gnomeLines.append(uriLines);
        mimeData->setData(
            QStringLiteral("x-special/gnome-copied-files"),
            gnomeLines.join(QLatin1Char('\n')).toUtf8()
        );

        clipboard->setMimeData(mimeData);
        return true;
    }

    Q_INVOKABLE QStringList clipboardFilePaths() const
    {
        QStringList paths;
        const QClipboard *clipboard = QGuiApplication::clipboard();
        if (!clipboard) {
            return paths;
        }

        const QMimeData *mimeData = clipboard->mimeData();
        if (!mimeData) {
            return paths;
        }

        if (mimeData->hasFormat(QStringLiteral("x-special/gnome-copied-files"))) {
            const QString data = QString::fromUtf8(
                mimeData->data(QStringLiteral("x-special/gnome-copied-files"))
            );
            const QStringList lines = data.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
            for (int i = 1; i < lines.size(); ++i) {
                const QString path = localPath(lines.at(i).trimmed());
                if (!path.isEmpty()) {
                    paths.append(path);
                }
            }
            if (!paths.isEmpty()) {
                return paths;
            }
        }

        if (mimeData->hasUrls()) {
            const QList<QUrl> urls = mimeData->urls();
            for (const QUrl &url : urls) {
                if (url.isLocalFile()) {
                    paths.append(url.toLocalFile());
                }
            }
            if (!paths.isEmpty()) {
                return paths;
            }
        }

        const QStringList textLines = mimeData->text().split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        for (const QString &line : textLines) {
            const QString path = localPath(line.trimmed());
            if (!path.isEmpty() && QFileInfo::exists(path)) {
                paths.append(path);
            }
        }

        return paths;
    }

    Q_INVOKABLE QString clipboardMode() const
    {
        const QClipboard *clipboard = QGuiApplication::clipboard();
        if (!clipboard) {
            return QStringLiteral("copy");
        }

        const QMimeData *mimeData = clipboard->mimeData();
        if (!mimeData) {
            return QStringLiteral("copy");
        }

        if (!mimeData->hasFormat(QStringLiteral("x-special/gnome-copied-files"))) {
            return QStringLiteral("copy");
        }

        const QString data = QString::fromUtf8(
            mimeData->data(QStringLiteral("x-special/gnome-copied-files"))
        );
        const QString firstLine = data.section(QLatin1Char('\n'), 0, 0).trimmed();
        return firstLine == QStringLiteral("cut")
            ? QStringLiteral("cut")
            : QStringLiteral("copy");
    }

    Q_INVOKABLE bool hasClipboardFiles() const
    {
        return !clipboardFilePaths().isEmpty();
    }

    Q_INVOKABLE QString uniquePath(const QString &parentPath, const QString &fileName)
    {
        const QString localParentPath = localPath(parentPath);
        if (localParentPath.isEmpty() || fileName.isEmpty() || fileName.contains('/')) {
            return QString();
        }

        QDir parent(localParentPath);
        QString candidate = parent.absoluteFilePath(fileName);
        if (!QFileInfo::exists(candidate)) {
            return candidate;
        }

        const QFileInfo info(fileName);
        const QString base = info.completeBaseName().isEmpty()
            ? fileName
            : info.completeBaseName();
        const QString suffix = info.suffix();

        for (int index = 2; index < 10000; ++index) {
            const QString numberedName = suffix.isEmpty()
                ? QStringLiteral("%1 copy %2").arg(base).arg(index)
                : QStringLiteral("%1 copy %2.%3").arg(base).arg(index).arg(suffix);
            candidate = parent.absoluteFilePath(numberedName);
            if (!QFileInfo::exists(candidate)) {
                return candidate;
            }
        }

        return QString();
    }

    Q_INVOKABLE bool copyItem(const QString &sourcePath, const QString &targetPath)
    {
        const QString localSourcePath = localPath(sourcePath);
        const QString localTargetPath = localPath(targetPath);
        if (localSourcePath.isEmpty() || localTargetPath.isEmpty() || localSourcePath == localTargetPath) {
            return false;
        }

        const QFileInfo sourceInfo(localSourcePath);
        if (!sourceInfo.exists()) {
            return false;
        }

        if (sourceInfo.isDir()) {
            return copyDirectory(localSourcePath, localTargetPath);
        }

        QDir().mkpath(QFileInfo(localTargetPath).absolutePath());
        return QFile::copy(localSourcePath, localTargetPath);
    }

    Q_INVOKABLE bool moveItem(const QString &sourcePath, const QString &targetPath)
    {
        const QString localSourcePath = localPath(sourcePath);
        const QString localTargetPath = localPath(targetPath);
        if (localSourcePath.isEmpty() || localTargetPath.isEmpty() || localSourcePath == localTargetPath) {
            return false;
        }

        QDir().mkpath(QFileInfo(localTargetPath).absolutePath());
        if (QDir().rename(localSourcePath, localTargetPath)) {
            return true;
        }

        if (!copyItem(localSourcePath, localTargetPath)) {
            return false;
        }

        const QFileInfo sourceInfo(localSourcePath);
        return sourceInfo.isDir()
            ? QDir(localSourcePath).removeRecursively()
            : QFile::remove(localSourcePath);
    }

    Q_INVOKABLE bool renameItem(const QString &path, const QString &newName)
    {
        if (path.isEmpty() || newName.isEmpty() || newName.contains('/')) {
            return false;
        }

        const QFileInfo info(path);
        const QString target = info.dir().absoluteFilePath(newName);
        return QDir().rename(path, target);
    }

    Q_INVOKABLE bool createFolder(const QString &parentPath, const QString &name)
    {
        if (parentPath.isEmpty() || name.isEmpty() || name.contains('/')) {
            return false;
        }

        QDir dir(parentPath);
        return dir.mkpath(name);
    }

    Q_INVOKABLE bool moveToTrash(const QString &path)
    {
        if (path.isEmpty()) {
            return false;
        }

        const int code = QProcess::execute(QStringLiteral("gio"), {
            QStringLiteral("trash"),
            path
        });
        return code == 0;
    }

    Q_INVOKABLE bool openTerminalAt(const QString &path)
    {
        QString localTargetPath = localPath(path);
        if (localTargetPath.isEmpty()) {
            return false;
        }

        QFileInfo info(localTargetPath);
        if (info.exists() && !info.isDir()) {
            localTargetPath = info.absolutePath();
            info.setFile(localTargetPath);
        }

        if (!info.exists() || !info.isDir()) {
            return false;
        }

#ifdef Q_OS_WIN
        const QString cmd = QStandardPaths::findExecutable(QStringLiteral("cmd.exe"));
        if (!cmd.isEmpty()) {
            return QProcess::startDetached(cmd, {
                QStringLiteral("/K"),
                QStringLiteral("cd"),
                QStringLiteral("/d"),
                QDir::toNativeSeparators(info.absoluteFilePath())
            });
        }
        return false;
#else
        struct TerminalCommand {
            QString executable;
            QStringList arguments;
        };

        const QString dir = info.absoluteFilePath();
        const QList<TerminalCommand> commands = {
            { QStringLiteral("kitty"), { QStringLiteral("--working-directory"), dir } },
            { QStringLiteral("konsole"), { QStringLiteral("--workdir"), dir } },
            { QStringLiteral("gnome-terminal"), { QStringLiteral("--working-directory"), dir } },
            { QStringLiteral("xfce4-terminal"), { QStringLiteral("--working-directory"), dir } },
            { QStringLiteral("alacritty"), { QStringLiteral("--working-directory"), dir } },
            { QStringLiteral("qterminal"), { QStringLiteral("-w"), dir } },
            { QStringLiteral("x-terminal-emulator"), { QStringLiteral("-e"), QStringLiteral("sh"), QStringLiteral("-lc"), QStringLiteral("cd \"$1\" && exec ${SHELL:-sh}"), QStringLiteral("sh"), dir } },
            { QStringLiteral("xterm"), { QStringLiteral("-e"), QStringLiteral("sh"), QStringLiteral("-lc"), QStringLiteral("cd \"$1\" && exec ${SHELL:-sh}"), QStringLiteral("sh"), dir } }
        };

        for (const TerminalCommand &command : commands) {
            const QString executable = QStandardPaths::findExecutable(command.executable);
            if (!executable.isEmpty() && QProcess::startDetached(executable, command.arguments)) {
                return true;
            }
        }

        return false;
#endif
    }

private:
    QString localPath(const QString &path) const
    {
        const QUrl url(path);
        return url.isLocalFile() ? url.toLocalFile() : path;
    }

    bool copyDirectory(const QString &sourcePath, const QString &targetPath)
    {
        QDir sourceDir(sourcePath);
        if (!sourceDir.exists()) {
            return false;
        }

        QDir targetDir(targetPath);
        if (!targetDir.exists() && !QDir().mkpath(targetPath)) {
            return false;
        }

        const QFileInfoList entries = sourceDir.entryInfoList(
            QDir::NoDotAndDotDot | QDir::AllEntries | QDir::Hidden | QDir::System
        );

        for (const QFileInfo &entry : entries) {
            const QString sourceEntryPath = entry.absoluteFilePath();
            const QString targetEntryPath = targetDir.absoluteFilePath(entry.fileName());

            if (entry.isDir()) {
                if (!copyDirectory(sourceEntryPath, targetEntryPath)) {
                    return false;
                }
            } else if (!QFile::copy(sourceEntryPath, targetEntryPath)) {
                return false;
            }
        }

        return true;
    }
};

class SystemInfo : public QObject
{
    Q_OBJECT
    Q_PROPERTY(double totalBytes READ totalBytes NOTIFY storageChanged)
    Q_PROPERTY(double availableBytes READ availableBytes NOTIFY storageChanged)
    Q_PROPERTY(double usedBytes READ usedBytes NOTIFY storageChanged)
    Q_PROPERTY(double usagePercent READ usagePercent NOTIFY storageChanged)
    Q_PROPERTY(QString storagePath READ storagePath WRITE setStoragePath NOTIFY storagePathChanged)
    Q_PROPERTY(bool isDarkSystem READ isDarkSystem NOTIFY systemThemeChanged)

public:
    explicit SystemInfo(QObject *parent = nullptr)
        : QObject(parent)
    {
        m_isDarkSystem = detectDarkSystem();
        refreshStorage();

        m_timer = new QTimer(this);
        connect(m_timer, &QTimer::timeout, this, &SystemInfo::refresh);
        m_timer->start(2000);
    }

    double totalBytes() const { return static_cast<double>(m_totalBytes); }
    double availableBytes() const { return static_cast<double>(m_availableBytes); }
    double usedBytes() const { return static_cast<double>(m_usedBytes); }
    double usagePercent() const
    {
        if (m_totalBytes <= 0) {
            return 0.0;
        }
        return (static_cast<double>(m_usedBytes) / static_cast<double>(m_totalBytes)) * 100.0;
    }
    QString storagePath() const { return m_storagePath; }
    bool isDarkSystem() const { return m_isDarkSystem; }

    void setStoragePath(const QString &path)
    {
        const QString cleanPath = path.isEmpty() ? QDir::rootPath() : QDir::cleanPath(path);
        if (cleanPath == m_storagePath) {
            return;
        }
        m_storagePath = cleanPath;
        emit storagePathChanged();
        refreshStorage();
    }

    Q_INVOKABLE void refresh()
    {
        refreshStorage();
        const bool dark = detectDarkSystem();
        if (dark != m_isDarkSystem) {
            m_isDarkSystem = dark;
            emit systemThemeChanged();
        }
    }

signals:
    void storageChanged();
    void storagePathChanged();
    void systemThemeChanged();

private:
    void refreshStorage()
    {
        QStorageInfo storage(m_storagePath.isEmpty() ? QDir::rootPath() : m_storagePath);
        if (!storage.isValid() || !storage.isReady()) {
            storage = QStorageInfo::root();
        }
        storage.refresh();

        const qint64 total = qMax<qint64>(0, storage.bytesTotal());
        const qint64 available = qMax<qint64>(0, storage.bytesAvailable());
        const qint64 used = qMax<qint64>(0, total - available);

        if (total == m_totalBytes && available == m_availableBytes && used == m_usedBytes) {
            return;
        }

        m_totalBytes = total;
        m_availableBytes = available;
        m_usedBytes = used;
        emit storageChanged();
    }

    bool detectDarkSystem() const
    {
        const QPalette palette = QGuiApplication::palette();
        return palette.color(QPalette::Window).lightness() < 128;
    }

    QString m_storagePath = QDir::rootPath();
    qint64 m_totalBytes = 0;
    qint64 m_availableBytes = 0;
    qint64 m_usedBytes = 0;
    bool m_isDarkSystem = false;
    QTimer *m_timer = nullptr;
};

// Image provider to expose system/theme icons and file icons to QML
class FileIconProvider : public QQuickImageProvider
{
public:
    FileIconProvider()
        : QQuickImageProvider(QQuickImageProvider::Image)
    {}

    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override
    {
        const int target = requestedSize.width() > 0 ? requestedSize.width() : 48;
        if (size) *size = QSize(target, target);

        const QString activeTheme = effectiveThemeName();
        const QString cacheKey = activeTheme + QLatin1Char(':') + QString::number(target) + QLatin1Char(':') + id;

        {
            QMutexLocker locker(&m_mutex);
            if (m_cache.contains(cacheKey)) {
                return *m_cache.object(cacheKey);
            }
        }

        QString key = id;
        int lastSlash = key.lastIndexOf('/');
        if (lastSlash != -1) {
            QString maybeVer = key.mid(lastSlash + 1);
            bool ok = false;
            maybeVer.toInt(&ok);
            if (ok || (maybeVer.startsWith('v') && maybeVer.mid(1).toInt(&ok) > 0 && ok)) {
                key = key.left(lastSlash);
            }
        }

        QStringList parts = key.split(QLatin1Char('/'));
        QString type = parts.value(0);
        QString arg;
        if (parts.size() > 1) {
            arg = key.mid(type.length() + 1);
        }

        QIcon icon;
        if (type == QLatin1String("file")) {
            const QString path = QUrl::fromPercentEncoding(arg.toUtf8());
            icon = iconForFile(path);
        } else if (type == QLatin1String("theme")) {
            const QString iconName = QUrl::fromPercentEncoding(arg.toUtf8());
            icon = themedIcon(iconName.split(QLatin1Char(','), Qt::SkipEmptyParts));
        } else if (type == QLatin1String("mime")) {
            const QString mimeName = QUrl::fromPercentEncoding(arg.toUtf8());
            icon = iconForMime(mimeName);
        } else {
            const QString iconName = QUrl::fromPercentEncoding(id.toUtf8());
            icon = themedIcon({ iconName });
        }

        QPixmap pix = icon.pixmap(QSize(target, target));
        if (pix.isNull()) {
            QIcon fallback(QStringLiteral(":/icons/folder.png"));
            pix = fallback.pixmap(QSize(target, target));
        }

        QImage img = pix.toImage();

        {
            QMutexLocker locker(&m_mutex);
            m_cache.insert(cacheKey, new QImage(img));
        }

        return img;
    }

    void clearCache()
    {
        QMutexLocker locker(&m_mutex);
        m_cache.clear();
    }

private:
    QString effectiveThemeName() const
    {
        const QString gtkTheme = QSettings(
            QDir::homePath() + QStringLiteral("/.config/gtk-3.0/settings.ini"),
            QSettings::IniFormat
        ).value(QStringLiteral("Settings/gtk-icon-theme-name")).toString();
        if (!gtkTheme.isEmpty()) {
            return gtkTheme;
        }

        const QString kdeTheme = QSettings(
            QDir::homePath() + QStringLiteral("/.config/kdeglobals"),
            QSettings::IniFormat
        ).value(QStringLiteral("Icons/Theme")).toString();
        if (!kdeTheme.isEmpty()) {
            return kdeTheme;
        }

        const QString qtTheme = QIcon::themeName();
        if (!qtTheme.isEmpty()) {
            return qtTheme;
        }

        return QStringLiteral("hicolor");
    }

    QIcon themedIcon(const QStringList &names) const
    {
        const QString currentTheme = QIcon::themeName();
        const QString effectiveTheme = effectiveThemeName();
        const QStringList themes = uniqueList({
            currentTheme,
            effectiveTheme,
            QStringLiteral("breeze"),
            QStringLiteral("Breeze"),
            QStringLiteral("Adwaita"),
            QStringLiteral("Papirus"),
            QStringLiteral("Tela"),
            QStringLiteral("Fluent"),
            QStringLiteral("Qogir"),
            QStringLiteral("hicolor")
        });

        const QStringList fallbacks = {
            QStringLiteral("text-x-generic"),
            QStringLiteral("application-octet-stream"),
            QStringLiteral("unknown")
        };

        for (const QString &theme : themes) {
            QIcon::setThemeName(theme);
            for (const QString &name : names) {
                if (name.trimmed().isEmpty()) {
                    continue;
                }
                QIcon icon = QIcon::fromTheme(name.trimmed());
                if (!icon.isNull()) {
                    QIcon::setThemeName(currentTheme);
                    return icon;
                }
            }
        }

        for (const QString &theme : themes) {
            QIcon::setThemeName(theme);
            for (const QString &name : fallbacks) {
                QIcon icon = QIcon::fromTheme(name);
                if (!icon.isNull()) {
                    QIcon::setThemeName(currentTheme);
                    return icon;
                }
            }
        }

        QIcon::setThemeName(currentTheme);
        return QIcon(QStringLiteral(":/icons/folder.png"));
    }

    QIcon iconForFile(const QString &path) const
    {
        const QFileInfo info(path);
        if (info.isSymLink()) {
            return themedIcon({ QStringLiteral("emblem-symbolic-link"), QStringLiteral("folder-symlink"), QStringLiteral("folder") });
        }

        if (info.isDir()) {
            return themedIcon(folderIconNames(info));
        }

        QMimeDatabase db;
        const QMimeType mt = db.mimeTypeForFile(info, QMimeDatabase::MatchExtension);
        return iconForMimeType(mt);
    }

    QIcon iconForMime(const QString &mimeName) const
    {
        QMimeDatabase db;
        return iconForMimeType(db.mimeTypeForName(mimeName));
    }

    QIcon iconForMimeType(const QMimeType &mt) const
    {
        QStringList names;
        if (mt.isValid()) {
            names << mt.iconName();
            names << mt.genericIconName();
            names << mt.name().replace(QLatin1Char('/'), QLatin1Char('-'));
        }
        names << QStringLiteral("text-x-generic") << QStringLiteral("application-octet-stream");
        return themedIcon(uniqueList(names));
    }

    QStringList folderIconNames(const QFileInfo &info) const
    {
        const QString name = info.fileName().toLower();
        QStringList names;

        if (name == QLatin1String("desktop")) {
            names << QStringLiteral("user-desktop") << QStringLiteral("folder-desktop");
        } else if (name == QLatin1String("documents")) {
            names << QStringLiteral("folder-documents") << QStringLiteral("folder-document");
        } else if (name == QLatin1String("downloads") || name == QLatin1String("download")) {
            names << QStringLiteral("folder-download") << QStringLiteral("folder-downloads");
        } else if (name == QLatin1String("pictures") || name == QLatin1String("images")) {
            names << QStringLiteral("folder-pictures") << QStringLiteral("folder-images");
        } else if (name == QLatin1String("music")) {
            names << QStringLiteral("folder-music");
        } else if (name == QLatin1String("videos") || name == QLatin1String("movies")) {
            names << QStringLiteral("folder-videos") << QStringLiteral("folder-video");
        } else if (name == QLatin1String("templates")) {
            names << QStringLiteral("folder-templates");
        } else if (name == QLatin1String("public")) {
            names << QStringLiteral("folder-publicshare") << QStringLiteral("folder-public");
        } else if (name == QLatin1String("trash")) {
            names << QStringLiteral("user-trash") << QStringLiteral("user-trash-full");
        }

        names << QStringLiteral("folder");
        return uniqueList(names);
    }

    QStringList uniqueList(const QStringList &items) const
    {
        QStringList result;
        for (const QString &item : items) {
            if (!item.isEmpty() && !result.contains(item)) {
                result.append(item);
            }
        }
        return result;
    }

    QCache<QString, QImage> m_cache{20000};
    QMutex m_mutex;
};

// Watches QIcon theme name for changes and notifies QML via signals
class IconThemeWatcher : public QObject
{
    Q_OBJECT
public:
    IconThemeWatcher(QObject *parent = nullptr)
        : QObject(parent)
    {
        m_current = detectTheme();
        if (!m_current.isEmpty() && QIcon::themeName() != m_current) {
            QIcon::setThemeName(m_current);
        }
        m_timer = new QTimer(this);
        connect(m_timer, &QTimer::timeout, this, &IconThemeWatcher::checkTheme);
        m_timer->start(1000);
    }

    QString theme() const { return m_current; }

signals:
    void themeChanged(const QString &newTheme);

private slots:
    void checkTheme()
    {
        const QString now = detectTheme();
        if (now != m_current) {
            m_current = now;
            if (!now.isEmpty()) {
                QIcon::setThemeName(now);
            }
            emit themeChanged(now);
        }
    }

private:
    QString detectTheme() const
    {
        const QString gtkTheme = QSettings(
            QDir::homePath() + QStringLiteral("/.config/gtk-3.0/settings.ini"),
            QSettings::IniFormat
        ).value(QStringLiteral("Settings/gtk-icon-theme-name")).toString();
        if (!gtkTheme.isEmpty()) {
            return gtkTheme;
        }

        const QString kdeTheme = QSettings(
            QDir::homePath() + QStringLiteral("/.config/kdeglobals"),
            QSettings::IniFormat
        ).value(QStringLiteral("Icons/Theme")).toString();
        if (!kdeTheme.isEmpty()) {
            return kdeTheme;
        }

        const QString qtTheme = QIcon::themeName();
        if (!qtTheme.isEmpty()) {
            return qtTheme;
        }

        return QStringLiteral("hicolor");
    }

    QString m_current;
    QTimer *m_timer;
};

int main(int argc, char *argv[])
{
    // Prefer Wayland by default, while still allowing callers/tests to override it.
    if (qEnvironmentVariableIsEmpty("QT_QPA_PLATFORM")) {
        qputenv("QT_QPA_PLATFORM", "wayland");
    }

    QGuiApplication app(argc, argv);

    // Set application metadata
    app.setApplicationName("Rootlink");
    app.setApplicationVersion("1.0.0");
    app.setApplicationDisplayName("File Manager");

    if (QIcon::themeName().isEmpty()) {
        const QString gtkTheme = QSettings(
            QDir::homePath() + QStringLiteral("/.config/gtk-3.0/settings.ini"),
            QSettings::IniFormat
        ).value(QStringLiteral("Settings/gtk-icon-theme-name")).toString();
        const QString kdeTheme = QSettings(
            QDir::homePath() + QStringLiteral("/.config/kdeglobals"),
            QSettings::IniFormat
        ).value(QStringLiteral("Icons/Theme")).toString();

        if (!gtkTheme.isEmpty()) {
            QIcon::setThemeName(gtkTheme);
        } else if (!kdeTheme.isEmpty()) {
            QIcon::setThemeName(kdeTheme);
        }
    }
    QIcon::setFallbackThemeName(QStringLiteral("hicolor"));

    // Prefer a system file-manager icon (KDE/GNOME common names), fallback to bundled icon
    QIcon appIcon;
    const QStringList tryNames = { QStringLiteral("system-file-manager"), QStringLiteral("org.kde.dolphin"), QStringLiteral("application-x-directory"), QStringLiteral("file-manager"), QStringLiteral("folder") };
    for (const QString &n : tryNames) {
        appIcon = QIcon::fromTheme(n);
        if (!appIcon.isNull()) break;
    }
    if (appIcon.isNull()) appIcon = QIcon(":/icons/folder.png");
    app.setWindowIcon(appIcon);

    // Create QML engine
    QQmlApplicationEngine engine;
    QQmlContext *rootContext = engine.rootContext();

    // Create and register the image provider and theme watcher
    FileIconProvider *iconProvider = new FileIconProvider();
    engine.addImageProvider(QStringLiteral("fileicon"), iconProvider);

    IconThemeWatcher *iconWatcher = new IconThemeWatcher(&engine);
    // Expose the watcher to QML so UI can respond
    rootContext->setContextProperty("iconThemeWatcher", iconWatcher);
    // When theme changes, clear provider cache so new icons are loaded
    QObject::connect(iconWatcher, &IconThemeWatcher::themeChanged, iconProvider, [iconProvider](const QString &){
        iconProvider->clearCache();
    });

    // Set context properties that can be accessed from QML
    const QString defaultHomePath = QStringLiteral("/home/ravi");
    const QString initialPath = argc > 1
        ? QDir::cleanPath(QString::fromLocal8Bit(argv[1]))
        : defaultHomePath;
    rootContext->setContextProperty("initialPath", initialPath);
    rootContext->setContextProperty("homePath", defaultHomePath);
    rootContext->setContextProperty("userName", QString::fromLocal8Bit(qgetenv("USER")));
    FileOps fileOps;
    rootContext->setContextProperty("fileOps", &fileOps);
    SystemInfo systemInfo;
    rootContext->setContextProperty("systemInfo", &systemInfo);
    
    // Add filesystem bridge
    // rootContext->setContextProperty("fileSystemBridge", ...);
    
    // Add theme bridge
    // rootContext->setContextProperty("themeBridge", ...);

    // Load main QML file
    engine.addImportPath(":/qml");
    const QUrl url(QStringLiteral("qrc:/qml/main.qml"));

    engine.load(url);
    if (engine.rootObjects().isEmpty()) {
        qCritical() << "Failed to load QML";
        return -1;
    }

    return app.exec();
}

#include "main.moc"
