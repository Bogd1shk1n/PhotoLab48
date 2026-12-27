import SwiftUI
import UIKit

struct CameraHomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @StateObject private var camera = CameraController()

    @State private var selectedMode: ShootingMode = .auto
    @State private var isLensLocked = false

    @State private var flashMode = "Авто"
    @State private var timerMode = "Выкл"
    @State private var resolution = "48 Мп"
    @State private var format = "HEIC"
    @State private var livePhotoEnabled = false
    @State private var photoStyle: PhotoStyle = .standard
    @State private var showToolsPanel = false
    @State private var activeStyleMenu = false

    @State private var gridEnabled = true
    @State private var histogramEnabled = false
    @State private var levelEnabled = true

    @State private var enabledWidgetIDs: Set<String> = ["flash", "timer", "resolution", "format"]
    @State private var proValues: [String: String] = [:]
    @State private var activeParameter: ProParameter?
    @State private var activeMenuWidget: CameraWidget?

    @State private var bracketCount = 3
    @State private var bracketStep = "0.7"
    @State private var burstCount = 5

    @State private var showWidgetTray = false
    @State private var showSettings = false
    @State private var showGallery = false
    @State private var toastMessage: String?

    private let flashModes = ["Авто", "Вкл", "Выкл"]
    private let timerModes = ["Выкл", "3 с", "5 с", "10 с"]
    private let resolutions = ["48 Мп", "24 Мп", "12 Мп", "Макс", "Авто"]
    private let formats = ["HEIC", "JPEG", "ProRAW", "RAW+HEIC"]
    private let bracketCounts = [3, 5, 7]
    private let bracketSteps = ["0.3", "0.7", "1.0", "1.3"]
    private let burstCounts = [3, 5, 10, 20]

    private var isProMode: Bool { selectedMode.keepsProControls }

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

            if activeStyleMenu {
                ZStack(alignment: .top) {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture { dismissOverlays() }

                    TopOptionMenu(
                        title: "Стиль",
                        options: PhotoStyle.allCases.map { $0.rawValue },
                        selection: photoStyle.rawValue,
                        onSelect: { option in
                            if let style = PhotoStyle(rawValue: option) {
                                photoStyle = style
                                camera.setPhotoStyle(style)
                            }
                            dismissOverlays()
                        }
                    )
                    .padding(.top, 112)
                }
                .zIndex(10)
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }

            if showToolsPanel {
                ZStack(alignment: .bottom) {
                    Color.black.opacity(0.001)
                        .ignoresSafeArea()
                        .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { showToolsPanel = false } }

                    toolsPanel
                        .padding(.bottom, 128)
                }
                .zIndex(12)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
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
            refreshProValues()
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
        .onChange(of: camera.manualValuesVersion) { _, _ in
            refreshProValues()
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
            CameraPreviewView(
                session: camera.session,
                currentZoom: camera.currentZoom,
                onTap: { point in
                    camera.focus(at: point)
                },
                onPinch: handlePinch
            )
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
        HStack(spacing: 14) {
            Button {
                if let widget = CameraWidget.widget(withID: "flash") { cycleMenuOption(for: widget) }
            } label: {
                Image(systemName: flashMode == "Выкл" ? "bolt.slash.fill" : "bolt.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(flashMode == "Авто" ? PLStyle.cameraYellow : Color.white.opacity(0.9))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Вспышка: \(flashMode)")

            Button {
                livePhotoEnabled.toggle()
                camera.setLivePhoto(livePhotoEnabled)
                haptic()
            } label: {
                Image(systemName: "livephoto")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(livePhotoEnabled ? PLStyle.cameraYellow : Color.white.opacity(0.9))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Live Photo")

            Button {
                selectMode(selectedMode == .macro ? .auto : .macro)
            } label: {
                Image(systemName: "camera.macro")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(selectedMode == .macro ? PLStyle.cameraYellow : Color.white.opacity(0.9))
                    .frame(width: 36, height: 36)
            }
            .accessibilityLabel("Макро")

            Button {
                if let widget = CameraWidget.widget(withID: "format") { cycleMenuOption(for: widget) }
            } label: {
                Text(format == "HEIC" ? "HEIF" : format)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .accessibilityLabel("Формат: \(format)")

            Spacer(minLength: 8)

            Button {
                withAnimation(.snappy(duration: 0.25)) { showToolsPanel.toggle() }
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(PLStyle.controlBackground, in: Circle())
            }
            .accessibilityLabel("Инструменты")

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

    private var toolsPanel: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                toolTile("Вспышка", "bolt.fill") { openWidgetMenu("flash") }
                toolTile("Live Photo", "livephoto") {
                    livePhotoEnabled.toggle()
                    camera.setLivePhoto(livePhotoEnabled)
                    haptic()
                }
                toolTile("Формат", "photo") { openWidgetMenu("format") }
            }
            HStack(spacing: 8) {
                toolTile("Таймер", "timer") { openWidgetMenu("timer") }
                toolTile("Экспозиция", "plusminus") {
                    withAnimation(.snappy(duration: 0.2)) { showToolsPanel = false }
                    presentParameter(.ev)
                }
                toolTile("Стили", "camera.filters") {
                    withAnimation(.snappy(duration: 0.2)) { showToolsPanel = false }
                    activeStyleMenu = true
                }
            }
            HStack(spacing: 8) {
                toolTile("Фильтр", "camera.filters") {
                    withAnimation(.snappy(duration: 0.2)) { showToolsPanel = false }
                    activeStyleMenu = true
                }
                toolTile("Глубина", "circle.dotted") {
                    withAnimation(.snappy(duration: 0.2)) { showToolsPanel = false }
                    selectMode(.portrait)
                }
                toolTile("Ночной режим", "moon.stars.fill") {
                    withAnimation(.snappy(duration: 0.2)) { showToolsPanel = false }
                    selectMode(.night)
                }
            }
        }
        .padding(10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .padding(.horizontal, 16)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Инструменты камеры")
    }

    private func toolTile(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .regular))
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 72)
            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PLPressButtonStyle())
        .accessibilityLabel(title)
    }

    private func openWidgetMenu(_ id: String) {
        guard let widget = CameraWidget.widget(withID: id) else { return }
        withAnimation(.snappy(duration: 0.25)) {
            showToolsPanel = false
            activeParameter = nil
            activeMenuWidget = widget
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
            } else {
                modePanel
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            ZoomSelector(
                selection: camera.currentLens,
                isLocked: isLensLocked,
                lenses: availableLenses,
                currentZoom: camera.currentZoom,
                onSelect: { lens in
                    camera.selectLens(lens)
                },
                onZoom: { value in
                    camera.setZoom(value)
                },
                onToggleLock: toggleLensLock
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

            ModeStrip(selection: selectedMode, onSelect: selectMode)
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
        .animation(.snappy(duration: 0.28), value: selectedMode)
    }

    // MARK: Mode-specific panel

    @ViewBuilder
    private var modePanel: some View {
        switch selectedMode {
        case .bracketing:
            ModeChipsPanel(
                rows: [
                    .init(label: "Кадры", options: bracketCounts.map { "\($0)" }, selection: "\(bracketCount)"),
                    .init(label: "Шаг EV", options: bracketSteps, selection: bracketStep)
                ],
                onSelect: { index, option in
                    if index == 0 {
                        bracketCount = bracketCounts.first(where: { "\($0)" == option }) ?? 3
                    } else {
                        bracketStep = option
                    }
                    haptic()
                }
            )
        case .burst:
            ModeChipsPanel(
                rows: [
                    .init(label: "Кадры", options: burstCounts.map { "\($0)" }, selection: "\(burstCount)")
                ],
                onSelect: { _, option in
                    burstCount = burstCounts.first(where: { "\($0)" == option }) ?? 5
                    haptic()
                }
            )
        case .timer:
            ModeChipsPanel(
                rows: [
                    .init(label: "Задержка", options: timerModes, selection: timerMode)
                ],
                onSelect: { _, option in
                    timerMode = option
                    haptic()
                }
            )
        case .night:
            InfoPanel(icon: "moon.stars.fill", text: "ISO 100 · выдержка ~0.5с · авто стабилизация")
        case .longExposure:
            InfoPanel(icon: "timer", text: "Выдержка ≥ 0.5с · ISO 100")
        case .hdr:
            InfoPanel(icon: "photo.stack", text: "3 кадра · EV -1.0 / 0.0 / +1.0")
        case .portrait:
            InfoPanel(icon: "person.crop.square", text: "Портрет · фотография с глубиной резкости")
        case .macro:
            InfoPanel(icon: "magnifyingglass", text: "Ультраширокая 0.5× · макросъёмка")
        default:
            EmptyView()
        }
    }

    // MARK: Overlays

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
            activeStyleMenu = false
            showToolsPanel = false
        }
    }

    // MARK: Modes / capture

    private func selectMode(_ mode: ShootingMode) {
        if selectedMode == mode { return }
        withAnimation(.snappy(duration: 0.25)) {
            selectedMode = mode
        }
        camera.applyMode(mode)
        haptic()
    }

    private func handlePinch(_ desired: Double) {
        guard !isLensLocked else { return }
        camera.setZoom(desired)
    }

    private func toggleLensLock() {
        withAnimation(.snappy(duration: 0.2)) {
            isLensLocked.toggle()
        }
        showToast(isLensLocked ? "Объектив зафиксирован" : "Объектив разблокирован")
        haptic()
    }

    private func capturePhoto() {
        guard camera.countdown == nil else { return }
        switch selectedMode {
        case .bracketing:
            camera.captureSequence(makeBracketingShots())
        case .hdr:
            camera.captureSequence(makeHdrShots())
        case .burst:
            camera.captureSequence(makeBurstShots())
        default:
            camera.capture(flash: flashMode, timer: timerMode, format: format, resolution: resolution)
        }
    }

    private func makeBracketingShots() -> [SequenceShot] {
        let step = Double(bracketStep) ?? 0.7
        var shots: [SequenceShot] = []
        for i in 0..<bracketCount {
            let bias = step * (Double(i) - Double(bracketCount - 1) / 2.0)
            shots.append(SequenceShot(flash: flashMode, format: format, evBias: Float(bias)))
        }
        return shots
    }

    private func makeHdrShots() -> [SequenceShot] {
        [-1.0, 0.0, 1.0].map { value in
            SequenceShot(flash: flashMode, format: format, evBias: Float(value))
        }
    }

    private func makeBurstShots() -> [SequenceShot] {
        let bias = camera.currentExposureBias()
        return (0..<burstCount).map { _ in
            SequenceShot(flash: flashMode, format: format, evBias: bias)
        }
    }

    private func refreshProValues() {
        proValues = camera.latestManualValues()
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

private struct ModeChipsPanel: View {
    struct Row {
        let label: String
        let options: [String]
        let selection: String
    }

    let rows: [Row]
    let onSelect: (Int, String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                HStack(spacing: 10) {
                    Text(row.label)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 58, alignment: .leading)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(row.options, id: \.self) { option in
                                Button {
                                    onSelect(index, option)
                                } label: {
                                    Text(option)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(row.selection == option ? PLStyle.cameraYellow : Color.white.opacity(0.92))
                                        .padding(.horizontal, 12)
                                        .frame(height: 30)
                                        .background(
                                            Capsule().fill(row.selection == option ? Color.white.opacity(0.16) : Color.white.opacity(0.06))
                                        )
                                }
                                .buttonStyle(PLPressButtonStyle())
                            }
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(PLStyle.controlBackground)
        )
        .padding(.horizontal, 16)
    }
}

private struct InfoPanel: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, 16)
        .frame(height: 38)
        .frame(maxWidth: .infinity)
        .background(PLStyle.controlBackground, in: Capsule())
        .padding(.horizontal, 20)
    }
}

#Preview {
    CameraHomeView()
}
