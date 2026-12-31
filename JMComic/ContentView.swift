import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem {
                    Label("首页", systemImage: "house.fill")
                }
            SearchView()
                .tabItem {
                    Label("搜索", systemImage: "magnifyingglass")
                }
            DownloadView()
                .tabItem {
                    Label("下载", systemImage: "arrow.down.circle.fill")
                }
            ProfileView()
                .tabItem {
                    Label("我的", systemImage: "person.fill")
                }
        }
        .tint(.red)
        .onAppear {
            if let s = Storage.shared.loadSession() {
                ApiService.shared.restoreSession(s)
            }
            DownloadService.shared.initialize()
        }
    }
}
