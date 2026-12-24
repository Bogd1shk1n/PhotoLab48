import SwiftUI

struct ParameterSheetView: View {
    let parameter: ProParameter
    @Binding var selection: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            PLColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                PLSheetHeader(parameter.title, subtitle: "Текущее значение: \(selection)", onClose: { dismiss() })

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(parameter.options, id: \.self) { option in
                            Button {
                                selection = option
                            } label: {
                                HStack(spacing: 12) {
                                    Text(option)
                                        .font(PLFont.mono(15, weight: option == selection ? .semibold : .regular))
                                        .foregroundStyle(PLColor.textPrimary)

                                    Spacer(minLength: 8)

                                    if option == selection {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(PLColor.accent)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 13)
                                .background {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(option == selection ? PLColor.accentSoft : Color.white.opacity(0.04))
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .stroke(
                                            option == selection ? PLColor.accent.opacity(0.45) : PLColor.stroke,
                                            lineWidth: 0.8
                                        )
                                }
                            }
                            .buttonStyle(PLPressButtonStyle())
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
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
