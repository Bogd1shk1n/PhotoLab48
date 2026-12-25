import SwiftUI

struct ModeStrip: View {
    let selection: ShootingMode
    let onSelect: (ShootingMode) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 26) {
                    ForEach(ShootingMode.allCases) { mode in
                        Button {
                            onSelect(mode)
                        } label: {
                            Text(mode.displayName)
                                .font(.system(size: 13, weight: .semibold))
                                .tracking(0.3)
                                .foregroundStyle(mode == selection ? PLStyle.cameraYellow : Color.white.opacity(0.72))
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .id(mode.id)
                        .accessibilityLabel(mode.displayName)
                    }
                }
                .padding(.horizontal, 32)
            }
            .onAppear {
                proxy.scrollTo(selection.id, anchor: .center)
            }
            .onChange(of: selection) { _, newValue in
                withAnimation(.snappy(duration: 0.25)) {
                    proxy.scrollTo(newValue.id, anchor: .center)
                }
            }
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ModeStrip(selection: .auto, onSelect: { _ in })
    }
}
