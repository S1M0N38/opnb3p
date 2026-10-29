import SwiftUI

/// The custom equaliser: the six firmware bands as vertical faders over a
/// response curve, with a ±6 dB gauge and the current value above each band.
///
/// The curve's nodes sit on the fader centres, using the same travel as the
/// grabbers, so the line reads as a measurement of the knobs rather than a
/// decoration behind them.
struct EQCurveEditor: View {
    @Binding var gains: [Int]

    @Environment(\.colorScheme) private var scheme

    private let trackHeight: CGFloat = 140
    private var amplitude: CGFloat { (trackHeight - 20) / 2 }
    private let valueRowHeight: CGFloat = 13
    private let valueGap: CGFloat = 4
    private let gaugeWidth: CGFloat = 26
    private let gaugeTrailing: CGFloat = 7

    private var isDark: Bool { scheme == .dark }
    private var curveOpacity: Double { isDark ? 0.62 : 0.66 }
    private var areaOpacity: Double { isDark ? 0.11 : 0.115 }
    private var zeroOpacity: Double { isDark ? 0.24 : 0.28 }

    var body: some View {
        VStack(spacing: 0) {
            valueRow
                .padding(.bottom, valueGap)

            HStack(alignment: .top, spacing: 0) {
                gauge.frame(width: gaugeWidth, height: trackHeight)

                ZStack(alignment: .top) {
                    GeometryReader { proxy in
                        let width = proxy.size.width
                        ZStack {
                            Rectangle()
                                .fill(.secondary.opacity(zeroOpacity))
                                .frame(width: width, height: 1)
                                .position(x: width / 2, y: trackHeight / 2)

                            ResponseArea(gains: gains, amplitude: amplitude)
                                .fill(Color.accentColor.opacity(areaOpacity))

                            ResponseCurve(gains: gains, amplitude: amplitude)
                                .stroke(
                                    Color.accentColor.opacity(curveOpacity),
                                    style: StrokeStyle(lineWidth: 1.75, lineCap: .round, lineJoin: .round)
                                )
                        }
                    }
                    .frame(height: trackHeight)

                    HStack(spacing: 0) {
                        ForEach(BudsModel.bands.indices, id: \.self) { index in
                            EQBandFader(
                                band: BudsModel.bands[index],
                                value: $gains[index],
                                height: trackHeight
                            )
                        }
                    }
                }
            }
        }
    }

    private var valueRow: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: gaugeWidth, height: valueRowHeight)

            HStack(spacing: 0) {
                ForEach(BudsModel.bands.indices, id: \.self) { index in
                    Text(valueText(gains[index]))
                        .font(.caption2)
                        .fontWeight(gains[index] == 0 ? .regular : .medium)
                        .monospacedDigit()
                        .foregroundStyle(gains[index] == 0 ? .secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: valueRowHeight)
                }
            }
        }
    }

    /// +6 / 0 / −6 centred on the fader travel, not the panel.
    private var gauge: some View {
        GeometryReader { proxy in
            let width = proxy.size.width - gaugeTrailing
            ZStack(alignment: .topTrailing) {
                Text("+6")
                    .frame(width: width, height: 12, alignment: .trailing)
                    .position(x: width / 2, y: trackHeight / 2 - amplitude)
                Text("0")
                    .frame(width: width, height: 12, alignment: .trailing)
                    .position(x: width / 2, y: trackHeight / 2)
                Text("−6")
                    .frame(width: width, height: 12, alignment: .trailing)
                    .position(x: width / 2, y: trackHeight / 2 + amplitude)
            }
        }
        .font(.system(size: 9))
        .monospacedDigit()
        .foregroundStyle(.secondary)
    }

    private func valueText(_ value: Int) -> String {
        if value > 0 { return "+\(value)" }
        if value < 0 { return "−\(-value)" }
        return "0"
    }
}

/// Smooth response trace whose nodes sit exactly on the band centres.
struct ResponseCurve: Shape {
    var gains: [Int]
    var amplitude: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        guard gains.count > 1 else { return Path() }
        let step = rect.width / CGFloat(gains.count)

        var points = gains.enumerated().map { index, gain -> CGPoint in
            CGPoint(
                x: rect.minX + (CGFloat(index) + 0.5) * step,
                y: rect.midY - CGFloat(gain) / 6 * amplitude
            )
        }
        points.insert(CGPoint(x: rect.minX, y: points[0].y), at: 0)
        points.append(CGPoint(x: rect.maxX, y: points[points.count - 1].y))

        // Monotone cubic (Fritsch–Carlson): smooth, never overshoots a band.
        let count = points.count
        var slope = [CGFloat](repeating: 0, count: count - 1)
        for index in 0..<(count - 1) {
            slope[index] = (points[index + 1].y - points[index].y)
                / (points[index + 1].x - points[index].x)
        }
        var tangent = [CGFloat](repeating: 0, count: count)
        tangent[0] = slope[0]
        tangent[count - 1] = slope[count - 2]
        for index in 1..<(count - 1) {
            let a = slope[index - 1]
            let b = slope[index]
            tangent[index] = a * b <= 0 ? 0 : (a + b) / (2 * (a / b + b / a))
        }

        var path = Path()
        path.move(to: points[0])
        for index in 0..<(count - 1) {
            let h = points[index + 1].x - points[index].x
            let c1 = CGPoint(x: points[index].x + h / 3, y: points[index].y + tangent[index] * h / 3)
            let c2 = CGPoint(x: points[index + 1].x - h / 3, y: points[index + 1].y - tangent[index + 1] * h / 3)
            path.addCurve(to: points[index + 1], control1: c1, control2: c2)
        }
        return path
    }
}

/// The same trace closed back to the zero line so boost/cut reads as an area.
struct ResponseArea: Shape {
    var gains: [Int]
    var amplitude: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = ResponseCurve(gains: gains, amplitude: amplitude).path(in: rect)
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

#Preview {
    @Previewable @State var gains = [6, 0, -5, 0, 0, 0]

    EQCurveEditor(gains: $gains)
        .padding(24)
        .frame(width: 620)
}
