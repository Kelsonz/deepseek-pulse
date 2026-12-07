import AppKit

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L("跟随系统")
        case .light: return L("日间")
        case .dark: return L("夜间")
        }
    }

    var shortLabel: String {
        switch self {
        case .system: return L("系统")
        case .light: return L("日间")
        case .dark: return L("夜间")
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        }
    }

    var detail: String {
        switch self {
        case .system: return L("自动跟随 macOS 外观")
        case .light: return L("始终使用浅色面板")
        case .dark: return L("始终使用深色面板")
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}
