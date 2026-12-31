import SwiftUI

// 对应 pages/SectionMorePage.ets

struct SectionMoreView: View {
    let title: String
    let source: String

    @State private var albums: [RespJmAlbumInfo] = []
    @State private var page = 0
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var hasMore = true

    var body: some View {
        Group {
            if isLoading && albums.isEmpty {
                ProgressView("加载中...").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = errorMessage, albums.isEmpty {
                VStack(spacing: 12) {
                    Text(err).font(.caption).foregroundStyle(.secondary)
                    Button("重新加载") { Task { await load(reset: true) } }
                }
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        ForEach(albums) { album in
                            NavigationLink(value: album) { AlbumCard(album: album) }
                        }
                    }
                    .padding()
                    if hasMore {
                        Button(isLoading ? "加载中..." : "加载更多") {
                            page += 1
                            Task { await load(reset: false) }
                        }
                        .disabled(isLoading)
                        .padding()
                    } else if !albums.isEmpty {
                        Text("没有更多了").font(.caption2).foregroundStyle(.secondary).padding()
                    }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load(reset: true) }
        .navigationDestination(for: RespJmAlbumInfo.self) { album in
            AlbumDetailView(albumId: album.id, initialTitle: album.name)
        }
        .task { await load(reset: true) }
    }

    private func load(reset: Bool) async {
        if reset { page = 0; albums = []; errorMessage = nil; hasMore = true }
        isLoading = true
        do {
            let items: [RespJmAlbumInfo]
            if source == SECTION_SOURCE_LATEST {
                let result = try await ApiService.shared.getLatest(page: page)
                items = result.data ?? []
                if items.isEmpty { hasMore = false }
            } else {
                let result = try await ApiService.shared.getPromote(page: page)
                items = (result.data ?? []).flatMap { $0.content }
                if items.isEmpty { hasMore = false }
            }
            if reset { albums = items }
            else { albums.append(contentsOf: items) }
            if !items.isEmpty { Storage.shared.saveCachedAlbums(albums, forKey: "more:\(source)") }
        } catch {
            errorMessage = error.localizedDescription
            if albums.isEmpty { albums = Storage.shared.loadCachedAlbums(forKey: "more:\(source)") }
        }
        isLoading = false
    }
}
