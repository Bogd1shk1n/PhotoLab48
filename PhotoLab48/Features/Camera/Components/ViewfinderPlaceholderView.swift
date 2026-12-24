import SwiftUI

struct ViewfinderPlaceholderView: View {
    let showGrid: Bool
    let showHistogram: Bool
    let showLevel: Bool

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.125, green: 0.140, blue: 0.170),
                    Color(red: 0.060, green: 0.066, blue: 0.078),
                    PLColor.background
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [
                    Color.white.opacity(0.08),
                    Color.clear
                ],
                center: UnitPoint(x: 0.72, y: 0.26),
                startRadius: 0,
                endRadius: 460
            )

            if showGrid {
                GridOverlay()
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.6)
                    .ignoresSafeArea()
            }

            if showLevel {
                LevelIndicator()
                    .frame(width: 120, height: 20)
                    .offset(y: -10)
            }

            FocusReticle()
                .frame(width: 76, height: 76)
                .offset(y: -92)

            VStack(spacing: 10) {
                Image(systemName: "camera.aperture")
                    .font(.system(size: 42, weight: .ultraLight))
                    .foregroundStyle(Color.white.opacity(0.22))

                Text("ПРЕДПРОСМОТР КАМЕРЫ")
                    .font(PLFont.label(10))
                    .tracking(2.0)
                    .foregroundStyle(Color.white.opacity(0.36))

                Text("подключается на Этапе 4")
                    .font(PLFont.caption(11))
                    .foregroundStyle(Color.white.opacity(0.24))
            }
            .offset(y: 78)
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
        HStack(spacing: 5) {
            Capsule()
                .fill(Color.white.opacity(0.55))
                .frame(width: 42, height: 1.5)

            Capsule()
                .fill(PLColor.accent)
                .frame(width: 14, height: 2.5)

            Capsule()
                .fill(Color.white.opacity(0.55))
                .frame(width: 42, height: 1.5)
        }
    }
}

struct FocusReticle: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(Color.white.opacity(0.22), lineWidth: 0.8)

            FocusCorners()
                .stroke(PLColor.accent.opacity(0.95), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
        }
    }
}

struct FocusCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let insetRect = rect.insetBy(dx: 2, dy: 2)
        let length: CGFloat = 15
        var path = Path()

        path.move(to: CGPoint(x: insetRect.minX, y: insetRect.minY + length))
        path.addLine(to: CGPoint(x: insetRect.minX, y: insetRect.minY))
        path.addLine(to: CGPoint(x: insetRect.minX + length, y: insetRect.minY))

        path.move(to: CGPoint(x: insetRect.maxX - length, y: insetRect.minY))
        path.addLine(to: CGPoint(x: insetRect.maxX, y: insetRect.minY))
        path.addLine(to: CGPoint(x: insetRect.maxX, y: insetRect.minY + length))

        path.move(to: CGPoint(x: insetRect.maxX, y: insetRect.maxY - length))
        path.addLine(to: CGPoint(x: insetRect.maxX, y: insetRect.maxY))
        path.addLine(to: CGPoint(x: insetRect.maxX - length, y: insetRect.maxY))

        path.move(to: CGPoint(x: insetRect.minX + length, y: insetRect.maxY))
        path.addLine(to: CGPoint(x: insetRect.minX, y: insetRect.maxY))
        path.addLine(to: CGPoint(x: insetRect.minX, y: insetRect.maxY - length))

        return path
    }
}

struct HistogramCard: View {
    private let bars: [CGFloat] = [
        0.20, 0.34, 0.52, 0.68, 0.80, 0.72, 0.58, 0.46, 0.60, 0.76,
        0.88, 0.94, 0.82, 0.64, 0.50, 0.42, 0.56, 0.70, 0.61, 0.44,
        0.32, 0.24, 0.16, 0.10
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("HISTOGRAM")
                    .font(PLFont.label(8))
                    .tracking(1.1)
                    .foregroundStyle(Color.white.opacity(0.62))

                Spacer(minLength: 4)

                Text("RGB")
                    .font(PLFont.mono(8))
                    .foregroundStyle(PLColor.accent)
            }

            HStack(alignment: .bottom, spacing: 1.4) {
                ForEach(bars.indices, id: \.self) { index in
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    PLColor.accent.opacity(0.95),
                                    Color.white.opacity(0.28)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: max(3, 32 * bars[index]))
                }
            }
            .frame(height: 32, alignment: .bottom)
        }
        .padding(10)
        .plGlass(cornerRadius: 14, tint: Color.black.opacity(0.34))
    }
}

#Preview {
    ZStack {
        PLColor.background.ignoresSafeArea()
        ViewfinderPlaceholderView(showGrid: true, showHistogram: true, showLevel: true)
    }
    .preferredColorScheme(.dark)
}
