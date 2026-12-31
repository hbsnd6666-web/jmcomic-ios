import Foundation

// 对应 entry/src/main/ets/network/DownloadService.ets（章节级下载队列 + 断点续传）

@MainActor
final class DownloadService: ObservableObject {
    static let shared = DownloadService()

    @Published var tasks: [DownloadTask] = []

    private var running = false
    private var initialized = false

    private init() {}

    func initialize() {
        guard !initialized else { return }
        initialized = true
        tasks = Storage.shared.loadDownloadTasks()
        for i in tasks.indices {
            if tasks[i].status == .downloading || tasks[i].status == .queued {
                tasks[i].status = .paused
            }
        }
        persist()
    }

    func enqueue(albumId: Int, albumName: String, chapterName: String, photoId: String, scrambleId: Int) {
        let task = DownloadTask(
            taskId: UUID().uuidString,
            albumId: albumId,
            albumName: albumName,
            chapterName: chapterName,
            photoId: photoId,
            scrambleId: scrambleId,
            status: .queued,
            totalImages: 0,
            completedImages: 0,
            addTime: Int64(Date().timeIntervalSince1970)
        )
        tasks.append(task)
        persist()
        start()
    }

    func pause(_ taskId: String) {
        guard let idx = tasks.firstIndex(where: { $0.taskId == taskId }) else { return }
        tasks[idx].status = .paused
        persist()
    }

    func resume(_ taskId: String) {
        guard let idx = tasks.firstIndex(where: { $0.taskId == taskId }) else { return }
        tasks[idx].status = .queued
        persist()
        start()
    }

    func delete(_ taskId: String) {
        tasks.removeAll { $0.taskId == taskId }
        persist()
    }

    func clearCompleted() {
        tasks.removeAll { $0.status == .done }
        persist()
    }

    private func persist() {
        Storage.shared.saveDownloadTasks(tasks)
    }

    private func start() {
        guard !running else { return }
        running = true
        Task {
            await drainQueue()
            running = false
        }
    }

    private func drainQueue() async {
        while let idx = tasks.firstIndex(where: { $0.status == .queued }) {
            await runTask(at: idx)
        }
    }

    private func runTask(at index: Int) async {
        tasks[index].status = .downloading
        tasks[index].errorMsg = ""
        persist()

        let taskId = tasks[index].taskId
        let photoId = tasks[index].photoId
        let scrambleId = tasks[index].scrambleId
        let albumId = tasks[index].albumId

        do {
            let pictureData = try await ApiService.shared.getChapterPictures(photoId: photoId, scrambleId: scrambleId)
            let images = pictureData.pictures.images
            tasks[index].totalImages = images.count
            persist()

            let folder = Storage.shared.downloadDirectory()
                .appendingPathComponent("\(albumId)", isDirectory: true)
                .appendingPathComponent(photoId, isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            for img in images {
                let path = folder.appendingPathComponent(img.imgName)
                if FileManager.default.fileExists(atPath: path.path) {
                    if let current = tasks.firstIndex(where: { $0.taskId == taskId }) {
                        tasks[current].completedImages += 1
                        persist()
                    }
                    continue
                }
                let raw = try await HttpClient.shared.downloadBinary(url: img.imgUrl, headers: APP_HEADERS_IMAGE)
                let num = ImageScramble.segmentationNum(
                    scrambleId: pictureData.pictures.scrambleId,
                    photoId: Int(photoId) ?? 0,
                    filename: (img.imgName as NSString).deletingPathExtension
                )
                let output = ImageScramble.descramble(raw, num: num) ?? raw
                try output.write(to: path)
                if let current = tasks.firstIndex(where: { $0.taskId == taskId }) {
                    tasks[current].completedImages += 1
                    tasks[current].currentImageName = img.imgName
                    persist()
                }
            }
            if let current = tasks.firstIndex(where: { $0.taskId == taskId }) {
                tasks[current].status = .done
                persist()
            }
        } catch {
            if let current = tasks.firstIndex(where: { $0.taskId == taskId }) {
                tasks[current].status = .error
                tasks[current].errorMsg = error.localizedDescription
                persist()
            }
        }
    }
}
