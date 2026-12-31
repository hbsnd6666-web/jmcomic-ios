import Foundation

// 本地持久化：账号、阅读进度、缓存列表、设置、下载任务
// 使用 JSON 文件存储，避免额外依赖，便于直接编译

struct ReadingProgress: Codable {
    var albumId: Int
    var albumName: String
    var chapterName: String
    var photoId: String
    var page: Int
    var updateTime: TimeInterval
}

struct AppSettings: Codable {
    var theme: String = "system"
    var accent: String = "red"
    var readerMode: String = "vertical"
    var showThumbnails: Bool = true
    var downloadConcurrent: Int = 1
    var favoriteSelectFolder: Bool = false
    var downloadAutoFavorite: Bool = false
    var searchPageSize: Int = 20
    var readCacheDays: Int = 30
    var exportedDays: Int = 30
}

struct SavedAccount: Codable, Identifiable {
    var username: String
    var password: String
    var nickname: String
    var level: Int
    var levelName: String
    var session: UserSession?
    var id: String { username }
}

final class Storage {
    static let shared = Storage()

    private let dir: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private init() {
        let paths = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)
        dir = paths[0].appendingPathComponent("JMComicData", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private func fileURL(_ name: String) -> URL {
        return dir.appendingPathComponent(name)
    }

    private func load<T: Codable>(_ name: String, fallback: T) -> T {
        guard let data = try? Data(contentsOf: fileURL(name)),
              let value = try? decoder.decode(T.self, from: data) else { return fallback }
        return value
    }

    private func save<T: Codable>(_ value: T, name: String) {
        if let data = try? encoder.encode(value) {
            try? data.write(to: fileURL(name), options: .atomic)
        }
    }

    // 账号
    func loadSession() -> UserSession? {
        return load("session.json", fallback: Optional<UserSession>.none)
    }

    func saveSession(_ session: UserSession?) {
        if let s = session { save(s, name: "session.json") }
        else { try? FileManager.default.removeItem(at: fileURL("session.json")) }
    }

    // 阅读进度
    func loadProgress() -> [Int: ReadingProgress] {
        let list = load("progress.json", fallback: [ReadingProgress]())
        var map: [Int: ReadingProgress] = [:]
        for item in list { map[item.albumId] = item }
        return map
    }

    func saveProgress(_ progress: ReadingProgress) {
        var map = loadProgress()
        map[progress.albumId] = progress
        save(Array(map.values), name: "progress.json")
    }

    func deleteProgress(albumId: Int) {
        var map = loadProgress()
        map.removeValue(forKey: albumId)
        save(Array(map.values), name: "progress.json")
    }

    // 下载任务
    func loadDownloadTasks() -> [DownloadTask] {
        return load("downloads.json", fallback: [DownloadTask]())
    }

    func saveDownloadTasks(_ tasks: [DownloadTask]) {
        save(tasks, name: "downloads.json")
    }

    // 设置
    func loadSettings() -> AppSettings {
        return load("settings.json", fallback: AppSettings())
    }

    func saveSettings(_ settings: AppSettings) {
        save(settings, name: "settings.json")
    }

    // 列表缓存
    func loadCachedAlbums(forKey key: String) -> [RespJmAlbumInfo] {
        let all = load("cache.json", fallback: [String: [RespJmAlbumInfo]]())
        return all[key] ?? []
    }

    func saveCachedAlbums(_ albums: [RespJmAlbumInfo], forKey key: String) {
        var all = load("cache.json", fallback: [String: [RespJmAlbumInfo]]())
        all[key] = albums
        save(all, name: "cache.json")
    }

    func imageCacheDirectory() -> URL {
        let url = dir.appendingPathComponent("Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func downloadDirectory() -> URL {
        let url = dir.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    // 多账号
    func loadAccounts() -> [SavedAccount] {
        return load("accounts.json", fallback: [SavedAccount]())
    }

    func saveAccounts(_ accounts: [SavedAccount]) {
        save(accounts, name: "accounts.json")
    }

    func recordAccount(_ session: UserSession, password: String, savePassword: Bool) {
        var accounts = loadAccounts()
        let item = SavedAccount(
            username: session.username,
            password: savePassword ? password : "",
            nickname: session.username,
            level: session.level,
            levelName: session.levelName,
            session: session
        )
        accounts.removeAll { $0.username == session.username }
        accounts.insert(item, at: 0)
        saveAccounts(accounts)
    }

    // 缓存统计与清理
    func directorySize(_ url: URL) -> Int64 {
        guard let files = FileManager.default.subpathsOfDirectory(atPath: url.path) else { return 0 }
        var total: Int64 = 0
        for f in files {
            let p = url.appendingPathComponent(f)
            if let attrs = try? FileManager.default.attributesOfItem(atPath: p.path),
               let size = attrs[.size] as? NSNumber {
                total += size.int64Value
            }
        }
        return total
    }

    @discardableResult
    func clearDirectory(_ url: URL) -> Int {
        guard let files = FileManager.default.subpathsOfDirectory(atPath: url.path) else { return 0 }
        var count = 0
        for f in files {
            let p = url.appendingPathComponent(f)
            if (try? FileManager.default.removeItem(at: p)) != nil { count += 1 }
        }
        return count
    }

    func zipExportDirectory() -> URL {
        let url = dir.appendingPathComponent("ZipExport", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    func clearTempCache() {
        let tmp = dir.appendingPathComponent("ZipExport", isDirectory: true)
        clearDirectory(tmp)
        clearDirectory(imageCacheDirectory())
    }

    func clearImageCache() {
        clearDirectory(imageCacheDirectory())
        clearDirectory(downloadDirectory())
    }

    func clearReadPositions() {
        var map = loadProgress()
        for (id, var item) in map {
            item.page = 0
            map[id] = item
        }
        save(Array(map.values), name: "progress.json")
    }

    func clearReadHistory() {
        save([ReadingProgress](), name: "progress.json")
        save([String: [RespJmAlbumInfo]](), name: "cache.json")
    }
}
