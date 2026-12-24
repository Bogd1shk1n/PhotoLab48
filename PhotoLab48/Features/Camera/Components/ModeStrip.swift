import SwiftUI

struct ModeStrip: View {
    let selection: ShootingMode
    let onSelect: (ShootingMode) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(ShootingMode.allCases) { mode in
                    Button {
                        onSelect(mode)
                    } label: {
                        Text(mode.displayName)
                            .font(PLFont.label(12))
                            .tracking(0.6)
                            .foregroundStyle(mode == selection ? PLColor.accent : Color.white.opacity(0.62))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background {
                                if mode == selection {
                                    Capsule()
                                        .fill(PLColor.accentSoft)
                                        .overlay {
                                            Capsule()
                                                .stroke(PLColor.accent.opacity(0.35), lineWidth: 0.7)
                                        }
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PLPressButtonStyle())
                    .accessibilityLabel(mode.displayName)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }
}

#Preview {
    ZStack {
        PLColor.background.ignoresSafeArea()
        ModeStrip(selection: .auto, onSelect: { _ in })
    }
    .preferredColorScheme(.dark)
}
