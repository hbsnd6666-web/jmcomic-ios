import SwiftUI
import UIKit

// 对应 pages/AboutPage.ets 与 common/UpdateManager.ets

struct AboutView: View {
    @State private var latestVersion = ""
    @State private var versionLoading = false
    @State private var versionError = false
    @State private var copied: String?

    private let currentVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1.1"
    private let releasesURL = "https://api.github.com/repos/YuanChu-Tec/JMComic-HarmonyOS/releases/latest"

    var body: some View {
        List {
            Section("版本") {
                HStack { Text("当前版本"); Spacer(); Text("JMComic \(currentVersion)").foregroundStyle(.secondary) }
                HStack {
                    Text("原项目最新鸿蒙版")
                    Spacer()
                    if versionLoading {
                        ProgressView()
                    } else if versionError {
                        Button("获取失败，点击重试") { Task { await checkVersion() } }
                            .font(.caption)
                    } else {
                        Text(latestVersion.isEmpty ? "未知" : latestVersion).foregroundStyle(.secondary)
                    }
                }
                if isNewer(latestVersion, currentVersion) {
                    Link("发现新版本，前往 GitHub Releases", destination: URL(string: "https://github.com/YuanChu-Tec/JMComic-HarmonyOS/releases/latest")!)
                        .font(.caption)
                }
            }

            Section("防失联 · 官方") {
                copyRow("官网", "18comic.vip")
                copyRow("备用", "18comic.org")
                copyRow("纸飞机", "https://t.me/JM_comic")
            }

            Section("我的 · 开源项目") {
                Link("GitHub 仓库", destination: URL(string: "https://github.com/YuanChu-Tec/JMComic-HarmonyOS")!)
                copyRow("企鹅群", "1075753335")
                copyRow("交流群", "https://t.me/HMTGchat")
            }

            Section("声明") {
                Text("本项目基于 GPL-3.0 开源代码移植，仅供 18 周岁以上学习交流，与 JM 官方无授权关系。请遵守当地法律法规与苹果内容规范，勿用于传播侵权内容。")
                    .font(.caption2).foregroundStyle(.secondary)
            }

            if let copied = copied {
                Section { Text("已复制：\(copied)").font(.caption2).foregroundStyle(.secondary) }
            }
        }
        .navigationTitle("关于")
        .task { await checkVersion() }
    }

    @ViewBuilder
    private func copyRow(_ label: String, _ value: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.subheadline)
            }
            Spacer()
            Button("复制") {
                UIPasteboard.general.string = value
                copied = value
            }
            .buttonStyle(.bordered)
        }
    }

    private func checkVersion() async {
        versionLoading = true
        versionError = false
        do {
            let text = try await HttpClient.shared.get(
                url: releasesURL,
                headers: ["Accept": "application/vnd.github+json"],
                retries: 0
            )
            if let data = text.data(using: .utf8),
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tag = (obj["tag_name"] as? String) ?? (obj["name"] as? String) {
                latestVersion = normalizeVersion(tag)
            }
            if latestVersion.isEmpty { versionError = true }
        } catch {
            versionError = true
        }
        versionLoading = false
    }

    private func normalizeVersion(_ raw: String) -> String {
        let pattern = #"\d+(?:\.\d+)+"#
        guard let range = raw.range(of: pattern, options: .regularExpression) else { return "" }
        return String(raw[range])
    }

    private func isNewer(_ latest: String, _ current: String) -> Bool {
        guard !latest.isEmpty, !current.isEmpty else { return false }
        let a = latest.split(separator: ".").map { Int($0) ?? 0 }
        let b = current.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(a.count, b.count) {
            let x = i < a.count ? a[i] : 0
            let y = i < b.count ? b[i] : 0
            if x != y { return x > y }
        }
        return false
    }
}
