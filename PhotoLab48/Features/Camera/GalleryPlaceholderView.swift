import SwiftUI

struct GalleryPlaceholderView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            PLColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                PLSheetHeader("Галерея", subtitle: "Снимки Photo Lab 48", onClose: { dismiss() })

                Spacer()

                VStack(spacing: 12) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 42, weight: .ultraLight))
                        .foregroundStyle(Color.white.opacity(0.3))

                    Text("Пока пусто")
                        .font(PLFont.title(19))
                        .foregroundStyle(PLColor.textPrimary)

                    Text("Здесь появятся ваши снимки.\nГалерея подключается на Этапе 8.")
                        .font(PLFont.body(14))
                        .foregroundStyle(PLColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }
                .padding(.horizontal, 32)

                Spacer()
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview {
    GalleryPlaceholderView()
}
