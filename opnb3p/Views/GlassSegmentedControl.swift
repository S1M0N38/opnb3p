import SwiftUI

/// A three-or-more-way selector in the macOS 27 glass idiom: a glass capsule track
/// with a raised, neutral selection pill that slides between segments.
///
/// The system's segmented `Picker` still draws the accent-filled rectangle; this
/// keeps the new material instead. For selection state it behaves like a segmented
/// control: one choice, equal segments, one selected trait per button.
struct GlassSegmentedControl<Option: Hashable>: View {
    var options: [Option]
    var title: (Option) -> String
    @Binding var selection: Option

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let inset: CGFloat = 3
    private let height: CGFloat = 28

    var body: some View {
        GeometryReader { proxy in
            let segment = (proxy.size.width - inset * 2) / CGFloat(options.count)

            ZStack(alignment: .leading) {
                if let index = options.firstIndex(of: selection) {
                    Capsule()
                        .fill(.background.opacity(0.62))
                        .overlay {
                            Capsule().strokeBorder(.primary.opacity(0.12))
                        }
                        .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
                        .frame(width: segment, height: proxy.size.height - inset * 2)
                        .offset(x: inset + CGFloat(index) * segment, y: inset)
                }

                HStack(spacing: 0) {
                    ForEach(options, id: \.self) { option in
                        Button {
                            selection = option
                        } label: {
                            Text(title(option))
                                .font(.callout)
                                .fontWeight(option == selection ? .medium : .regular)
                                .foregroundStyle(option == selection ? Color.primary : Color.secondary)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(option == selection ? [.isSelected] : [])
                    }
                }
            }
        }
        .frame(height: height)
        .glassEffect(.regular, in: .capsule)
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: selection)
    }
}

#Preview {
    @Previewable @State var level = BudsModel.NoiseLevel.deep

    GlassSegmentedControl(
        options: BudsModel.NoiseLevel.allCases,
        title: \.rawValue,
        selection: $level
    )
    .frame(width: 240)
    .padding(40)
}
