import SwiftUI

struct ShutterBar: View {
    let onGallery: () -> Void
    let onShutter: () -> Void
    let onControls: () -> Void

    var body: some View {
        HStack {
            Button(action: onGallery) {
                galleryThumbnail
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Галерея")

            Spacer(minLength: 12)

            Button(action: onShutter) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.38), lineWidth: 2)
                        .frame(width: 82, height: 82)

                    Circle()
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 74, height: 74)

                    Circle()
                        .fill(Color.white)
                        .frame(width: 64, height: 64)
                }
                .contentShape(Circle())
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Спуск затвора")

            Spacer(minLength: 12)

            Button(action: onControls) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 48, height: 48)
                    .plGlass(cornerRadius: 24)
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Виджеты и элементы управления")
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity)
    }

    private var galleryThumbnail: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.14),
                            Color.white.opacity(0.03)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Image(systemName: "photo")
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.7))
        }
        .frame(width: 48, height: 48)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(PLColor.strokeStrong, lineWidth: 0.8)
        }
        .shadow(color: .black.opacity(0.3), radius: 10, y: 5)
    }
}

#Preview {
    ZStack {
        PLColor.background.ignoresSafeArea()
        ShutterBar(onGallery: {}, onShutter: {}, onControls: {})
    }
    .preferredColorScheme(.dark)
}
