import SwiftUI
import UIKit

struct GalleryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var items: [GalleryItem] = []
    @State private var selected: GalleryItem?

    private let columns = [
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2),
        GridItem(.flexible(), spacing: 2)
    ]

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty {
                    ContentUnavailableView(
                        "Пока пусто",
                        systemImage: "photo.on.rectangle",
                        description: Text("Снимки появятся здесь после съёмки.")
                    )
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 2) {
                            ForEach(items) { item in
                                Button {
                                    selected = item
                                } label: {
                                    Color.clear
                                        .aspectRatio(1, contentMode: .fit)
                                        .overlay(
                                            Image(uiImage: item.image)
                                                .resizable()
                                                .scaledToFill()
                                        )
                                        .clipped()
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Галерея")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .onAppear {
                items = CaptureStorage.loadItems()
            }
            .fullScreenCover(item: $selected) { item in
                ZStack {
                    Color.black.ignoresSafeArea()

                    Image(uiImage: item.image)
                        .resizable()
                        .scaledToFit()
                        .ignoresSafeArea()

                    VStack {
                        HStack {
                            Spacer()
                            Button {
                                selected = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 38, height: 38)
                                    .background(Color.black.opacity(0.55), in: Circle())
                            }
                            .accessibilityLabel("Закрыть")
                            .padding(16)
                        }
                        Spacer()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview {
    GalleryView()
}
