import SwiftUI
import AVFoundation
import UIKit
import Combine
import CoreMotion

/// Инструменты панели, раскрываемой шевроном (фотографическая часть iOS 18 + ручные возможности Photo Lab 48).
private enum ToolKind: String, CaseIterable, Identifiable {
    case flash, live, timer, styles, aspect, format, resolution, aperture, manual, grid, level

    var id: String { rawValue }

    var title: String {
        switch self {
        case .flash: return "Вспышка"
        case .live: return "Live Photo"
        case .timer: return "Таймер"
        case .styles: return "Стили"
        case .aspect: return "Соотнош."
        case .format: return "Формат"
        case .resolution: return "Разрешение"
        case .aperture: return "Диафрагма"
        case .manual: return "Ручные"
        case .grid: return "Сетка"
        case .level: return "Уровень"
        }
    }

    var icon: String {
        switch self {
        case .flash: return "bolt.fill"
        case .live: return "livephoto"
        case .timer: return "timer"
        case .styles: return "camera.filters"
        case .aspect: return "aspectratio"
        case .format: return "photo"
        case .resolution: return "square.stack.3d.up"
        case .aperture: return "camera.aperture"
        case .manual: return "slider.horizontal.3"
        case .grid: return "square.grid.3x3"
        case .level: return "gyroscope"
        }
    }
}

private struct ToolItem: Identifiable {
    let kind: ToolKind
    let active: Bool
    var id: String { kind.rawValue }
}

/// Уровень горизонта (CoreMotion).
final class LevelMonitor: ObservableObject {
    @Published var roll: Double = 0
    private let manager = CMMotionManager()

    func start() {
        guard manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
            guard let data = data else { return }
            self?.roll = data.attitude.roll * 180.0 / .pi
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }
}

/// Вертикальная шкала экспозиции, появляющаяся после тапа по кадру (как в iOS 18).
private struct ExposureSlider: View {
    @Binding var value: Double
    var onChange: (Double) -> Void
    @State private var startValue: Double? = nil

    var body: some View {
        ZStack {
            Capsule()
                .fill(Color.black.opacity(0.5))
                .frame(width: 30, height: 130)
            Image(systemName: "sun.max.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(PLStyle.cameraYellow)
                .offset(y: CGFloat(-value / 2.0 * 50.0))
        }
        .frame(width: 44, height: 130)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { gesture in
                    if startValue == nil { startValue = value }
                    let delta = -Double(gesture.translation.height) / 50.0 * 2.0
                    let newValue = min(max((startValue ?? 0) + delta, -2.0), 2.0)
                    value = newValue
                    onChange(newValue)
                }
                .onEnded { _ in startValue = nil }
        )
    }
}

/// Линия уровня горизонта.
private struct LevelLine: View {
    let roll: Double

    var body: some View {
        let leveled = abs(roll) < 1.5
        return Capsule()
            .fill(leveled ? PLStyle.cameraYellow : Color.white.opacity(0.75))
            .frame(width: 120, height: 2)
            .rotationEffect(.degrees(roll))
            .animation(.easeOut(duration: 0.1), value: leveled)
            .allowsHitTesting(false)
    }
}

/// Реконструкция фотографической части камеры iOS 18 (iPhone 15 Pro Max). Видеофункции исключены.
struct IOS18CameraView: View {
    @StateObject private var camera = CameraController()
    @StateObject private var level = LevelMonitor()
    @Environment(\.scenePhase) private var scenePhase

    @State private var mode: CameraMode = .photo
    @State private var flashMode = "Авто"
    @State private var timerMode = "Выкл"
    @State private var resolution = "24 Мп"
    @State private var format = "HEIC"
    @State private var aspect = "4:3"
    @State private var livePhoto = false
    @State private var photoStyle: PhotoStyle = .standard
    @State private var showTray = false
    @State private var activeTool: ToolKind?
    @State private var gridOn = false
    @State private var levelOn = false
    @State private var nightEnabled = true
    @State private var aperture: Double = 2.8
    @State private var showGallery = false
    @State private var manualValues: [String: String] = [:]
    @State private var noticeText: String?
    @State private var exposureAnchor: CGPoint?
    @State private var exposureValue: Double = 0

    private let flashOptions = ["Авто", "Вкл", "Выкл"]
    private let timerOptions = ["Выкл", "3 с", "5 с", "10 с"]
    private let aspectOptions = ["4:3", "1:1", "16:9"]
    private let formatOptions = ["HEIC", "JPEG", "ProRAW", "RAW+HEIC"]
    private let resolutionOptions = ["12 Мп", "24 Мп", "48 Мп"]
    private let apertureOptions = ["1.4", "2.0", "2.8", "4.0", "5.6", "8.0", "11.0", "16.0"]

    private let environmentTimer = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()

                CameraPreviewView(
                    session: camera.session,
                    currentZoom: camera.currentZoom,
                    onTap: { point in camera.focus(at: point) },
                    onPinch: { value in userZoom(value) },
                    onSwipeLeft: { shiftMode(by: 1) },
                    onSwipeRight: { shiftMode(by: -1) },
                    onTapAt: { viewPoint, _ in showExposureSlider(at: viewPoint) },
                    onLongPress: { point in longPressed(at: point) }
                )
                .ignoresSafeArea()

                if gridOn {
                    gridOverlay
                }

                if levelOn {
                    LevelLine(roll: level.roll)
                }

                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 0)
                    if showTray && activeTool == nil {
                        trayPanel
                    }
                    activeToolPanel
                    if mode == .pano {
                        panoGuide
                    } else {
                        zoomRow
                    }
                    modeStrip
                    shutterRow
                }

                if let value = camera.countdown {
                    Text("\(value)")
                        .font(.system(size: 72, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(radius: 8)
                }

                if camera.isAELocked {
                    VStack {
                        Text("AE/AF Lock")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(PLStyle.cameraYellow)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.5)))
                        Spacer()
                    }
                    .padding(.top, 108)
                    .allowsHitTesting(false)
                }

                if let anchor = exposureAnchor {
                    ExposureSlider(value: $exposureValue) { newValue in
                        camera.setExposureBias(Float(newValue))
                    }
                    .position(
                        x: min(max(anchor.x + 54, 34), geo.size.width - 34),
                        y: min(max(anchor.y, 150), geo.size.height - 300)
                    )
                    .transition(.opacity)
                }

                if camera.isProcessing {
                    VStack(spacing: 8) {
                        ProgressView()
                            .tint(.white)
                        Text("Обработка…")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.black.opacity(0.6)))
                }

                if let message = noticeText {
                    VStack {
                        Spacer()
                        Text(message)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Color.black.opacity(0.7)))
                            .padding(.bottom, 240)
                    }
                    .transition(.opacity)
                    .allowsHitTesting(false)
                }

                if camera.permissionDenied {
                    blockingView(title: "Нет доступа к камере", message: "Разрешите доступ в Настройках → Photo Lab 48 → Камера.")
                }
                if camera.noCamera {
                    blockingView(title: "Камера недоступна", message: "Не удалось найти ни один модуль камеры.")
                }
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear {
            camera.start()
            camera.setResolution(resolution)
            camera.setPortraitAperture(aperture)
            camera.setNightModeEnabled(nightEnabled)
            manualValues = camera.latestManualValues()
        }
        .onDisappear {
            camera.pause()
            level.stop()
        }
        .onReceive(environmentTimer) { _ in
            camera.updateNightDetection()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                camera.resume()
            } else if newPhase == .background {
                camera.pause()
            }
        }
        .onChange(of: camera.manualValuesVersion) { _, _ in
            manualValues = camera.latestManualValues()
        }
        .onChange(of: camera.notice) { _, newValue in
            guard let newValue = newValue, !newValue.hasPrefix("Снят:") else { return }
            showNotice(newValue)
        }
        .sheet(isPresented: $showGallery) {
            GalleryView()
        }
    }

    // MARK: Верхняя панель

    private var topBar: some View {
        ZStack {
            HStack(spacing: 10) {
                Button(action: flashTapped) {
                    Image(systemName: flashSymbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(flashTint)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .buttonStyle(.plain)
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.4).onEnded { _ in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showTray = false
                            activeTool = (activeTool == .flash) ? nil : .flash
                        }
                    }
                )

                if mode == .photo && camera.isNightMode {
                    Button {
                        nightEnabled.toggle()
                        camera.setNightModeEnabled(nightEnabled)
                    } label: {
                        Image(systemName: "moon.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(nightEnabled ? PLStyle.cameraYellow : Color.white.opacity(0.6))
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(Color.black.opacity(0.45)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Ночной режим")
                }

                if mode == .portrait {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            showTray = false
                            activeTool = (activeTool == .aperture) ? nil : .aperture
                        }
                    } label: {
                        Text("ƒ \(apertureString(aperture))")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(activeTool == .aperture ? Color.black : Color.white)
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .background(Capsule().fill(activeTool == .aperture ? PLStyle.cameraYellow : Color.black.opacity(0.45)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Диафрагма")
                }

                Spacer()

                Button(action: toggleLive) {
                    Image(systemName: livePhoto ? "livephoto" : "livephoto.slash")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(livePhoto ? Color.white : Color.white.opacity(0.55))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .buttonStyle(.plain)
                .disabled(mode != .photo)
                .opacity(mode == .photo ? 1 : 0.35)
            }

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    showTray.toggle()
                    if showTray {
                        activeTool = nil
                    }
                }
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.black.opacity(0.45)))
                    .rotationEffect(.degrees(showTray ? 180 : 0))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var flashSymbol: String {
        switch flashMode {
        case "Вкл":
            return "bolt.fill"
        case "Выкл":
            return "bolt.slash.fill"
        default:
            return "bolt.fill"
        }
    }

    private var flashTint: Color {
        flashMode == "Вкл" ? PLStyle.cameraYellow : Color.white
    }

    private func flashTapped() {
        guard let index = flashOptions.firstIndex(of: flashMode) else { return }
        flashMode = flashOptions[(index + 1) % flashOptions.count]
    }

    private func toggleLive() {
        guard mode == .photo else { return }
        livePhoto.toggle()
        camera.setLivePhoto(livePhoto)
    }

    // MARK: Зум и макро

    private var zoomRow: some View {
        let presets = camera.isFrontCamera ? ZoomPreset.frontPresets : ZoomPreset.backPresets
        return ZStack {
            HStack(spacing: 6) {
                ForEach(presets) { preset in
                    zoomButton(preset)
                }
            }
            HStack {
                if mode == .photo && !camera.isFrontCamera {
                    Button {
                        camera.setMacro(!camera.isMacroOn)
                    } label: {
                        Image(systemName: "camera.macro")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(camera.isMacroOn ? Color.black : Color.white)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(camera.isMacroOn ? PLStyle.cameraYellow : Color.black.opacity(0.45)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Макро")
                }
                Spacer()
            }
            .padding(.horizontal, 22)
        }
        .padding(.bottom, 10)
    }

    private func zoomButton(_ preset: ZoomPreset) -> some View {
        let selected = abs(camera.currentZoom - preset.value) < 0.08
        return Button {
            userZoom(preset.value)
        } label: {
            Text(preset.label)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(selected ? PLStyle.cameraYellow : Color.white)
                .frame(minWidth: 34, minHeight: 32)
                .padding(.horizontal, selected ? 4 : 0)
                .background(Capsule().fill(Color.black.opacity(0.45)))
        }
        .buttonStyle(.plain)
    }

    private func userZoom(_ value: Double) {
        if camera.isMacroOn && (value > 0.55 || abs(value - 0.5) > 0.05) {
            camera.setMacro(false)
        }
        camera.setZoom(value)
    }

    // MARK: Лента режимов

    private var modeStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 24) {
                    ForEach(CameraMode.allCases) { item in
                        Button {
                            selectMode(item)
                        } label: {
                            Text(item.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(item == mode ? PLStyle.cameraYellow : Color.white)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.plain)
                        .id(item.id)
                    }
                }
                .padding(.horizontal, 24)
            }
            .onChange(of: mode) { _, newMode in
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(newMode.id, anchor: .center)
                }
            }
        }
    }

    // MARK: Гида по панораме

    private var panoGuide: some View {
        VStack(spacing: 6) {
            Image(systemName: "arrow.right")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(.white)
            Text(camera.isPanoramaCapturing ? "Двигайте телефон вправо · кадров: \(camera.panoramaFrameCount)" : "Двигайте телефон вправо")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Capsule().fill(Color.black.opacity(0.55)))
        .padding(.bottom, 12)
    }

    // MARK: Нижний ряд (миниатюра, спуск, переключатель камер)

    private var shutterRow: some View {
        ZStack {
            HStack {
                Button {
                    showGallery = true
                } label: {
                    thumbnailView
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    camera.toggleCamera()
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 46, height: 46)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 26)

            shutterButton
        }
        .padding(.top, 12)
        .padding(.bottom, 18)
    }

    private var thumbnailView: some View {
        Group {
            if let image = camera.lastCapturedImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 46, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.85), lineWidth: 1.5)
                    )
            } else {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.white.opacity(0.15))
                    .frame(width: 46, height: 46)
                    .overlay(
                        Image(systemName: "photo")
                            .font(.system(size: 16))
                            .foregroundStyle(.white.opacity(0.6))
                    )
            }
        }
    }

    private var shutterButton: some View {
        ZStack {
            Circle()
                .stroke(Color.white, lineWidth: 4)
                .frame(width: 72, height: 72)
            if mode == .pano && camera.isPanoramaCapturing {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.white)
                    .frame(width: 26, height: 26)
            } else {
                Circle()
                    .fill(Color.white)
                    .frame(width: 58, height: 58)
            }
        }
        .frame(width: 84, height: 84)
        .contentShape(Circle())
        .onTapGesture { shutterTapped() }
        .onLongPressGesture(minimumDuration: 0.45, maximumDistance: 40, perform: { burstTapped() })
        .opacity(camera.isProcessing ? 0.5 : 1)
        .accessibilityLabel("Спуск")
    }

    // MARK: Панель инструментов (шеврон)

    private var toolItems: [ToolItem] {
        var items: [ToolItem] = []
        items.append(ToolItem(kind: .flash, active: flashMode != "Выкл"))
        items.append(ToolItem(kind: .live, active: livePhoto))
        items.append(ToolItem(kind: .timer, active: timerMode != "Выкл"))
        items.append(ToolItem(kind: .styles, active: photoStyle != .standard))
        items.append(ToolItem(kind: .aspect, active: aspect != "4:3"))
        items.append(ToolItem(kind: .format, active: format != "HEIC"))
        items.append(ToolItem(kind: .resolution, active: resolution != "24 Мп"))
        if mode == .portrait {
            items.append(ToolItem(kind: .aperture, active: aperture != 2.8))
        }
        items.append(ToolItem(kind: .manual, active: camera.currentManualIsStored() || manualIsCustom))
        items.append(ToolItem(kind: .grid, active: gridOn))
        items.append(ToolItem(kind: .level, active: levelOn))
        return items
    }

    private var manualIsCustom: Bool {
        for param in ProParameter.allCases {
            let value = manualValues[param.rawValue] ?? param.defaultValue
            if value != param.defaultValue {
                return true
            }
        }
        return false
    }

    private var trayPanel: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 14) {
            ForEach(toolItems) { item in
                toolButton(item)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 10)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.black.opacity(0.55)))
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
        .transition(.opacity.combined(with: .move(edge: .bottom)))
    }

    private func toolButton(_ item: ToolItem) -> some View {
        Button {
            toolTapped(item.kind)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: item.kind.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(item.active ? Color.black : Color.white)
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(item.active ? PLStyle.cameraYellow : Color.white.opacity(0.2)))
                Text(item.kind.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private func toolTapped(_ kind: ToolKind) {
        withAnimation(.easeInOut(duration: 0.18)) {
            switch kind {
            case .live:
                toggleLive()
            case .grid:
                gridOn.toggle()
            case .level:
                levelOn.toggle()
                if levelOn {
                    level.start()
                } else {
                    level.stop()
                }
            default:
                activeTool = (activeTool == kind) ? nil : kind
            }
        }
    }

    @ViewBuilder
    private var activeToolPanel: some View {
        if let tool = activeTool {
            switch tool {
            case .flash:
                chipsPanel(title: "Вспышка", options: flashOptions, selection: flashMode) { flashMode = $0 }
            case .timer:
                chipsPanel(title: "Таймер", options: timerOptions, selection: timerMode) { timerMode = $0 }
            case .styles:
                chipsPanel(
                    title: "Фотографические стили",
                    options: PhotoStyle.allCases.map { $0.rawValue },
                    selection: photoStyle.rawValue
                ) { value in
                    if let style = PhotoStyle(rawValue: value) {
                        photoStyle = style
                        camera.setPhotoStyle(style)
                    }
                }
            case .aspect:
                chipsPanel(title: "Соотношение сторон", options: aspectOptions, selection: aspect) { value in
                    aspect = value
                    camera.setAspectRatio(value)
                }
            case .format:
                chipsPanel(title: "Формат", options: formatOptions, selection: format) { format = $0 }
            case .resolution:
                chipsPanel(title: "Разрешение", options: resolutionOptions, selection: resolution) { value in
                    resolution = value
                    camera.setResolution(value)
                }
            case .aperture:
                chipsPanel(title: "Диафрагма", options: apertureOptions, selection: apertureString(aperture)) { value in
                    if let numeric = Double(value) {
                        aperture = numeric
                        camera.setPortraitAperture(numeric)
                    }
                }
            case .manual:
                manualPanel
            case .live, .grid, .level:
                EmptyView()
            }
        }
    }

    private func chipsPanel(title: String, options: [String], selection: String, onSelect: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.8))
                .padding(.leading, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(options, id: \.self) { option in
                        Button {
                            onSelect(option)
                        } label: {
                            Text(option)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(selection == option ? Color.black : Color.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(selection == option ? PLStyle.cameraYellow : Color.white.opacity(0.18)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.black.opacity(0.55)))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .transition(.opacity)
    }

    // MARK: Ручные настройки (Photo Lab 48)

    private var manualPanel: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Ручные настройки")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Button("Сбросить") {
                    resetManual()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(PLStyle.cameraYellow)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 4)

            ForEach(ProParameter.allCases) { param in
                manualRow(param)
            }
        }
        .padding(.bottom, 10)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.black.opacity(0.6)))
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .transition(.opacity)
    }

    private func manualRow(_ param: ProParameter) -> some View {
        HStack {
            Text(param.title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
            Spacer()
            Menu {
                ForEach(param.options, id: \.self) { option in
                    Button(option) {
                        camera.apply(parameter: param, option: option)
                        manualValues = camera.latestManualValues()
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(manualValues[param.rawValue] ?? param.defaultValue)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(PLStyle.cameraYellow)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.white.opacity(0.12)))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private func resetManual() {
        for param in ProParameter.allCases {
            camera.apply(parameter: param, option: param.defaultValue)
        }
        manualValues = camera.latestManualValues()
    }

    // MARK: Вспомогательное

    private var gridOverlay: some View {
        GeometryReader { geo in
            Path { path in
                for i in 1..<3 {
                    let x = geo.size.width * CGFloat(i) / 3
                    let y = geo.size.height * CGFloat(i) / 3
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geo.size.height))
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
            }
            .stroke(Color.white.opacity(0.3), lineWidth: 0.5)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func blockingView(title: String, message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "camera.fill")
                .font(.system(size: 34))
                .foregroundStyle(.white)
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.black.opacity(0.8)))
        .padding(30)
    }

    private func apertureString(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    private func showNotice(_ text: String) {
        withAnimation(.easeInOut(duration: 0.2)) { noticeText = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if noticeText == text {
                withAnimation(.easeInOut(duration: 0.2)) { noticeText = nil }
            }
        }
    }

    private func showExposureSlider(at point: CGPoint) {
        withAnimation(.easeInOut(duration: 0.15)) {
            exposureAnchor = point
        }
        let anchor = point
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
            if exposureAnchor == anchor {
                withAnimation(.easeInOut(duration: 0.2)) { exposureAnchor = nil }
            }
        }
    }

    private func longPressed(at point: CGPoint) {
        if camera.isAELocked {
            camera.unlockFocusAndExposure()
        } else {
            camera.lockFocusAndExposure(at: point)
        }
    }

    private func shiftMode(by step: Int) {
        guard !camera.isProcessing else { return }
        let all = CameraMode.allCases
        guard let index = all.firstIndex(of: mode) else { return }
        let next = index + step
        guard next >= 0 && next < all.count else { return }
        selectMode(all[next])
    }

    private func selectMode(_ newMode: CameraMode) {
        guard newMode != mode else { return }
        if camera.isPanoramaCapturing {
            camera.togglePanorama()
        }
        mode = newMode
        activeTool = nil
        showTray = false
        if newMode == .pano {
            if camera.isMacroOn {
                camera.setMacro(false)
            }
            camera.setZoom(1.0)
        }
        camera.setCameraMode(newMode)
    }

    private func shutterTapped() {
        guard !camera.isProcessing else { return }
        switch mode {
        case .photo, .portrait:
            camera.capture(flash: flashMode, timer: timerMode, format: format, resolution: resolution)
        case .pano:
            camera.togglePanorama()
        }
    }

    private func burstTapped() {
        guard !camera.isProcessing else { return }
        guard mode == .photo || mode == .portrait else { return }
        camera.startBurst(count: 10, flash: flashMode, format: format)
        showNotice("Серийная съёмка: 10 кадров")
    }
}

#Preview {
    IOS18CameraView()
}
