import SwiftUI

struct ProfileView: View {
    @State private var username = ""
    @State private var password = ""
    @State private var session: UserSession?
    @State private var message: String?
    @State private var isBusy = false
    @State private var settings = Storage.shared.loadSettings()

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
                        Button("退出登录", role: .destructive) {
                            ApiService.shared.logout()
                            Storage.shared.saveSession(nil)
                            session = nil
                        }
                    } else {
                        TextField("用户名", text: $username)
                            .textInputAutocapitalization(.never)
                        SecureField("密码", text: $password)
                        Button(isBusy ? "登录中..." : "登录") {
                            Task { await login() }
                        }
                        .disabled(isBusy)
                    }
                    if let msg = message {
                        Text(msg).font(.caption).foregroundStyle(.red)
                    }
                }

                Section("阅读与下载") {
                    Picker("阅读模式", selection: $settings.readerMode) {
                        Text("纵向滚动").tag("vertical")
                        Text("横向翻页").tag("horizontal")
                    }
                    Toggle("显示缩略图", isOn: $settings.showThumbnails)
                }

                Section("关于") {
                    Text("JMComic iOS · 基于 GPL-3.0 开源项目移植")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("仅供 18 周岁以上学习交流使用，请遵守当地法律法规")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("我的")
            .onAppear {
                session = ApiService.shared.session ?? Storage.shared.loadSession()
                if let s = session { ApiService.shared.restoreSession(s) }
            }
            .onChange(of: settings.readerMode) { _ in Storage.shared.saveSettings(settings) }
            .onChange(of: settings.showThumbnails) { _ in Storage.shared.saveSettings(settings) }
        }
    }

    private func login() async {
        isBusy = true
        message = nil
        do {
            let s = try await ApiService.shared.login(username: username, password: password)
            session = s
            Storage.shared.saveSession(s)
        } catch {
            message = error.localizedDescription
        }
        isBusy = false
    }
}
