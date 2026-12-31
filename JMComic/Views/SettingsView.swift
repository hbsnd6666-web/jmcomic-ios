import SwiftUI

// 对应 pages/SettingsPage.ets

struct SettingsView: View {
    @ObservedObject private var theme = ThemeManager.shared
    @State private var settings = Storage.shared.loadSettings()
    @State private var cacheSize: Int64 = 0
    @State private var librarySize: Int64 = 0
    @State private var alert: AlertItem?

    struct AlertItem: Identifiable {
        let id = UUID()
        let title: String
        let message: String
        let action: () -> Void
    }

    var body: some View {
        Form {
            Section("外观") {
                Picker("外观模式", selection: $theme.appearance) {
                    ForEach(AppearanceMode.allCases) { Text($0.label).tag($0) }
                }
                Picker("主题色", selection: $theme.accent) {
                    ForEach(AccentTheme.allCases) { Text($0.label).tag($0) }
                }
            }

            Section("收藏与下载") {
                Picker("收藏方式", selection: $settings.favoriteSelectFolder) {
                    Text("默认文件夹").tag(false)
                    Text("弹窗选择夹").tag(true)
                }
                Toggle("下载时自动收藏", isOn: $settings.downloadAutoFavorite)
                Picker("搜索每页作品数", selection: $settings.searchPageSize) {
                    Text("20 部").tag(20)
                    Text("40 部").tag(40)
                    Text("60 部").tag(60)
                    Text("80 部").tag(80)
                }
            }

            Section("阅读") {
                Picker("阅读模式", selection: $settings.readerMode) {
                    Text("纵向滚动").tag("vertical")
                    Text("横向翻页").tag("horizontal")
                }
                Toggle("显示缩略图", isOn: $settings.showThumbnails)
                Stepper("下载并发数 \(settings.downloadConcurrent)", value: $settings.downloadConcurrent, in: 1...3)
            }

            Section("存储与缓存") {
                HStack {
                    Text("临时缓存")
                    Spacer()
                    Text(formatBytes(cacheSize)).font(.caption).foregroundStyle(.secondary)
                    Button("清理") {
                        alert = AlertItem(title: "清理临时缓存", message: "仅清理图片临时缓存与导出临时包，不影响已下载章节。", action: clearTemp)
                    }
                }
                HStack {
                    Text("图片仓库")
                    Spacer()
                    Text(formatBytes(librarySize)).font(.caption).foregroundStyle(.secondary)
                    Button("清空") {
                        alert = AlertItem(title: "清空图片仓库", message: "将删除所有已下载章节图片，此操作不可恢复。", action: clearLibrary)
                    }
                    .foregroundStyle(.red)
                }
                Button("清除阅读位置", role: .destructive) {
                    alert = AlertItem(title: "清除阅读位置", message: "清除所有漫画的上次阅读页码，收藏与已下载内容保留。", action: Storage.shared.clearReadPositions)
                }
                Button("清除已读记录", role: .destructive) {
                    alert = AlertItem(title: "清除已读记录", message: "清除所有阅读进度与本地列表缓存。", action: Storage.shared.clearReadHistory)
                }
            }

            Section("关于") {
                NavigationLink("关于 JMComic") { AboutView() }
                NavigationLink("开源许可") { LicenseView() }
            }
        }
        .navigationTitle("设置")
        .onAppear(perform: refreshSizes)
        .onChange(of: settings) { _ in Storage.shared.saveSettings(settings) }
        .onChange(of: theme.accent) { _ in theme.save() }
        .onChange(of: theme.appearance) { _ in theme.save() }
        .alert(item: $alert) { item in
            Alert(title: Text(item.title), message: Text(item.message),
                  primaryButton: .destructive(Text("确认")) { item.action(); refreshSizes() },
                  secondaryButton: .cancel(Text("取消")))
        }
    }

    private func refreshSizes() {
        cacheSize = Storage.shared.directorySize(Storage.shared.imageCacheDirectory())
            + Storage.shared.directorySize(Storage.shared.zipExportDirectory())
        librarySize = Storage.shared.directorySize(Storage.shared.downloadDirectory())
    }

    private func clearTemp() { Storage.shared.clearTempCache() }
    private func clearLibrary() { Storage.shared.clearImageCache() }

    private func formatBytes(_ bytes: Int64) -> String {
        if bytes < 1024 { return "\(bytes) B" }
        if bytes < 1024 * 1024 { return String(format: "%.1f KB", Double(bytes) / 1024) }
        return String(format: "%.1f MB", Double(bytes) / (1024 * 1024))
    }
}

struct LicenseView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("GNU GENERAL PUBLIC LICENSE v3.0").font(.headline)
                Text("本 iOS 移植版基于 YuanChu-Tec/JMComic-HarmonyOS（GPL-3.0）源码移植，衍生作品须继续以 GPL-3.0 开源并保留原作者版权声明。")
                    .font(.footnote)
                Text("本项目仅供 18 周岁以上学习交流使用，与 JM 官方无授权关系；请遵守所在地区法律法规与苹果 App Store 内容规范。")
                    .font(.footnote).foregroundStyle(.secondary)
                Link("查看原项目仓库", destination: URL(string: "https://github.com/YuanChu-Tec/JMComic-HarmonyOS")!)
            }
            .padding()
        }
        .navigationTitle("开源许可")
    }
}
