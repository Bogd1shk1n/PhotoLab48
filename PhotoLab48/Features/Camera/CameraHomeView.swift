import SwiftUI

struct CameraHomeView: View {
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
            ViewfinderPlaceholderView(
                showGrid: gridEnabled,
                showHistogram: isProMode && histogramEnabled,
                showLevel: levelEnabled
            )
            .ignoresSafeArea()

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
                    menuOptions: { widget in menuOptions(for: widget) },
                    onTap: handleWidgetTap,
                    onSelect: { widget, option in
                        selectMenuOption(option, for: widget)
                    }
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
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showWidgetTray) {
            WidgetTrayView(enabledWidgetIDs: $enabledWidgetIDs)
        }
        .sheet(item: $activeParameter) { parameter in
            ParameterSheetView(
                parameter: parameter,
                selection: Binding(
                    get: { proValues[parameter.rawValue] ?? parameter.defaultValue },
                    set: { proValues[parameter.rawValue] = $0 }
                )
            )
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
            GalleryPlaceholderView()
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
                    showToast("Переключение камеры — Этап 4")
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
                ProQuickBar(values: proValues, onTap: { parameter in
                    activeParameter = parameter
                })
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            }

            ZoomSelector(
                selection: selectedLens,
                isLocked: isLensLocked,
                onSelect: { lens in
                    withAnimation(.snappy(duration: 0.2)) {
                        selectedLens = lens
                    }
                },
                onToggleLock: {
                    withAnimation(.snappy(duration: 0.2)) {
                        isLensLocked.toggle()
                    }
                    showToast(isLensLocked ? "Объектив зафиксирован" : "Объектив разблокирован")
                }
            )

            ShutterBar(
                onGallery: { showGallery = true },
                onShutter: { showToast("Съёмка кадра — Этап 4") },
                onSwitch: { showToast("Переключение камеры — Этап 4") }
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

    private func selectMenuOption(_ option: String, for widget: CameraWidget) {
        switch widget.id {
        case "flash":
            flashMode = option
        case "timer":
            timerMode = option
        case "resolution":
            resolution = option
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

    private func handleWidgetTap(_ widget: CameraWidget) {
        switch widget.id {
        case "iso":
            activeParameter = .iso
        case "shutter":
            activeParameter = .shutter
        case "ev":
            activeParameter = .ev
        case "wb":
            activeParameter = .wb
        case "focus":
            activeParameter = .focus
        default:
            showWidgetTray = true
        }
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
