import SwiftUI

struct ZoomSelector: View {
    let selection: LensOption
    let isLocked: Bool
    let onSelect: (LensOption) -> Void
    let onToggleLock: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onToggleLock) {
                Image(systemName: isLocked ? "lock.fill" : "lock.open")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isLocked ? PLColor.onAccent : PLColor.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(isLocked ? PLColor.accent : Color.white.opacity(0.08)))
                    .overlay(Circle().stroke(PLColor.stroke, lineWidth: 0.8))
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel(isLocked ? "Разблокировать объектив" : "Зафиксировать объектив")

            HStack(spacing: 4) {
                ForEach(LensOption.allCases) { lens in
                    Button {
                        onSelect(lens)
                    } label: {
                        Text(lens.rawValue)
                            .font(PLFont.mono(13, weight: .semibold))
                            .foregroundStyle(lens == selection ? PLColor.onAccent : PLColor.textPrimary)
                            .frame(width: 46, height: 36)
                            .background {
                                if lens == selection {
                                    Capsule().fill(PLColor.accent)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PLPressButtonStyle())
                    .accessibilityLabel("Объектив \(lens.name), \(lens.rawValue)")
                }
            }
            .padding(4)
            .plGlass(cornerRadius: 22)
        }
    }
}

#Preview {
    ZStack {
        PLColor.background.ignoresSafeArea()
        ZoomSelector(selection: .wide, isLocked: false, onSelect: { _ in }, onToggleLock: {})
    }
    .preferredColorScheme(.dark)
}
