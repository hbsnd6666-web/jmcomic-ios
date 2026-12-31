import SwiftUI

struct ContentView: View {
    @ObservedObject private var theme = ThemeManager.shared

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首页", systemImage: "house.fill") }
            SearchView()
                .tabItem { Label("搜索", systemImage: "magnifyingglass") }
            LibraryView()
                .tabItem { Label("书库", systemImage: "books.vertical.fill") }
            DownloadView()
                .tabItem { Label("下载", systemImage: "arrow.down.circle.fill") }
            ProfileView()
                .tabItem { Label("我的", systemImage: "person.fill") }
        }
        .tint(theme.accent.color)
        .preferredColorScheme(theme.appearance.colorScheme)
        .onAppear {
            if let s = Storage.shared.loadSession() {
                ApiService.shared.restoreSession(s)
            }
            DownloadService.shared.initialize()
        }
    }
}
