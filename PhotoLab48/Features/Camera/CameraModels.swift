import Foundation

enum LensOption: String, CaseIterable, Identifiable {
    case ultraWide = "0.5×"
    case wide = "1×"
    case telephoto = "5×"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .ultraWide:
            return "Сверхширокоугольная"
        case .wide:
            return "Основная"
        case .telephoto:
            return "Телефото"
        }
    }

    var maxResolution: String {
        switch self {
        case .ultraWide:
            return "12 Мп"
        case .wide:
            return "48 Мп"
        case .telephoto:
            return "12 Мп"
        }
    }

    var cameraZoom: Double {
        switch self {
        case .ultraWide:
            return 0.5
        case .wide:
            return 1.0
        case .telephoto:
            return 5.0
        }
    }
}

enum ShootingMode: String, CaseIterable, Identifiable {
    case auto = "АВТО"
    case manual = "РУЧНОЙ"
    case portrait = "ПОРТРЕТ"
    case macro = "МАКРО"
    case night = "НОЧЬ"
    case longExposure = "ДЛИННАЯ"
    case bracketing = "БРЕКЕТ"
    case hdr = "HDR"
    case burst = "СЕРИЯ"
    case timer = "ТАЙМЕР"

    var id: String { rawValue }

    var displayName: String { rawValue }

    var keepsProControls: Bool {
        self == .manual || self == .night || self == .longExposure
    }

    var isSequenceMode: Bool {
        self == .bracketing || self == .hdr || self == .burst
    }
}

enum ProParameter: String, CaseIterable, Identifiable {
    case iso = "ISO"
    case shutter = "Выдержка"
    case ev = "EV"
    case wb = "ББ"
    case focus = "Фокус"

    var id: String { rawValue }

    var title: String { rawValue }

    var shortTitle: String {
        switch self {
        case .iso:
            return "ISO"
        case .shutter:
            return "ВЫД."
        case .ev:
            return "EV"
        case .wb:
            return "ББ"
        case .focus:
            return "ФОКУС"
        }
    }

    var defaultValue: String {
        switch self {
        case .iso:
            return "Auto"
        case .shutter:
            return "Auto"
        case .ev:
            return "0.0"
        case .wb:
            return "Auto"
        case .focus:
            return "AF"
        }
    }

    var options: [String] {
        switch self {
        case .iso:
            return ["Auto", "50", "64", "80", "100", "125", "160", "200", "400", "800", "1600", "3200", "6400", "12800"]
        case .shutter:
            return ["Auto", "30″", "15″", "8″", "4″", "2″", "1″", "1/2", "1/4", "1/8", "1/15", "1/30", "1/60", "1/125", "1/250", "1/500", "1/1000", "1/2000", "1/4000", "1/8000"]
        case .ev:
            return ["-3.0", "-2.0", "-1.0", "-0.7", "-0.3", "0.0", "+0.3", "+0.7", "+1.0", "+2.0", "+3.0"]
        case .wb:
            return ["Auto", "3200K", "4500K", "5600K", "6500K", "Custom"]
        case .focus:
            return ["AF", "MF", "Macro"]
        }
    }
}

enum WidgetCategory: String, CaseIterable, Identifiable {
    case basic = "Basic"
    case manual = "Manual"
    case settings = "Settings"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .basic:
            return "Основные"
        case .manual:
            return "Ручные"
        case .settings:
            return "Настройки"
        }
    }
}

struct CameraWidget: Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String
    let category: WidgetCategory

    static let all: [CameraWidget] = [
        CameraWidget(id: "flash", title: "Вспышка", icon: "bolt.fill", category: .basic),
        CameraWidget(id: "timer", title: "Таймер", icon: "timer", category: .basic),
        CameraWidget(id: "resolution", title: "Разрешение", icon: "square.stack.3d.up", category: .basic),
        CameraWidget(id: "format", title: "Формат", icon: "photo", category: .basic),
        CameraWidget(id: "iso", title: "ISO", icon: "camera.aperture", category: .manual),
        CameraWidget(id: "shutter", title: "Выдержка", icon: "timer", category: .manual),
        CameraWidget(id: "ev", title: "EV", icon: "sun.max", category: .manual),
        CameraWidget(id: "wb", title: "ББ", icon: "thermometer", category: .manual),
        CameraWidget(id: "focus", title: "Фокус", icon: "viewfinder", category: .manual),
        CameraWidget(id: "grid", title: "Сетка", icon: "square.grid.3x3", category: .settings),
        CameraWidget(id: "histogram", title: "Гистограмма", icon: "chart.bar.fill", category: .settings),
        CameraWidget(id: "level", title: "Уровень", icon: "line.3.horizontal", category: .settings),
        CameraWidget(id: "lut", title: "LUT", icon: "camera.filters", category: .settings),
        CameraWidget(id: "tools", title: "Инструменты", icon: "slider.horizontal.3", category: .settings)
    ]

    static func widget(withID id: String) -> CameraWidget? {
        all.first { $0.id == id }
    }
}

enum PhotoStyle: String, CaseIterable, Identifiable {
    case standard = "Стандартный"
    case vivid = "Яркий"
    case warm = "Тёплый"
    case cool = "Холодный"
    case dramatic = "Драматичный"
    case mono = "Ч/Б"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .standard:
            return "circle"
        case .vivid:
            return "sun.max.fill"
        case .warm:
            return "thermometer.sun.fill"
        case .cool:
            return "snowflake"
        case .dramatic:
            return "camera.filters"
        case .mono:
            return "circle.lefthalf.filled"
        }
    }
}

/// Режимы съёмки камеры iOS 18 (порядок как в ленте режимов: слева направо).
enum CameraMode: String, CaseIterable, Identifiable {
    case timeLapse = "ТАЙМЛАПС"
    case sloMo = "ЗАМЕДЛЕННАЯ"
    case cinematic = "КИНО"
    case video = "ВИДЕО"
    case photo = "ФОТО"
    case portrait = "ПОРТРЕТ"
    case pano = "ПАНОРАМА"

    var id: String { rawValue }
    var title: String { rawValue }

    /// Режимы, в которых интерфейс ведёт себя как в видео (фонарик, запись, таймер записи).
    var isVideoLike: Bool {
        switch self {
        case .timeLapse, .sloMo, .cinematic, .video:
            return true
        case .photo, .portrait, .pano:
            return false
        }
    }

    /// Режимы, в которых кнопка спуска запускает видеозапись.
    var recordsVideo: Bool {
        self == .video || self == .cinematic || self == .sloMo
    }
}

/// Пресеты зума iPhone 15 Pro Max: .5, 1×, 2 (кроп основной), 5 (телефото).
struct ZoomPreset: Identifiable, Hashable {
    let value: Double
    let label: String

    var id: Double { value }

    static let backPresets: [ZoomPreset] = [
        ZoomPreset(value: 0.5, label: ".5"),
        ZoomPreset(value: 1.0, label: "1×"),
        ZoomPreset(value: 2.0, label: "2"),
        ZoomPreset(value: 5.0, label: "5")
    ]

    static let frontPresets: [ZoomPreset] = [
        ZoomPreset(value: 1.0, label: "1×")
    ]
}
