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
            PLColor.background.ignoresSafeArea()

            ViewfinderPlaceholderView(
                showGrid: gridEnabled,
                showHistogram: isProMode && histogramEnabled,
                showLevel: levelEnabled
            )
            .ignoresSafeArea()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.42),
                    Color.clear,
                    Color.black.opacity(0.62)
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
                    onTap: handleWidgetTap
                )
                .padding(.top, 10)

                Spacer(minLength: 0)

                bottomControls
            }
            .padding(.bottom, 6)

            if let toastMessage {
                Text(toastMessage)
                    .font(PLFont.caption(13))
                    .foregroundStyle(PLColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .plGlass(cornerRadius: 18)
                    .padding(.horizontal, 24)
                    .padding(.top, 128)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showWidgetTray) {
            WidgetTrayView(enabledWidgetIDs: $enabledWidgetIDs)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(PLColor.background)
        }
        .sheet(item: $activeParameter) { parameter in
            ParameterSheetView(
                parameter: parameter,
                selection: Binding(
                    get: { proValues[parameter.rawValue] ?? parameter.defaultValue },
                    set: { proValues[parameter.rawValue] = $0 }
                )
            )
            .presentationBackground(PLColor.background)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(
                gridEnabled: $gridEnabled,
                histogramEnabled: $histogramEnabled,
                levelEnabled: $levelEnabled,
                resolution: resolution,
                format: format
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationBackground(PLColor.background)
        }
        .sheet(isPresented: $showGallery) {
            GalleryPlaceholderView()
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .presentationBackground(PLColor.background)
        }
        .task(id: toastMessage) {
            guard toastMessage != nil else { return }
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) {
                toastMessage = nil
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("PHOTO LAB 48")
                    .font(PLFont.label(12))
                    .tracking(1.8)
                    .foregroundStyle(PLColor.textPrimary)

                Text("\(selectedMode.displayName) · \(selectedLens.rawValue) · \(resolution.uppercased())")
                    .font(PLFont.caption(10))
                    .foregroundStyle(PLColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isProMode.toggle()
                }
            } label: {
                Text(isProMode ? "PRO" : "SIMPLE")
                    .font(PLFont.label(10))
                    .tracking(1.1)
                    .foregroundStyle(isProMode ? PLColor.onAccent : PLColor.textPrimary)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 8)
                    .background {
                        Capsule()
                            .fill(isProMode ? PLColor.accent : Color.white.opacity(0.10))
                    }
                    .overlay {
                        Capsule()
                            .stroke(PLColor.stroke, lineWidth: 0.8)
                    }
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel(isProMode ? "Выключить Pro-режим" : "Включить Pro-режим")

            Button {
                showToast("Переключение камеры — Этап 4")
            } label: {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(PLColor.textPrimary)
                    .frame(width: 36, height: 36)
                    .plGlass(cornerRadius: 18)
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Переключить камеру")
        }
    }

    private var bottomControls: some View {
        VStack(spacing: 10) {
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
                    selectedLens = lens
                },
                onToggleLock: {
                    isLensLocked.toggle()
                    showToast(isLensLocked ? "Объектив зафиксирован" : "Объектив разблокирован")
                }
            )

            ShutterBar(
                onGallery: { showGallery = true },
                onShutter: { showToast("Съёмка кадра — Этап 4") },
                onControls: { showWidgetTray = true }
            )

            ModeStrip(selection: selectedMode, onSelect: { mode in
                selectedMode = mode
                if mode.keepsProControls {
                    isProMode = true
                }
            })
        }
        .padding(.top, 8)
        .padding(.bottom, 2)
        .background {
            LinearGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.36)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
        .animation(.easeInOut(duration: 0.22), value: isProMode)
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

    private func handleWidgetTap(_ widget: CameraWidget) {
        switch widget.id {
        case "flash":
            flashMode = nextValue(after: flashMode, in: flashModes)
        case "timer":
            timerMode = nextValue(after: timerMode, in: timerModes)
        case "resolution":
            resolution = nextValue(after: resolution, in: resolutions)
        case "format":
            format = nextValue(after: format, in: formats)
        case "grid":
            gridEnabled.toggle()
        case "histogram":
            histogramEnabled.toggle()
        case "level":
            levelEnabled.toggle()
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

    private func nextValue(after current: String, in values: [String]) -> String {
        guard let index = values.firstIndex(of: current) else {
            return values.first ?? current
        }
        return values[(index + 1) % values.count]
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
