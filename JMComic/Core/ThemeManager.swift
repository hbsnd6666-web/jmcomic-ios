import SwiftUI

// 对应 common/ThemeManager.ets 与 common/ThemeSetting.ets

enum AccentTheme: String, CaseIterable, Identifiable {
    case red, pink, blue, green, purple, orange

    var id: String { rawValue }

    var label: String {
        switch self {
        case .red: return "经典红"
        case .pink: return "樱花粉"
        case .blue: return "海空蓝"
        case .green: return "青草绿"
        case .purple: return "紫罗兰"
        case .orange: return "暖阳橙"
        }
    }

    var color: Color {
        switch self {
        case .red: return Color(red: 0.85, green: 0.18, blue: 0.24)
        case .pink: return Color(red: 0.93, green: 0.35, blue: 0.55)
        case .blue: return Color(red: 0.20, green: 0.52, blue: 0.90)
        case .green: return Color(red: 0.20, green: 0.68, blue: 0.45)
        case .purple: return Color(red: 0.58, green: 0.36, blue: 0.88)
        case .orange: return Color(red: 0.95, green: 0.55, blue: 0.18)
        }
    }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

final class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @Published var accent: AccentTheme
    @Published var appearance: AppearanceMode

    private init() {
        let s = Storage.shared.loadSettings()
        accent = AccentTheme(rawValue: s.accent) ?? .red
        appearance = AppearanceMode(rawValue: s.theme) ?? .system
    }

    func save() {
        var s = Storage.shared.loadSettings()
        s.accent = accent.rawValue
        s.theme = appearance.rawValue
        Storage.shared.saveSettings(s)
    }
}
