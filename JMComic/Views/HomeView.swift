import SwiftUI

struct HomeView: View {
    @State private var sections: [JmPromoteSection] = []
    @State private var latest: [RespJmAlbumInfo] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var page = 0

    var body: some View {
        NavigationStack {
            Group {
                if isLoading && sections.isEmpty && latest.isEmpty {
                    ProgressView("加载中...")
                } else if let error = errorMessage, sections.isEmpty, latest.isEmpty {
                    VStack(spacing: 12) {
                        Text("加载失败").font(.headline)
                        Text(error).font(.caption).foregroundStyle(.secondary)
                        Button("重试") { Task { await load() } }
                    }
                    .padding()
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 20) {
                            ForEach(sections, id: \.title) { section in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text(section.title).font(.headline)
                                        Spacer()
                                        NavigationLink("更多") {
                                            SectionMoreView(title: section.title, source: SECTION_SOURCE_PROMOTE)
                                        }
                                        .font(.caption)
                                    }
                                    .padding(.horizontal)
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(section.content) { album in
                                                NavigationLink(value: album) {
                                                    AlbumCard(album: album)
                                                }
                                            }
                                        }
                                        .padding(.horizontal)
                                    }
                                }
                            }
                            if !latest.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack {
                                        Text("最新上传").font(.headline)
                                        Spacer()
                                        NavigationLink("更多") {
                                            SectionMoreView(title: "最新上传", source: SECTION_SOURCE_LATEST)
                                        }
                                        .font(.caption)
                                    }
                                    .padding(.horizontal)
                                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                        ForEach(latest) { album in
                                            NavigationLink(value: album) {
                                                AlbumCard(album: album)
                                            }
                                        }
                                    }
                                    .padding(.horizontal)
                                    Button("加载更多") {
                                        page += 1
                                        Task { await loadMore() }
                                    }
                                    .padding()
                                }
                            }
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("JMComic")
            .refreshable { await load() }
            .navigationDestination(for: RespJmAlbumInfo.self) { album in
                AlbumDetailView(albumId: album.id, initialTitle: album.name)
            }
            .task { await load() }
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        page = 0
        async let promoteTask = ApiService.shared.getPromote(page: 0)
        async let latestTask = ApiService.shared.getLatest(page: 0)
        do {
            let promote = try await promoteTask
            let latestResult = try await latestTask
            if let p = promote.data { sections = p; Storage.shared.saveCachedAlbums(p.flatMap { $0.content }, forKey: "promote") }
            if let l = latestResult.data { latest = l; Storage.shared.saveCachedAlbums(l, forKey: "latest") }
            if promote.data == nil && latestResult.data == nil {
                errorMessage = promote.message.isEmpty ? latestResult.message : promote.message
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        if sections.isEmpty && latest.isEmpty {
            latest = Storage.shared.loadCachedAlbums(forKey: "latest")
        }
        isLoading = false
    }

    private func loadMore() async {
        guard let result = try? await ApiService.shared.getLatest(page: page), let items = result.data else { return }
        latest.append(contentsOf: items)
    }
}

struct AlbumCard: View {
    let album: RespJmAlbumInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            AsyncImage(url: URL(string: ApiService.shared.getImageUrl(imgName: album.image, photoId: String(album.id)))) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFill()
                default:
                    Rectangle().fill(Color.secondary.opacity(0.15))
                        .overlay(Image(systemName: "book.closed").foregroundStyle(.secondary))
                }
            }
            .frame(width: 130, height: 180)
            .clipped()
            .cornerRadius(8)

            Text(album.name).font(.caption).lineLimit(2)
            Text(album.author.joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(width: 130)
    }
}
