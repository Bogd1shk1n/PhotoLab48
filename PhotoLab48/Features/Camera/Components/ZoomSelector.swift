import SwiftUI

struct ZoomSelector: View {
    let selection: LensOption
    let isLocked: Bool
    let lenses: [LensOption]
    let onSelect: (LensOption) -> Void
    let onToggleLock: () -> Void

    var body: some View {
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

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ZoomSelector(
            selection: .wide,
            isLocked: false,
            lenses: LensOption.allCases,
            onSelect: { _ in },
            onToggleLock: {}
        )
    }
}
