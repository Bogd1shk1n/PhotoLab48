import SwiftUI

struct WidgetTrayView: View {
    @Binding var enabledWidgetIDs: Set<String>
    @Environment(\.dismiss) private var dismiss
    @State private var category: WidgetCategory = .basic

    private var widgets: [CameraWidget] {
        CameraWidget.all.filter { $0.category == category }
    }

    var body: some View {
        ZStack {
            PLColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                PLSheetHeader("Виджеты", subtitle: "Настройте верхнюю панель камеры", onClose: { dismiss() })

                HStack(spacing: 6) {
                    ForEach(WidgetCategory.allCases) { item in
                        Button {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                category = item
                            }
                        } label: {
                            Text(item.title)
                                .font(PLFont.label(12))
                                .foregroundStyle(category == item ? PLColor.onAccent : PLColor.textSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(category == item ? PLColor.accent : Color.white.opacity(0.05))
                                }
                        }
                        .buttonStyle(PLPressButtonStyle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(widgets) { widget in
                            HStack(spacing: 12) {
                                Image(systemName: widget.icon)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(PLColor.accent)
                                    .frame(width: 36, height: 36)
                                    .background {
                                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                                            .fill(PLColor.surfaceRaised)
                                    }

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(widget.title)
                                        .font(PLFont.body(15))
                                        .foregroundStyle(PLColor.textPrimary)

                                    Text(widget.category.title)
                                        .font(PLFont.caption(11))
                                        .foregroundStyle(PLColor.textTertiary)
                                }

                                Spacer(minLength: 8)

                                Toggle("", isOn: binding(for: widget))
                                    .labelsHidden()
                                    .tint(PLColor.accent)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .plGlass(cornerRadius: 18, tint: PLColor.surface.opacity(0.6))
                        }

                        Text("Виджеты отображаются в верхней панели. В Pro-режиме доступны ручные параметры, в Simple — только основные.")
                            .font(PLFont.caption(11))
                            .foregroundStyle(PLColor.textTertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func binding(for widget: CameraWidget) -> Binding<Bool> {
        Binding(
            get: { enabledWidgetIDs.contains(widget.id) },
            set: { isOn in
                if isOn {
                    enabledWidgetIDs.insert(widget.id)
                } else {
                    enabledWidgetIDs.remove(widget.id)
                }
            }
        )
    }
}

#Preview {
    WidgetTrayView(enabledWidgetIDs: .constant(["flash", "timer", "resolution", "format"]))
}
