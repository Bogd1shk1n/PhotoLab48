import SwiftUI

struct TopWidgetBar: View {
    let widgets: [CameraWidget]
    let value: (CameraWidget) -> String
    let onTap: (CameraWidget) -> Void
    let onLongPress: (CameraWidget) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(widgets) { widget in
                    controlLabel(for: widget)
                        .contentShape(Capsule())
                        .onTapGesture {
                            onTap(widget)
                        }
                        .onLongPressGesture(minimumDuration: 0.35) {
                            onLongPress(widget)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("\(widget.title): \(value(widget))")
                        .accessibilityHint("Краткое нажатие — изменить значение, долгое — открыть список")
                        .accessibilityAddTraits(.isButton)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
        }
    }

    private func controlLabel(for widget: CameraWidget) -> some View {
        HStack(spacing: 5) {
            Image(systemName: widget.icon)
                .font(.system(size: 13, weight: .semibold))

            Text(value(widget))
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 11)
        .frame(height: 34)
        .background(PLStyle.controlBackground, in: Capsule())
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        TopWidgetBar(
            widgets: Array(CameraWidget.all.prefix(4)),
            value: { _ in "Авто" },
            onTap: { _ in },
            onLongPress: { _ in }
        )
    }
}
