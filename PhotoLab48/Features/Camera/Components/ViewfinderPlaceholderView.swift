import SwiftUI

struct ViewfinderPlaceholderView: View {
    let showGrid: Bool
    let showHistogram: Bool
    let showLevel: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.13, green: 0.14, blue: 0.16),
                    Color(red: 0.07, green: 0.075, blue: 0.085),
                    Color(red: 0.025, green: 0.025, blue: 0.028)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            Circle()
                .fill(Color.white.opacity(0.07))
                .frame(width: 380, height: 380)
                .blur(radius: 90)
                .offset(x: 100, y: -150)

            Circle()
                .fill(Color(red: 0.34, green: 0.26, blue: 0.14).opacity(0.18))
                .frame(width: 340, height: 340)
                .blur(radius: 80)
                .offset(x: -110, y: 170)

            if showGrid {
                GridOverlay()
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                    .ignoresSafeArea()
            }

            if showLevel {
                LevelIndicator()
                    .offset(y: -16)
            }

            VStack(spacing: 5) {
                Image(systemName: "camera.aperture")
                    .font(.system(size: 30, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(0.22))

                Text("Предпросмотр камеры")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.5))

                Text("подключается на Этапе 4")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.32))
            }
            .offset(y: 80)
        }
        .clipped()
    }
}

struct GridOverlay: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let thirdWidth = rect.width / 3.0
        let thirdHeight = rect.height / 3.0

        for index in 1...2 {
            let x = thirdWidth * CGFloat(index)
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))

            let y = thirdHeight * CGFloat(index)
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }

        return path
    }
}

struct LevelIndicator: View {
    var body: some View {
        HStack(spacing: 4) {
            Capsule()
                .fill(Color.white.opacity(0.5))
                .frame(width: 58, height: 1)

            Rectangle()
                .fill(Color.white.opacity(0.7))
                .frame(width: 1, height: 6)

            Capsule()
                .fill(Color.white.opacity(0.5))
                .frame(width: 58, height: 1)
        }
    }
}

struct HistogramCard: View {
    private let bars: [CGFloat] = [
        0.20, 0.34, 0.52, 0.68, 0.80, 0.72, 0.58, 0.46, 0.60, 0.76,
        0.88, 0.94, 0.82, 0.64, 0.50, 0.42, 0.56, 0.70, 0.61, 0.44,
        0.32, 0.24, 0.16, 0.10
    ]

    var body: some View {
        HStack(alignment: .bottom, spacing: 1.5) {
            ForEach(bars.indices, id: \.self) { index in
                Capsule()
                    .fill(Color.white.opacity(0.6))
                    .frame(maxWidth: .infinity)
                    .frame(height: max(2, 26 * bars[index]))
            }
        }
        .frame(width: 112, height: 26, alignment: .bottom)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(PLStyle.controlBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ViewfinderPlaceholderView(showGrid: true, showHistogram: false, showLevel: true)
    }
}
