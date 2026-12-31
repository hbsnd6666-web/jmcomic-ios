import SwiftUI

struct ChapterRoute: Hashable, Identifiable {
    let photoId: String
    let scrambleId: Int
    let albumId: Int
    let albumName: String
    let chapterName: String
    var id: String { photoId }
}

struct AlbumDetailView: View {
    let albumId: Int
    let initialTitle: String

    @State private var detail: JmAlbumDetail?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isFavorite = false
    @State private var path = NavigationPath()
    @State private var favoriteFolders: [FavoriteFolderItem] = []
    @State private var showFolderPicker = false

    var body: some View {
        NavigationStack(path: $path) {
        ScrollView {
            if isLoading {
                ProgressView().padding(.top, 40)
            } else if let error = errorMessage {
                VStack(spacing: 12) {
                    Text(error).font(.caption).foregroundStyle(.secondary)
                    Button("重试") { Task { await load() } }
                }
                .padding()
            } else if let d = detail {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 14) {
                        AsyncImage(url: URL(string: ApiService.shared.getImageUrl(imgName: d.image, photoId: String(d.id)))) { phase in
                            switch phase {
                            case .success(let img): img.resizable().scaledToFit()
                            default: Rectangle().fill(Color.secondary.opacity(0.15))
                            }
                        }
                        .frame(width: 110, height: 150)
                        .cornerRadius(8)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(d.name).font(.title3.weight(.bold))
                            Text(d.author.joined(separator: ", ")).font(.subheadline).foregroundStyle(.secondary)
                            Text(d.category?.title ?? "").font(.caption).foregroundStyle(.secondary)
                            Text("观看 \(d.totalViews) · 喜欢 \(d.likes) · 评论 \(d.commentTotal)")
                                .font(.caption2).foregroundStyle(.secondary)
                            HStack {
                                Button(isFavorite ? "已收藏" : "收藏") {
                                    Task { await toggleFavorite() }
                                }
                                .buttonStyle(.bordered)
                                if let progress = Storage.shared.loadProgress()[d.id] {
                                    Button("继续阅读") {
                                        path.append(ChapterRoute(
                                            photoId: progress.photoId, scrambleId: SCRAMBLE_220980,
                                            albumId: d.id, albumName: d.name, chapterName: progress.chapterName
                                        ))
                                    }
                                    .buttonStyle(.borderedProminent)
                                }
                            }
                        }
                    }
                    .padding(.horizontal)

                    if !d.description.isEmpty {
                        Text(d.description).font(.footnote).foregroundStyle(.secondary).padding(.horizontal)
                    }

                    if !d.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(d.tags, id: \.self) { tag in
                                    Text(tag).font(.caption2).padding(.horizontal, 8).padding(.vertical, 4)
                                        .background(Color.secondary.opacity(0.12)).cornerRadius(6)
                                }
                            }
                        }
                        .padding(.horizontal)
                    }

                    Divider()

                    NavigationLink {
                        AlbumCommentView(albumId: albumId, albumName: d.name)
                    } label: {
                        HStack {
                            Label("评论 (\(d.commentTotal))", systemImage: "bubble.left")
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .font(.subheadline)
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                    }
                    .buttonStyle(.plain)

                    Divider()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("章节 (\(d.series.count))").font(.headline).padding(.horizontal)
                        ForEach(d.series, id: \.id) { chapter in
                            Button {
                                path.append(ChapterRoute(
                                    photoId: chapter.id, scrambleId: SCRAMBLE_220980,
                                    albumId: d.id, albumName: d.name, chapterName: chapter.name
                                ))
                            } label: {
                                HStack {
                                    Text(chapter.name).font(.subheadline)
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }
                                .padding(.horizontal)
                                .padding(.vertical, 10)
                            }
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }
                .padding(.vertical)
            }
        }
        .navigationTitle(initialTitle)
        .navigationDestination(for: ChapterRoute.self) { route in
            ReaderView(route: route)
        }
        .confirmationDialog("移动到收藏夹", isPresented: $showFolderPicker) {
            ForEach(favoriteFolders) { folder in
                Button(folder.name) {
                    Task { await moveToFolder(folder.fid) }
                }
            }
            Button("取消", role: .cancel) {}
        }
        .task { await load() }
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            let result = try await ApiService.shared.getAlbumDetail(albumId: albumId)
            if let d = result.data {
                detail = d
                isFavorite = d.isFavorite
            } else {
                errorMessage = result.message.isEmpty ? "专辑数据为空" : result.message
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func toggleFavorite() async {
        guard ApiService.shared.session != nil else {
            errorMessage = "请先登录后再收藏"
            return
        }
        do {
            _ = try await ApiService.shared.toggleFavorite(albumId: String(albumId))
            isFavorite.toggle()
            if isFavorite && Storage.shared.loadSettings().favoriteSelectFolder {
                let res = try await ApiService.shared.getFavorites(page: 1)
                favoriteFolders = res.data?.folderList ?? []
                if !favoriteFolders.isEmpty { showFolderPicker = true }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func moveToFolder(_ folderId: String) async {
        do {
            _ = try await ApiService.shared.moveFavoriteToFolder(albumId: String(albumId), folderId: folderId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
