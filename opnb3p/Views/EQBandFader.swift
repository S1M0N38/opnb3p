import SwiftUI

/// One band of the custom equaliser: a vertical fader with a white grabber,
/// accent fill from zero, and the firmware frequency underneath.
///
/// Drag anywhere on the column, use ↑ / ↓ when focused, or adjust it with
/// VoiceOver; the value always stays inside −6…+6.
struct EQBandFader: View {
    var band: String
    @Binding var value: Int
    var height: CGFloat = 140

    @FocusState private var isFocused: Bool

    private let range = 6
    private let trackWidth: CGFloat = 4
    private let knobWidth: CGFloat = 16
    private let knobHeight: CGFloat = 20

    /// The knob centre travels inside the track, so the grabber never leaves it.
    private var halfTravel: CGFloat { (height - knobHeight) / 2 }
    private var knobOffset: CGFloat { -CGFloat(value) / CGFloat(range) * halfTravel }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Capsule()
                    .fill(.quaternary)
                    .frame(width: trackWidth, height: halfTravel * 2)

                Rectangle()
                    .fill(.secondary.opacity(0.35))
                    .frame(width: knobWidth + 4, height: 1)

                if value != 0 {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: trackWidth, height: abs(knobOffset))
                        .offset(y: knobOffset / 2)
                }

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white)
                    .overlay {
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(
                                isFocused ? Color.accentColor.opacity(0.9) : .black.opacity(0.18),
                                lineWidth: isFocused ? 1.5 : 1
                            )
                    }
                    .frame(width: knobWidth, height: knobHeight)
                    .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
                    .offset(y: knobOffset)
            }
            .frame(height: height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let up = height / 2 - gesture.location.y
                        let newValue = Int((up / halfTravel * CGFloat(range)).rounded())
                        value = min(range, max(-range, newValue))
                    }
            )
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .onKeyPress(.upArrow) {
                step(1)
                return .handled
            }
            .onKeyPress(.downArrow) {
                step(-1)
                return .handled
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(band) band")
            .accessibilityValue(valueText)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: step(1)
                case .decrement: step(-1)
                @unknown default: break
                }
            }

            Text(band)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .fixedSize()
                .frame(height: 15)
        }
        .frame(maxWidth: .infinity)
    }

    private var valueText: String {
        if value > 0 { return "\(value) decibels" }
        if value < 0 { return "minus \(abs(value)) decibels" }
        return "0 decibels"
    }

    private func step(_ delta: Int) {
        value = min(range, max(-range, value + delta))
    }
}

#Preview {
    @Previewable @State var value = -3

    EQBandFader(band: "1 kHz", value: $value)
        .frame(width: 90)
        .padding(40)
}
