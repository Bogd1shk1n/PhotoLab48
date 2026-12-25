import SwiftUI

struct ProQuickBar: View {
    let values: [String: String]
    let onTap: (ProParameter) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(ProParameter.allCases) { parameter in
                    Button {
                        onTap(parameter)
                    } label: {
                        VStack(spacing: 1) {
                            Text(parameter.shortTitle)
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.55))

                            Text(value(for: parameter))
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(isModified(parameter) ? PLStyle.cameraYellow : Color.white)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PLPressButtonStyle())
                    .accessibilityLabel("\(parameter.title): \(value(for: parameter))")
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background(PLStyle.controlBackground, in: Capsule())
            .padding(.horizontal, 16)
        }
    }

    private func value(for parameter: ProParameter) -> String {
        values[parameter.rawValue] ?? parameter.defaultValue
    }

    private func isModified(_ parameter: ProParameter) -> Bool {
        guard let current = values[parameter.rawValue] else { return false }
        return current != parameter.defaultValue
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ProQuickBar(values: [:], onTap: { _ in })
    }
}
