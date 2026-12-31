import SwiftUI
import UIKit

struct DownloadView: View {
    @ObservedObject private var service = DownloadService.shared
    @State private var exportError: String?
    @State private var shareURL: URL?

    var body: some View {
        NavigationStack {
            List {
                if service.tasks.isEmpty {
                    Text("暂无下载任务").foregroundStyle(.secondary)
                } else {
                    ForEach(service.tasks) { task in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(task.albumName).font(.subheadline.weight(.medium))
                            Text(task.chapterName).font(.caption).foregroundStyle(.secondary)
                            HStack {
                                Text(task.status.text).font(.caption2)
                                if task.totalImages > 0 {
                                    Text("\(task.completedImages)/\(task.totalImages) · \(task.progress)%")
                                        .font(.caption2).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if task.status == .downloading || task.status == .queued {
                                    Button("暂停") { service.pause(task.taskId) }
                                } else if task.status == .paused || task.status == .error {
                                    Button("继续") { service.resume(task.taskId) }
                                }
                                Button("导出 ZIP") { export(task) }
                                Button("删除", role: .destructive) { service.delete(task.taskId) }
                            }
                            .buttonStyle(.borderless)
                            if !task.errorMsg.isEmpty {
                                Text(task.errorMsg).font(.caption2).foregroundStyle(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
                if let err = exportError {
                    Section { Text(err).font(.caption).foregroundStyle(.red) }
                }
            }
            .navigationTitle("下载")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("清理已完成") { service.clearCompleted() }
                }
            }
            .onAppear { service.initialize() }
        }
    }

    private func export(_ task: DownloadTask) {
        exportError = nil
        do {
            let url = try ZipExporter.exportAlbum(albumId: task.albumId, albumName: task.albumName)
            shareURL = url
            presentShare(url)
        } catch {
            exportError = error.localizedDescription
        }
    }

    private func presentShare(_ url: URL) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first?.rootViewController else { return }
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = root.view
        root.present(vc, animated: true)
    }
}
