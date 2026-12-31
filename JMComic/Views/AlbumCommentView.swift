import SwiftUI

// 对应 pages/AlbumCommentPage.ets 与 common/CommentItem.ets

struct AlbumCommentView: View {
    let albumId: Int
    let albumName: String

    @State private var comments: [CommentInfoRaw] = []
    @State private var page = 1
    @State private var total = 0
    @State private var isLoading = false
    @State private var isBusy = false
    @State private var errorMessage: String?
    @State private var inputText = ""
    @State private var replyTarget: CommentInfoRaw?
    @State private var toast: String?

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if isLoading && comments.isEmpty {
                    ProgressView("加载中...").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let err = errorMessage, comments.isEmpty {
                    VStack(spacing: 10) {
                        Text(err).font(.caption).foregroundStyle(.secondary)
                        Button("重新加载") { Task { await load(reset: true) } }
                    }
                    .padding()
                } else {
                    List {
                        if let reply = replyTarget {
                            Section {
                                HStack {
                                    Text("回复 \(reply.username)").font(.caption).foregroundStyle(.secondary)
                                    Spacer()
                                    Button("取消") { replyTarget = nil }
                                }
                            }
                        }
                        ForEach(comments) { item in
                            commentRow(item)
                            ForEach(item.replys) { sub in
                                commentRow(sub, indent: true)
                            }
                        }
                        if !comments.isEmpty {
                            Section {
                                if isLoading {
                                    ProgressView("加载更多...")
                                } else if comments.count < total {
                                    Button("加载更多") {
                                        page += 1
                                        Task { await load(reset: false) }
                                    }
                                } else {
                                    Text("没有更多了").font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }

            if let toast = toast {
                Text(toast)
                    .font(.caption)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(Color.secondary.opacity(0.12))
            }

            HStack(spacing: 8) {
                TextField(replyTarget == nil ? "发表评论..." : "回复 \(replyTarget?.username ?? "")", text: $inputText)
                    .textFieldStyle(.roundedBorder)
                Button("发送") { Task { await send() } }
                    .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty || isBusy)
                    .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)
        }
        .navigationTitle("评论 (\(total))")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load(reset: true) }
    }

    @ViewBuilder
    private func commentRow(_ item: CommentInfoRaw, indent: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                if indent { Image(systemName: "arrow.turn.down.right").font(.caption2).foregroundStyle(.secondary) }
                Text(item.username).font(.subheadline.weight(.semibold))
                Spacer()
                Text(item.addtime).font(.caption2).foregroundStyle(.secondary)
            }
            Text(item.content).font(.footnote)
            HStack(spacing: 14) {
                Label("\(item.likes)", systemImage: "heart")
                    .font(.caption2).foregroundStyle(.secondary)
                Button("回复") {
                    replyTarget = item
                    inputText = ""
                }
                .font(.caption2)
            }
        }
        .padding(.vertical, 4)
        .padding(.leading, indent ? 16 : 0)
    }

    private func load(reset: Bool) async {
        if reset { page = 1; comments = []; errorMessage = nil }
        isLoading = true
        do {
            let data = try await ApiService.shared.getComments(mode: "manhua", albumId: String(albumId), page: page)
            total = data.total
            if reset { comments = data.list }
            else { comments.append(contentsOf: data.list) }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func send() async {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        isBusy = true
        do {
            let msg = try await ApiService.shared.sendComment(
                albumId: String(albumId), comment: text, commentId: replyTarget?.cid ?? ""
            )
            toast = msg
            inputText = ""
            replyTarget = nil
            await load(reset: true)
        } catch {
            toast = error.localizedDescription
        }
        isBusy = false
    }
}
