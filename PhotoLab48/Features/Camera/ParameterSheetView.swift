import SwiftUI

struct ProParameterPanel: View {
    let parameter: ProParameter
    let selection: String
    let onSelect: (String) -> Void
    let onClose: () -> Void

    private var displayOptions: [String] {
        parameter.options.reversed()
    }

    private var rulerHeight: CGFloat {
        let count = CGFloat(parameter.options.count)
        return min(360, max(150, count * 23))
    }

    var body: some View {
        VStack(spacing: 0) {
            header

            Text(selection)
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.top, 2)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity)
                .contentTransition(.numericText())

            ruler
                .padding(.bottom, 10)
        }
        .frame(width: 112)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(0.35), radius: 18, x: 0, y: 8)
    }

    private var header: some View {
        HStack(spacing: 4) {
            Text(parameter.shortTitle)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(PLStyle.cameraYellow)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: 2)

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.12), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(PLPressButtonStyle())
            .accessibilityLabel("Закрыть")
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
    }

    private var ruler: some View {
        GeometryReader { geometry in
            let options = displayOptions
            let count = max(options.count, 1)
            let height = geometry.size.height
            let step = height / CGFloat(count)

            ZStack(alignment: .topLeading) {
                ForEach(Array(options.enumerated()), id: \.offset) { item in
                    rulerRow(option: item.element, index: item.offset, step: step, width: geometry.size.width)
                }
            }
            .frame(width: geometry.size.width, height: height, alignment: .topLeading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let y = min(max(value.location.y, 0), height - 0.01)
                        let index = min(max(Int(y / step), 0), count - 1)
                        let option = options[index]
                        if option != selection {
                            onSelect(option)
                        }
                    }
            )
        }
        .frame(width: 112, height: rulerHeight)
    }

    private func rulerRow(option: String, index: Int, step: CGFloat, width: CGFloat) -> some View {
        let selected = option == selection
        return HStack(spacing: 0) {
            Capsule()
                .fill(selected ? PLStyle.cameraYellow : Color.white.opacity(0.28))
                .frame(width: selected ? 16 : 7, height: selected ? 2 : 1)

            Spacer(minLength: 2)

            Text(option)
                .font(.system(size: selected ? 12 : 10, weight: selected ? .bold : .medium, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(selected ? PLStyle.cameraYellow : Color.white.opacity(0.62))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(width: width - 16, height: step)
        .position(x: (width - 16) / 2 + 8, y: step * (CGFloat(index) + 0.5))
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        ProParameterPanel(parameter: .iso, selection: "100", onSelect: { _ in }, onClose: {})
    }
}
