import SwiftUI
import UIKit

struct CameraHomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @StateObject private var camera = CameraController()

    @State private var isProMode = false
    @State private var selectedMode: ShootingMode = .auto
    @State private var selectedLens: LensOption = .wide
    @State private var isLensLocked = false

    @State private var flashMode = "Авто"
    @State private var timerMode = "Выкл"
    @State private var resolution = "48 Мп"
    @State private var format = "HEIC"

    @State private var gridEnabled = true
    @State private var histogramEnabled = false
    @State private var levelEnabled = true

    @State private var enabledWidgetIDs: Set<String> = ["flash", "timer", "resolution", "format"]
    @State private var proValues: [String: String] = [:]
    @State private var activeParameter: ProParameter?
    @State private var activeMenuWidget: CameraWidget?

    @State private var showWidgetTray = false
    @State private var showSettings = false
    @State private var showGallery = false
    @State private var toastMessage: String?

    private let flashModes = ["Авто", "Вкл", "Выкл"]
    private let timerModes = ["Выкл", "3 с", "10 с"]
    private let resolutions = ["48 Мп", "24 Мп", "12 Мп", "Макс", "Авто"]
    private let formats = ["HEIC", "JPEG", "ProRAW", "RAW+HEIC"]

    var body: some View {
        ZStack(alignment: .top) {
            previewArea

            LinearGradient(
                colors: [
                    Color.black.opacity(0.44),
                    Color.clear,
                    Color.black.opacity(0.18)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                TopWidgetBar(
                    widgets: visibleWidgets,
                    value: valueForWidget,
                    onTap: handleWidgetTap,
                    onLongPress: handleWidgetLongPress
                )
                .padding(.top, 8)

                if isProMode && histogramEnabled {
                    HStack {
                        HistogramCard()
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }

                Spacer(minLength: 0)

                bottomControls
            }
            .padding(.bottom, 4)

            if let countdown = camera.countdown {
                Text("\(countdown)")
                    .font(.system(size: 96, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PLStyle.cameraYellow)
                    .shadow(color: .black.opacity(0.5), radius: 14, x: 0, y: 4)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
            }

            if camera.permissionDenied {
                permissionOverlay
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .zIndex(5)
            } else if camera.noCamera && !camera.isReady {
                statusCard(title: "Камера недоступна", message: "Не удалось найти камеру на этом устройстве.") {
                    EmptyView()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(5)
            }

            if let widget = activeMenuWidget, let options = menuOptions(for: widget) {
                ZStack(alignment: .top) {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture { dismissOverlays() }

                    TopOptionMenu(
                        title: widget.title,
                        options: options,
                        selection: valueForWidget(widget),
                        onSelect: { option in
                            selectMenuOption(option, for: widget)
                            dismissOverlays()
                        }
                    )
                    .padding(.top, 112)
                }
                .zIndex(10)
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }

            if let parameter = activeParameter {
                ZStack(alignment: .trailing) {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture { dismissOverlays() }

                    ProParameterPanel(
                        parameter: parameter,
                        selection: proValue(parameter),
                        onSelect: { option in
                            selectProOption(option, for: parameter)
                        },
                        onClose: { dismissOverlays() }
                    )
                    .padding(.trailing, 8)
                }
                .zIndex(11)
                .transition(.opacity.combined(with: .move(edge: .trailing)))
            }

            if let toastMessage {
                Text(toastMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.black.opacity(0.68), in: Capsule())
                    .padding(.horizontal, 24)
                    .padding(.top, 132)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                    .allowsHitTesting(false)
                    .zIndex(20)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showWidgetTray) {
            WidgetTrayView(enabledWidgetIDs: $enabledWidgetIDs)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(
                gridEnabled: $gridEnabled,
                histogramEnabled: $histogramEnabled,
                levelEnabled: $levelEnabled,
                resolution: resolution,
                format: format
            )
        }
        .sheet(isPresented: $showGallery) {
            GalleryView()
        }
        .onAppear {
            camera.start()
            camera.setResolution(resolution)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                camera.start()
            case .background:
                camera.pause()
            default:
                break
            }
        }
        .onChange(of: camera.notice) { _, message in
            guard let message = message else { return }
            showToast(message)
            camera.notice = nil
        }
        .onChange(of: camera.isFrontCamera) { _, _ in
            selectedLens = .wide
        }
        .task(id: toastMessage) {
            guard toastMessage != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                toastMessage = nil
            }
        }
    }

    @ViewBuilder
    private var previewArea: some View {
        if camera.isReady {
            CameraPreviewView(session: camera.session, onTap: { point in
                camera.focus(at: point)
            })
            .ignoresSafeArea()

            if gridEnabled {
                GridOverlay()
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            if levelEnabled {
                LevelIndicator()
                    .offset(y: -16)
                    .allowsHitTesting(false)
            }
        } else {
            ViewfinderPlaceholderView(
                showGrid: gridEnabled,
                showHistogram: isProMode && histogramEnabled,
                showLevel: levelEnabled
            )
            .ignoresSafeArea()
        }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    isProMode.toggle()
                }
            } label: {
                Text("PRO")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isProMode ? PLStyle.cameraYellow : Color.white)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Capsule().fill(PLStyle.controlBackground))
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel(isProMode ? "Выключить Pro-режим" : "Включить Pro-режим")

            Spacer(minLength: 8)

            Menu {
                Button {
                    showWidgetTray = true
                } label: {
                    Label("Элементы управления", systemImage: "slider.horizontal.3")
                }
                Button {
                    showSettings = true
                } label: {
                    Label("Настройки", systemImage: "gearshape")
                }
                Divider()
                Button {
                    camera.toggleCamera()
                } label: {
                    Label("Переключить камеру", systemImage: "arrow.triangle.2.circlepath.camera")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(PLStyle.controlBackground, in: Circle())
            }
            .accessibilityLabel("Ещё")
        }
    }

    private var bottomControls: some View {
        VStack(spacing: 12) {
            if isProMode {
                ProQuickBar(
                    values: proValues,
                    onTap: { parameter in
                        cyclePro(parameter)
                    },
                    onLongPress: { parameter in
                        presentParameter(parameter)
                    }
                )
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            ZoomSelector(
                selection: selectedLens,
                isLocked: isLensLocked,
                lenses: availableLenses,
                onSelect: { lens in
                    withAnimation(.snappy(duration: 0.2)) {
                        selectedLens = lens
                    }
                    camera.selectLens(lens)
                },
                onToggleLock: {
                    withAnimation(.snappy(duration: 0.2)) {
                        isLensLocked.toggle()
                    }
                    showToast(isLensLocked ? "Объектив зафиксирован" : "Объектив разблокирован")
                }
            )

            ShutterBar(
                thumbnail: camera.lastCapturedImage,
                onGallery: { showGallery = true },
                onShutter: {
                    capturePhoto()
                },
                onSwitch: {
                    camera.toggleCamera()
                }
            )

            ModeStrip(selection: selectedMode, onSelect: { mode in
                withAnimation(.snappy(duration: 0.25)) {
                    selectedMode = mode
                    if mode.keepsProControls {
                        isProMode = true
                    }
                }
            })
        }
        .padding(.top, 18)
        .padding(.bottom, 2)
        .background {
            LinearGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.44),
                    Color.black.opacity(0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
        .animation(.snappy(duration: 0.28), value: isProMode)
    }

    private var permissionOverlay: some View {
        statusCard(title: "Нет доступа к камере", message: "Разрешите Photo Lab 48 использовать камеру в Настройках.") {
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Text("Открыть Настройки")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .background(PLStyle.cameraYellow, in: Capsule())
            }
            .buttonStyle(PLPressButtonStyle())
        }
    }

    private func statusCard<Content: View>(
        title: String,
        message: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "camera.fill")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))

            Text(title)
                .font(.headline)
                .foregroundStyle(.white)

            Text(message)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)

            content()
        }
        .padding(22)
        .frame(maxWidth: 300)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        )
    }

    private var availableLenses: [LensOption] {
        camera.isFrontCamera ? [.wide] : LensOption.allCases
    }

    private var visibleWidgets: [CameraWidget] {
        CameraWidget.all.filter { widget in
            enabledWidgetIDs.contains(widget.id) && (isProMode || widget.category == .basic)
        }
    }

    private func valueForWidget(_ widget: CameraWidget) -> String {
        switch widget.id {
        case "flash":
            return flashMode
        case "timer":
            return timerMode
        case "resolution":
            return resolution
        case "format":
            return format
        case "iso":
            return proValue(.iso)
        case "shutter":
            return proValue(.shutter)
        case "ev":
            return proValue(.ev)
        case "wb":
            return proValue(.wb)
        case "focus":
            return proValue(.focus)
        case "grid":
            return gridEnabled ? "Вкл" : "Выкл"
        case "histogram":
            return histogramEnabled ? "Вкл" : "Выкл"
        case "level":
            return levelEnabled ? "Вкл" : "Выкл"
        case "lut":
            return "Выкл"
        case "tools":
            return "Настроить"
        default:
            return "—"
        }
    }

    private func proValue(_ parameter: ProParameter) -> String {
        proValues[parameter.rawValue] ?? parameter.defaultValue
    }

    private func menuOptions(for widget: CameraWidget) -> [String]? {
        switch widget.id {
        case "flash":
            return flashModes
        case "timer":
            return timerModes
        case "resolution":
            return resolutions
        case "format":
            return formats
        case "grid", "histogram", "level":
            return ["Выкл", "Вкл"]
        default:
            return nil
        }
    }

    private func parameter(for widget: CameraWidget) -> ProParameter? {
        switch widget.id {
        case "iso":
            return .iso
        case "shutter":
            return .shutter
        case "ev":
            return .ev
        case "wb":
            return .wb
        case "focus":
            return .focus
        default:
            return nil
        }
    }

    private func selectMenuOption(_ option: String, for widget: CameraWidget) {
        switch widget.id {
        case "flash":
            flashMode = option
        case "timer":
            timerMode = option
        case "resolution":
            resolution = option
            camera.setResolution(option)
        case "format":
            format = option
        case "grid":
            gridEnabled = (option == "Вкл")
        case "histogram":
            histogramEnabled = (option == "Вкл")
        case "level":
            levelEnabled = (option == "Вкл")
        default:
            break
        }
    }

    private func cycleMenuOption(for widget: CameraWidget) {
        guard let options = menuOptions(for: widget), !options.isEmpty else { return }
        let current = valueForWidget(widget)
        let index = options.firstIndex(of: current) ?? -1
        let next = options[(index + 1) % options.count]
        selectMenuOption(next, for: widget)
        haptic()
    }

    private func cyclePro(_ parameter: ProParameter) {
        let options = parameter.options
        guard !options.isEmpty else { return }
        let current = proValue(parameter)
        let index = options.firstIndex(of: current) ?? -1
        let next = options[(index + 1) % options.count]
        selectProOption(next, for: parameter)
    }

    private func selectProOption(_ option: String, for parameter: ProParameter) {
        let previous = proValue(parameter)
        proValues[parameter.rawValue] = option
        camera.apply(parameter: parameter, option: option)
        if previous != option {
            haptic()
        }
    }

    private func presentParameter(_ parameter: ProParameter) {
        withAnimation(.snappy(duration: 0.25)) {
            activeMenuWidget = nil
            activeParameter = parameter
        }
    }

    private func handleWidgetTap(_ widget: CameraWidget) {
        if let parameter = parameter(for: widget) {
            cyclePro(parameter)
            return
        }
        if let options = menuOptions(for: widget), !options.isEmpty {
            cycleMenuOption(for: widget)
            return
        }
        switch widget.id {
        case "lut":
            showToast("LUT пока недоступен")
        default:
            showWidgetTray = true
        }
    }

    private func handleWidgetLongPress(_ widget: CameraWidget) {
        if let parameter = parameter(for: widget) {
            presentParameter(parameter)
            return
        }
        if menuOptions(for: widget) != nil {
            withAnimation(.snappy(duration: 0.25)) {
                activeParameter = nil
                activeMenuWidget = widget
            }
            return
        }
        switch widget.id {
        case "lut":
            showToast("LUT пока недоступен")
        default:
            showWidgetTray = true
        }
    }

    private func dismissOverlays() {
        withAnimation(.easeOut(duration: 0.15)) {
            activeMenuWidget = nil
            activeParameter = nil
        }
    }

    private func capturePhoto() {
        guard camera.countdown == nil else { return }
        camera.capture(flash: flashMode, timer: timerMode, format: format, resolution: resolution)
    }

    private func haptic() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func showToast(_ message: String) {
        withAnimation(.easeOut(duration: 0.18)) {
            toastMessage = message
        }
    }
}

#Preview {
    CameraHomeView()
}
