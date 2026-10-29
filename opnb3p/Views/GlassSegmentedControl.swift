import SwiftUI

/// A segmented control in the macOS 27 glass idiom: a glass capsule track with a
/// frosted, raised selection pill that slides between equal segments.
///
/// The track is one glass shape inside a `GlassEffectContainer`; the pill is an
/// `ultraThinMaterial` capsule, because glass cannot sample glass — the same recipe
/// the community `GlassSegmentedControl` references use.
struct GlassSegmentedControl<Option: Hashable>: View {
    var options: [Option]
    var title: (Option) -> String
    @Binding var selection: Option

    @Namespace private var selectionNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer(spacing: 0) {
            HStack(spacing: 2) {
                ForEach(options, id: \.self) { option in
                    segment(option)
                }
            }
            .padding(3)
            .glassEffect(.regular, in: .capsule)
        }
        .frame(height: 28)
    }

    private func segment(_ option: Option) -> some View {
        let selected = option == selection

        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.82)) {
                selection = option
            }
        } label: {
            Text(title(option))
                .font(.callout.weight(.medium))
                .foregroundStyle(selected ? Color.primary : Color.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background {
                    if selected {
                        Capsule()
                            .fill(.ultraThinMaterial)
                            .overlay {
                                Capsule().strokeBorder(.primary.opacity(0.08))
                            }
                            .matchedGeometryEffect(id: "selection", in: selectionNamespace)
                    }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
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
