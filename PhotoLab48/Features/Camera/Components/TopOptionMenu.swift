import SwiftUI

struct TopOptionMenu: View {
    let title: String
    let options: [String]
    let selection: String
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.6))
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 4)

            ForEach(options, id: \.self) { option in
                Button {
                    onSelect(option)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(PLStyle.cameraYellow)
                            .opacity(option == selection ? 1 : 0)
                            .frame(width: 16)

                        Text(option)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(.white)

                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
        .frame(width: 236)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.35), radius: 20, x: 0, y: 10)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        TopOptionMenu(title: "Формат", options: ["HEIC", "JPEG", "ProRAW", "RAW+HEIC"], selection: "HEIC", onSelect: { _ in })
    }
}
