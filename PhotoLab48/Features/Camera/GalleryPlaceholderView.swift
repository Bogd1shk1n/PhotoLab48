import SwiftUI

struct GalleryPlaceholderView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Пока пусто",
                systemImage: "photo.on.rectangle",
                description: Text("Здесь появятся ваши снимки.\nГалерея подключается на Этапе 8.")
            )
            .navigationTitle("Галерея")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview {
    GalleryPlaceholderView()
}
