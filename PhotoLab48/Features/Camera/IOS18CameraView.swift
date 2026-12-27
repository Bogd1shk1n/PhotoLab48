import SwiftUI
import AVFoundation
import UIKit

/// Инструменты панели, раскрываемой шевроном (iOS 18).
private enum ToolKind: String, CaseIterable, Identifiable {
    case flash, live, timer, styles, aspect, format, resolution, manual, grid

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
        case .manual: return "Ручные"
        case .grid: return "Сетка"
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
        case .manual: return "slider.horizontal.3"
        case .grid: return "square.grid.3x3"
        }
    }
}

private struct ToolItem: Identifiable {
    let kind: ToolKind
    let active: Bool
    var id: String { kind.rawValue }
}

/// Реконструкция интерфейса камеры iOS 18 (iPhone 15 Pro Max).
struct IOS18CameraView: View {
    @StateObject private var camera = CameraController()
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
    @State private var showGallery = false
    @State private var manualValues: [String: String] = [:]
    @State private var noticeText: String?

    private let flashOptions = ["Авто", "Вкл", "Выкл"]
    private let timerOptions = ["Выкл", "3 с", "5 с", "10 с"]
    private let aspectOptions = ["4:3", "1:1", "16:9"]
    private let formatOptions = ["HEIC", "JPEG", "ProRAW", "RAW+HEIC"]
    private let resolutionOptions = ["12 Мп", "24 Мп", "48 Мп"]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreviewView(
                session: camera.session,
                currentZoom: camera.currentZoom,
                onTap: { point in camera.focus(at: point) },
                onPinch: { value in camera.setZoom(value) },
                onSwipeLeft: { shiftMode(by: 1) },
                onSwipeRight: { shiftMode(by: -1) }
            )
            .ignoresSafeArea()

            if gridOn {
                gridOverlay
            }

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                if showTray && activeTool == nil {
                    trayPanel
                }
                activeToolPanel
                zoomRow
                modeStrip
                shutterRow
            }

            if let value = camera.countdown {
                Text("\(value)")
                    .font(.system(size: 72, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(radius: 8)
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
        .background(Color.black)
        .preferredColorScheme(.dark)
        .onAppear {
            camera.start()
            camera.setResolution(resolution)
            manualValues = camera.latestManualValues()
        }
        .onDisappear { camera.pause() }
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
            HStack {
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
                            if mode.isVideoLike {
                                activeTool = nil
                            } else {
                                activeTool = (activeTool == .flash) ? nil : .flash
                            }
                        }
                    }
                )

                Spacer()

                Button(action: toggleLive) {
                    Image(systemName: livePhoto ? "livephoto" : "livephoto.slash")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(livePhoto ? Color.white : Color.white.opacity(0.55))
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.black.opacity(0.45)))
                }
                .buttonStyle(.plain)
                .disabled(mode.isVideoLike)
                .opacity(mode.isVideoLike ? 0.35 : 1)
            }

            if camera.isRecording {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 9, height: 9)
                    Text(recordingTime(camera.recordingSeconds))
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.red)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.6)))
            } else {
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
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
    }

    private var flashSymbol: String {
        if mode.isVideoLike {
            return camera.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill"
        }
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
        if mode.isVideoLike {
            return camera.isTorchOn ? PLStyle.cameraYellow : Color.white
        }
        return flashMode == "Вкл" ? PLStyle.cameraYellow : Color.white
    }

    private func flashTapped() {
        if mode.isVideoLike {
            camera.setTorch(!camera.isTorchOn)
            return
        }
        guard let index = flashOptions.firstIndex(of: flashMode) else { return }
        flashMode = flashOptions[(index + 1) % flashOptions.count]
    }

    private func toggleLive() {
        livePhoto.toggle()
        camera.setLivePhoto(livePhoto)
    }

    // MARK: Зум

    private var zoomRow: some View {
        let presets = camera.isFrontCamera ? ZoomPreset.frontPresets : ZoomPreset.backPresets
        return HStack(spacing: 6) {
            ForEach(presets) { preset in
                zoomButton(preset)
            }
        }
        .padding(.bottom, 10)
    }

    private func zoomButton(_ preset: ZoomPreset) -> some View {
        let selected = abs(camera.currentZoom - preset.value) < 0.08
        return Button {
            camera.setZoom(preset.value)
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
        Button(action: shutterTapped) {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 4)
                    .frame(width: 72, height: 72)
                if mode.isVideoLike {
                    if camera.isRecording {
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.red)
                            .frame(width: 28, height: 28)
                    } else {
                        Circle()
                            .fill(Color.red)
                            .frame(width: 56, height: 56)
                    }
                } else {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 58, height: 58)
                }
            }
        }
        .buttonStyle(PLShutterButtonStyle())
    }

    // MARK: Панель инструментов (шеврон)

    private var toolItems: [ToolItem] {
        [
            ToolItem(kind: .flash, active: flashMode != "Выкл"),
            ToolItem(kind: .live, active: livePhoto),
            ToolItem(kind: .timer, active: timerMode != "Выкл"),
            ToolItem(kind: .styles, active: photoStyle != .standard),
            ToolItem(kind: .aspect, active: aspect != "4:3"),
            ToolItem(kind: .format, active: format != "HEIC"),
            ToolItem(kind: .resolution, active: resolution != "24 Мп"),
            ToolItem(kind: .manual, active: camera.currentManualIsStored() || manualIsCustom),
            ToolItem(kind: .grid, active: gridOn)
        ]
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
            case .manual:
                manualPanel
            case .live, .grid:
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

    private func recordingTime(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        return String(format: "%02d:%02d", minutes, secs)
    }

    private func showNotice(_ text: String) {
        withAnimation(.easeInOut(duration: 0.2)) { noticeText = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if noticeText == text {
                withAnimation(.easeInOut(duration: 0.2)) { noticeText = nil }
            }
        }
    }

    private func shiftMode(by step: Int) {
        guard !camera.isRecording else { return }
        let all = CameraMode.allCases
        guard let index = all.firstIndex(of: mode) else { return }
        let next = index + step
        guard next >= 0 && next < all.count else { return }
        selectMode(all[next])
    }

    private func selectMode(_ newMode: CameraMode) {
        guard newMode != mode else { return }
        mode = newMode
        activeTool = nil
        showTray = false
        camera.setCameraMode(newMode)
    }

    private func shutterTapped() {
        switch mode {
        case .photo, .portrait:
            camera.capture(flash: flashMode, timer: timerMode, format: format, resolution: resolution)
        case .video, .cinematic, .sloMo:
            camera.toggleRecording()
        case .pano:
            showNotice("Режим «Панорама» в этой сборке не реализован")
        case .timeLapse:
            showNotice("Режим «Таймлапс» в этой сборке не реализован")
        }
    }
}

#Preview {
    IOS18CameraView()
}
