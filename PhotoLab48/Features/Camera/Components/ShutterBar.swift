import SwiftUI

struct ShutterBar: View {
    let onGallery: () -> Void
    let onShutter: () -> Void
    let onSwitch: () -> Void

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
                        .stroke(Color.white, lineWidth: 4)
                        .frame(width: 74, height: 74)

                    Circle()
                        .fill(Color.white)
                        .frame(width: 60, height: 60)
                }
                .contentShape(Circle())
            }
            .buttonStyle(PLShutterButtonStyle())
            .accessibilityLabel("Спуск затвора")

            Spacer(minLength: 12)

            Button(action: onSwitch) {
                Image(systemName: "arrow.triangle.2.circlepath.camera")
                    .font(.system(size: 17, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.white)
                    .frame(width: 46, height: 46)
                    .background(PLStyle.controlBackground, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Переключить камеру")
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: 430)
        .frame(maxWidth: .infinity)
    }

    private var galleryThumbnail: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color.white.opacity(0.14))
            .frame(width: 46, height: 46)
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
            }
            .overlay {
                Image(systemName: "photo")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ShutterBar(onGallery: {}, onShutter: {}, onSwitch: {})
    }
}
