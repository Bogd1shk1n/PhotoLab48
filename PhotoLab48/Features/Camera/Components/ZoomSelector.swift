import SwiftUI

struct ZoomSelector: View {
    let selection: LensOption
    let isLocked: Bool
    let lenses: [LensOption]
    let currentZoom: Double
    let onSelect: (LensOption) -> Void
    let onZoom: (Double) -> Void
    let onToggleLock: () -> Void

    @State private var dragStartZoom: Double?

    private var isDragging: Bool { dragStartZoom != nil }

    private var zoomReadout: String {
        if abs(currentZoom - currentZoom.rounded()) < 0.05 {
            return "\(Int(currentZoom.rounded()))×"
        }
        return String(format: "%.1f×", currentZoom)
    }

    var body: some View {
        VStack(spacing: 4) {
            if isDragging {
                Text(zoomReadout)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(PLStyle.cameraYellow)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(PLStyle.controlBackground, in: Capsule())
            }

            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    ForEach(lenses) { lens in
                        Text(lens.rawValue)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(lens == selection ? PLStyle.cameraYellow : Color.white.opacity(0.92))
                            .frame(width: 40, height: 36)
                            .background(
                                Circle().fill(lens == selection ? Color.white.opacity(0.14) : Color.clear)
                            )
                            .contentShape(Circle())
                            .onTapGesture {
                                onSelect(lens)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Объектив \(lens.name), \(lens.rawValue)")
                            .accessibilityAddTraits(.isButton)
                    }
                }
                .padding(3)
                .background(PLStyle.controlBackground, in: Capsule())
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { value in
                            if dragStartZoom == nil {
                                dragStartZoom = currentZoom
                            }
                            guard let start = dragStartZoom else { return }
                            let delta = Double(value.translation.width) - Double(value.translation.height)
                            let factor = exp(delta / 180.0)
                            let target = min(max(start * factor, 0.5), 25.0)
                            onZoom(target)
                        }
                        .onEnded { _ in
                            dragStartZoom = nil
                        }
                )
                .accessibilityHint("Проведите по шкале, чтобы плавно изменить увеличение")

                Button(action: onToggleLock) {
                    Image(systemName: isLocked ? "lock.fill" : "lock.open")
                        .font(.system(size: 11, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(isLocked ? PLStyle.cameraYellow : Color.white.opacity(0.7))
                        .frame(width: 34, height: 34)
                        .background(PLStyle.controlBackground, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(PLPressButtonStyle())
                .accessibilityLabel(isLocked ? "Разблокировать объектив" : "Зафиксировать объектив")
            }
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ZoomSelector(
            selection: .wide,
            isLocked: false,
            lenses: LensOption.allCases,
            currentZoom: 1.0,
            onSelect: { _ in },
            onZoom: { _ in },
            onToggleLock: {}
        )
    }
}
