import SwiftUI

struct WidgetTrayView: View {
    @Binding var enabledWidgetIDs: Set<String>
    @Environment(\.dismiss) private var dismiss
    @State private var category: WidgetCategory = .basic

    private var widgets: [CameraWidget] {
        CameraWidget.all.filter { $0.category == category }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Категория", selection: $category) {
                        ForEach(WidgetCategory.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                }

                Section {
                    ForEach(widgets) { widget in
                        Toggle(isOn: binding(for: widget)) {
                            Label(widget.title, systemImage: widget.icon)
                        }
                    }
                } footer: {
                    Text("Виджеты отображаются в верхней панели. В Pro-режиме доступны ручные параметры, в Simple — только основные.")
                }
            }
            .navigationTitle("Элементы управления")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
