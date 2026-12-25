import SwiftUI

struct ParameterSheetView: View {
    let parameter: ProParameter
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(parameter.options, id: \.self) { option in
                        Button {
                            selection = option
                        } label: {
                            HStack(spacing: 12) {
                                Text(option)
                                    .font(.body.monospacedDigit())
                                    .foregroundStyle(.primary)

                                Spacer(minLength: 8)

                                if option == selection {
                                    Image(systemName: "checkmark")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(PLStyle.cameraYellow)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Значение")
                } footer: {
                    Text("Текущее значение: \(selection)")
                }
            }
            .navigationTitle(parameter.title)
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
}

#Preview {
    ParameterSheetView(
        parameter: .iso,
        selection: .constant("100")
    )
}
