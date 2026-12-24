import SwiftUI

struct TopWidgetBar: View {
    let widgets: [CameraWidget]
    let value: (CameraWidget) -> String
    let onTap: (CameraWidget) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(widgets) { widget in
                    Button {
                        onTap(widget)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: widget.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(PLColor.accent)
                                .frame(width: 16)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(widget.title.uppercased())
                                    .font(PLFont.label(8))
                                    .tracking(0.8)
                                    .foregroundStyle(PLColor.textSecondary)

                                Text(value(widget))
                                    .font(PLFont.mono(12, weight: .semibold))
                                    .foregroundStyle(PLColor.textPrimary)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .plGlass(cornerRadius: 17)
                    }
                    .buttonStyle(PLPressButtonStyle())
                    .accessibilityLabel("\(widget.title): \(value(widget))")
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
        TopWidgetBar(
            widgets: Array(CameraWidget.all.prefix(4)),
            value: { _ in "Авто" },
            onTap: { _ in }
        )
    }
    .preferredColorScheme(.dark)
}
