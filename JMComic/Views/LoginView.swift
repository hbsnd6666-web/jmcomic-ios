import SwiftUI

// 对应 pages/LoginPage.ets

struct LoginView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var password = ""
    @State private var savePassword = true
    @State private var autoLogin = false
    @State private var isBusy = false
    @State private var errorMessage: String?
    @State private var accounts = Storage.shared.loadAccounts()
    var onSuccess: ((UserSession) -> Void)?

    var body: some View {
        NavigationStack {
            Form {
                Section("账号登录") {
                    TextField("用户名/邮箱", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("密码", text: $password)
                    Toggle("记住密码", isOn: $savePassword)
                    Toggle("自动登录", isOn: $autoLogin)
                }

                if !accounts.isEmpty {
                    Section("已保存账号") {
                        ForEach(accounts) { item in
                            Button {
                                username = item.username
                                password = item.password
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.nickname.isEmpty ? item.username : item.nickname)
                                        if item.level > 0 {
                                            Text("Lv.\(item.level) \(item.levelName)")
                                                .font(.caption2).foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if item.password.isEmpty {
                                        Text("未存密码").font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }

                if let err = errorMessage {
                    Section {
                        Text(err).font(.caption).foregroundStyle(.red)
                    }
                }

                Section {
                    Button(isBusy ? "登录中..." : "登 录") {
                        Task { await login() }
                    }
                    .disabled(isBusy || username.trimmingCharacters(in: .whitespaces).isEmpty || password.isEmpty)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("JMComic")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
            .onAppear {
                if let first = accounts.first {
                    username = first.username
                    password = first.password
                }
            }
        }
    }

    private func login() async {
        isBusy = true
        errorMessage = nil
        do {
            let session = try await ApiService.shared.login(
                username: username.trimmingCharacters(in: .whitespaces),
                password: password
            )
            Storage.shared.saveSession(session)
            Storage.shared.recordAccount(session, password: password, savePassword: savePassword)
            if autoLogin { ApiService.shared.restoreSession(session) }
            onSuccess?(session)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
        isBusy = false
    }
}
