import SwiftUI
import UIKit

struct ShutterBar: View {
    let thumbnail: UIImage?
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
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.white.opacity(0.14))

            if let thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            } else {
                Image(systemName: "photo")
                    .font(.system(size: 16, weight: .regular))
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
        .frame(width: 46, height: 46)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
        }
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ShutterBar(thumbnail: nil, onGallery: {}, onShutter: {}, onSwitch: {})
    }
}
