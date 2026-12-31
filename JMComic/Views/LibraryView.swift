import SwiftUI

// 对应 Index.ets 中 ProfilePage 的收藏夹与观看历史功能

struct LibraryView: View {
    @ObservedObject private var theme = ThemeManager.shared
    @State private var tab = 0
    @State private var session = ApiService.shared.session
    @State private var showLogin = false

    @State private var favorites: [FavoriteAlbumItem] = []
    @State private var folders: [FavoriteFolderItem] = []
    @State private var selectedFolder = "0"
    @State private var favPage = 1
    @State private var favHasMore = true

    @State private var watchList: [RespJmAlbumInfo] = []
    @State private var watchPage = 1
    @State private var watchHasMore = true

    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var toast: String?
    @State private var newFolderName = ""
    @State private var showNewFolder = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("", selection: $tab) {
                    Text("我的收藏").tag(0)
                    Text("浏览历史").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                Group {
                    if session == nil {
                        VStack(spacing: 14) {
                            Image(systemName: "person.crop.circle").font(.system(size: 48)).foregroundStyle(.secondary)
                            Text("登录后查看收藏与浏览历史").font(.subheadline).foregroundStyle(.secondary)
                            Button("去登录") { showLogin = true }.buttonStyle(.borderedProminent)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        content
                    }
                }
            }
            .navigationTitle("书库")
            .toolbar {
                if session != nil && tab == 0 {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showNewFolder = true } label: { Image(systemName: "folder.badge.plus") }
                    }
                }
            }
            .sheet(isPresented: $showLogin) { LoginView { session = $0 } }
            .alert("新建收藏夹", isPresented: $showNewFolder) {
                TextField("收藏夹名称", text: $newFolderName)
                Button("取消", role: .cancel) {}
                Button("创建") { Task { await createFolder() } }
            }
            .onAppear {
                session = ApiService.shared.session ?? Storage.shared.loadSession()
                if let s = session { ApiService.shared.restoreSession(s) }
                Task { await loadAll(reset: true) }
            }
        }
    }

    @ViewBuilder
    private var content: some View {
        Group {
            if isLoading && favorites.isEmpty && watchList.isEmpty {
                ProgressView("加载中...").frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = errorMessage, favorites.isEmpty && watchList.isEmpty {
                VStack(spacing: 10) {
                    Text(err).font(.caption).foregroundStyle(.secondary)
                    Button("重新加载") { Task { await loadAll(reset: true) } }
                }
            } else if tab == 0 {
                List {
                    if !folders.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                folderChip("0", "全部")
                                ForEach(folders) { f in folderChip(f.fid, f.name) }
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowInsets(EdgeInsets(top: 4, leading: 12, bottom: 4, trailing: 12))
                    }
                    ForEach(favorites) { item in
                        HStack(spacing: 10) {
                            NavigationLink {
                                AlbumDetailView(albumId: item.id, initialTitle: item.name)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name).font(.subheadline.weight(.medium)).lineLimit(1)
                                    Text(item.author.joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer()
                            Button("移除") { Task { await removeFavorite(item) } }
                                .font(.caption).buttonStyle(.bordered)
                        }
                        .padding(.vertical, 2)
                    }
                    if favHasMore && !favorites.isEmpty {
                        Button("加载更多") {
                            favPage += 1
                            Task { await loadFavorites(reset: false) }
                        }
                    }
                }
                .listStyle(.plain)
                .refreshable { await loadAll(reset: true) }
            } else {
                List {
                    ForEach(watchList) { item in
                        HStack(spacing: 10) {
                            NavigationLink {
                                AlbumDetailView(albumId: item.id, initialTitle: item.name)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.name).font(.subheadline.weight(.medium)).lineLimit(1)
                                    Text(item.author.joined(separator: ", ")).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                                }
                            }
                            Spacer()
                            Button("删除") { Task { await deleteWatch(item) } }
                                .font(.caption).buttonStyle(.bordered)
                        }
                        .padding(.vertical, 2)
                    }
                    if watchHasMore && !watchList.isEmpty {
                        Button("加载更多") {
                            watchPage += 1
                            Task { await loadWatchList(reset: false) }
                        }
                    }
                }
                .listStyle(.plain)
                .refreshable { await loadAll(reset: true) }
            }
        }
        .overlay(alignment: .bottom) {
            if let toast = toast {
                Text(toast).font(.caption).padding(8).background(.regularMaterial).cornerRadius(8)
                    .padding(.bottom, 20)
            }
        }
    }

    private func folderChip(_ id: String, _ name: String) -> some View {
        Button {
            selectedFolder = id
            favPage = 1
            Task { await loadFavorites(reset: true) }
        } label: {
            Text(name).font(.caption).padding(.horizontal, 12).padding(.vertical, 6)
                .background(selectedFolder == id ? theme.accent.color.opacity(0.18) : Color.secondary.opacity(0.1))
                .cornerRadius(14)
        }
        .buttonStyle(.plain)
    }

    private func loadAll(reset: Bool) async {
        await loadFavorites(reset: reset)
        await loadWatchList(reset: reset)
    }

    private func loadFavorites(reset: Bool) async {
        if reset { favPage = 1; favorites = []; errorMessage = nil; favHasMore = true }
        isLoading = true
        do {
            let res = try await ApiService.shared.getFavorites(page: favPage, folderId: selectedFolder)
            folders = res.data?.folderList ?? []
            let items = res.data?.list ?? []
            if reset { favorites = items } else { favorites.append(contentsOf: items) }
            favHasMore = !items.isEmpty
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func loadWatchList(reset: Bool) async {
        if reset { watchPage = 1; watchList = []; errorMessage = nil; watchHasMore = true }
        isLoading = true
        do {
            let res = try await ApiService.shared.getWatchList(page: watchPage)
            let items = res.data?.content ?? []
            if reset { watchList = items } else { watchList.append(contentsOf: items) }
            watchHasMore = !items.isEmpty
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func removeFavorite(_ item: FavoriteAlbumItem) async {
        do {
            _ = try await ApiService.shared.toggleFavorite(albumId: String(item.id))
            favorites.removeAll { $0.id == item.id }
            toast = "已取消收藏"
        } catch { toast = error.localizedDescription }
    }

    private func deleteWatch(_ item: RespJmAlbumInfo) async {
        do {
            try await ApiService.shared.deleteWatchRecord(albumId: String(item.id))
            watchList.removeAll { $0.id == item.id }
            toast = "已删除观看记录"
        } catch { toast = error.localizedDescription }
    }

    private func createFolder() async {
        let name = newFolderName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        do {
            let res = try await ApiService.shared.manageFavoriteFolder(type: "add", folderName: name)
            folders = res.folderList ?? folders
            newFolderName = ""
            toast = "已创建收藏夹"
        } catch { toast = error.localizedDescription }
    }
}
