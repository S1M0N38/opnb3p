import Charts
import SwiftUI

/// The custom curve, drawn from the six values the sliders below it edit.
///
/// A chart instead of a hand-drawn editor: no custom hit-testing, no custom
/// accessibility, and the line cannot drift out of sync with the values because
/// the values are the only input.
struct EQCurve: View {
    let gains: [Int]

    var body: some View {
        Chart(Array(gains.enumerated()), id: \.offset) { index, gain in
            LineMark(
                x: .value("Band", BudsModel.bands[index]),
                y: .value("Gain", gain)
            )
            .interpolationMethod(.catmullRom)

            PointMark(
                x: .value("Band", BudsModel.bands[index]),
                y: .value("Gain", gain)
            )
        }
        .chartYScale(domain: -10...10)
        .frame(height: 140)
        .accessibilityElement()
        .accessibilityLabel("Equalizer curve")
        .accessibilityValue(spoken)
    }

    private var spoken: String {
        zip(BudsModel.bands, gains)
            .map { "\($0) \($1)" }
            .joined(separator: ", ")
    }
}

#Preview {
    Form {
        EQCurve(gains: [6, 0, -5, 0, 0, 0])
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 260)
}
