import SwiftUI

/// A battery level as a ring, so the three levels read at a glance.
struct BatteryDial: View {
    var level: Int
    var size: CGFloat = 54

    private var tint: Color { level > 20 ? .accentColor : .red }

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 6)
            Circle()
                .trim(from: 0, to: Double(level) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(level)%")
                .font(.system(size: size * 0.23, weight: .semibold))
                .monospacedDigit()
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Battery \(level) percent")
    }
}

#Preview {
    HStack {
        BatteryDial(level: 90)
        BatteryDial(level: 12)
    }
    .padding()
}
