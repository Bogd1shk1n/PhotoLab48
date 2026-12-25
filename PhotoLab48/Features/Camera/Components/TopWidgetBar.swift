import SwiftUI

struct TopWidgetBar: View {
    let widgets: [CameraWidget]
    let value: (CameraWidget) -> String
    let menuOptions: (CameraWidget) -> [String]?
    let onTap: (CameraWidget) -> Void
    let onSelect: (CameraWidget, String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(widgets) { widget in
                    if let options = menuOptions(widget) {
                        Menu {
                            ForEach(options, id: \.self) { option in
                                Button {
                                    onSelect(widget, option)
                                } label: {
                                    if option == value(widget) {
                                        Label(option, systemImage: "checkmark")
                                    } else {
                                        Text(option)
                                    }
                                }
                            }
                        } label: {
                            controlLabel(for: widget)
                        }
                    } else {
                        Button {
                            onTap(widget)
                        } label: {
                            controlLabel(for: widget)
                        }
                        .buttonStyle(PLPressButtonStyle())
                    }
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
        .contentShape(Capsule())
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        TopWidgetBar(
            widgets: Array(CameraWidget.all.prefix(4)),
            value: { _ in "Авто" },
            menuOptions: { _ in ["Авто", "Вкл", "Выкл"] },
            onTap: { _ in },
            onSelect: { _, _ in }
        )
    }
}
