import SwiftUI

// 对应 pages/AccountManagePage.ets 与 common/AccountManager.ets

struct AccountManageView: View {
    @State private var accounts = Storage.shared.loadAccounts()
    @State private var activeUsername = ApiService.shared.session?.username ?? ""
    @State private var message: String?
    @State private var showLogin = false
    @State private var busyUsername: String?

    var body: some View {
        List {
            if accounts.isEmpty {
                Text("暂无已保存账号").foregroundStyle(.secondary)
            } else {
                ForEach(accounts) { item in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.nickname.isEmpty ? item.username : item.nickname)
                                .font(.subheadline.weight(.medium))
                            if item.level > 0 {
                                Text("Lv.\(item.level) \(item.levelName)")
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            if item.username == activeUsername {
                                Text("当前账号").font(.caption2).foregroundStyle(.red)
                            }
                        }
                        Spacer()
                        if item.username != activeUsername {
                            Button(busyUsername == item.username ? "切换中" : "切换") {
                                Task { await switchTo(item) }
                            }
                            .disabled(busyUsername != nil)
                            .buttonStyle(.bordered)
                        }
                        Button("删除", role: .destructive) {
                            accounts.removeAll { $0.username == item.username }
                            Storage.shared.saveAccounts(accounts)
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 4)
                }
            }

            Section {
                Button("添加账号") { showLogin = true }
            }

            if ApiService.shared.session != nil {
                Section {
                    Button("退出登录", role: .destructive) {
                        ApiService.shared.logout()
                        Storage.shared.saveSession(nil)
                        activeUsername = ""
                        message = "已退出登录"
                    }
                }
            }

            if let msg = message {
                Section { Text(msg).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("账号管理")
        .sheet(isPresented: $showLogin) {
            LoginView { session in
                accounts = Storage.shared.loadAccounts()
                activeUsername = session.username
                message = "已登录 \(session.username)"
            }
        }
    }

    private func switchTo(_ item: SavedAccount) async {
        busyUsername = item.username
        message = nil
        do {
            let session: UserSession
            if let saved = item.session {
                session = saved
            } else if !item.password.isEmpty {
                session = try await ApiService.shared.login(username: item.username, password: item.password)
            } else {
                throw NSError(domain: "Account", code: -1, userInfo: [NSLocalizedDescriptionKey: "未保存密码，无法快速切换"])
            }
            ApiService.shared.restoreSession(session)
            Storage.shared.saveSession(session)
            activeUsername = session.username
            message = "已切换到 \(session.username)"
        } catch {
            message = error.localizedDescription
        }
        busyUsername = nil
    }
}
