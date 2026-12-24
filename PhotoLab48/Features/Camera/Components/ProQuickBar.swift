import SwiftUI

struct ProQuickBar: View {
    let values: [String: String]
    let onTap: (ProParameter) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ProParameter.allCases) { parameter in
                    Button {
                        onTap(parameter)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(parameter.shortTitle)
                                .font(PLFont.label(8))
                                .tracking(0.9)
                                .foregroundStyle(PLColor.textSecondary)

                            Text(values[parameter.rawValue] ?? parameter.defaultValue)
                                .font(PLFont.mono(13, weight: .semibold))
                                .foregroundStyle(PLColor.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .plGlass(cornerRadius: 14)
                    }
                    .buttonStyle(PLPressButtonStyle())
                    .accessibilityLabel("\(parameter.title): \(values[parameter.rawValue] ?? parameter.defaultValue)")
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
        ProQuickBar(values: [:], onTap: { _ in })
    }
    .preferredColorScheme(.dark)
}
