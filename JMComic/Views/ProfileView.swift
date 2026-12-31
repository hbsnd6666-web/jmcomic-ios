import SwiftUI

struct ProfileView: View {
    @State private var session: UserSession?
    @State private var showLogin = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                Section("账号") {
                    if let s = session {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(s.username).font(.headline)
                            Text("等级 \(s.level) \(s.levelName) · 金币 \(s.coin)").font(.caption).foregroundStyle(.secondary)
                            Text("收藏 \(s.albumFavorites)/\(s.albumFavoritesMax)").font(.caption).foregroundStyle(.secondary)
                        }
                        NavigationLink("账号管理") { AccountManageView() }
                        Button("退出登录", role: .destructive) {
                            ApiService.shared.logout()
                            Storage.shared.saveSession(nil)
                            session = nil
                            message = "已退出登录"
                        }
                    } else {
                        Button("登录 / 注册") { showLogin = true }
                            .buttonStyle(.borderedProminent)
                    }
                }

                Section("功能") {
                    NavigationLink("我的收藏与浏览历史") { LibraryView() }
                    NavigationLink("设置") { SettingsView() }
                    NavigationLink("关于") { AboutView() }
                }

                Section {
                    Text("JMComic iOS · 基于 GPL-3.0 开源项目移植")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("仅供 18 周岁以上学习交流使用，请遵守当地法律法规")
                        .font(.caption2).foregroundStyle(.secondary)
                }

                if let msg = message {
                    Section { Text(msg).font(.caption).foregroundStyle(.secondary) }
                }
            }
            .navigationTitle("我的")
            .sheet(isPresented: $showLogin) { LoginView { session = $0 } }
            .onAppear {
                session = ApiService.shared.session ?? Storage.shared.loadSession()
                if let s = session { ApiService.shared.restoreSession(s) }
            }
        }
    }
}
