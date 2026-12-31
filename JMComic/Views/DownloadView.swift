import SwiftUI

struct DownloadView: View {
    @ObservedObject private var service = DownloadService.shared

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
                                Button("删除") { service.delete(task.taskId) }
                            }
                            if !task.errorMsg.isEmpty {
                                Text(task.errorMsg).font(.caption2).foregroundStyle(.red)
                            }
                        }
                        .padding(.vertical, 4)
                    }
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
}
