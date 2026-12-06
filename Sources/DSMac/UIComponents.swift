import SwiftUI

struct PopoverCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let base = VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)

        if #available(macOS 26.0, *) {
            base.glassEffect(.regular, in: shape)
        } else {
            base
                .background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75))
        }
    }
}

struct StatusPill: View {
    let text: String
    var icon: String? = nil
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, 7)
        .padding(.vertical, 2.5)
        .background(tint.opacity(0.15), in: Capsule())
        .foregroundStyle(tint)
    }
}

struct ValueBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .monospaced))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
    }
}

struct SettingsIconBadge: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 24, height: 24)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}

struct QuantizedSliderRow: View {
    let title: String
    var subtitle: String? = nil
    let icon: String?
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    var unit: String = ""

    var body: some View {
        LabeledContent {
            HStack(spacing: 10) {
                Slider(
                    value: Binding(
                        get: { value },
                        set: { newValue in
                            if step > 0 {
                                value = (newValue / step).rounded() * step
                            } else {
                                value = newValue
                            }
                        }
                    ),
                    in: range
                )
                .frame(width: 170)

                ValueBadge(text: String(format: format, value) + unit)
                    .frame(minWidth: 64, alignment: .trailing)
            }
        } label: {
            HStack(alignment: .top, spacing: 8) {
                if let icon {
                    Image(systemName: icon)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(width: 16, alignment: .center)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 3)
    }
}

struct ToggleWithSliderRow: View {
    let title: String
    var subtitle: String? = nil
    let icon: String
    @Binding var isOn: Bool
    let sliderTitle: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    var unit: String = ""

    var body: some View {
        LabeledContent {
            VStack(spacing: 12) {
                HStack(alignment: .center, spacing: 12) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: icon)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .frame(width: 16, alignment: .center)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(title)
                                .foregroundStyle(.primary)
                            if let subtitle {
                                Text(subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer(minLength: 12)

                    Toggle("", isOn: $isOn)
                        .toggleStyle(.switch)
                        .labelsHidden()
                }

                if isOn {
                    HStack(alignment: .center, spacing: 10) {
                        Text(sliderTitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 24)

                        Spacer(minLength: 12)

                        Slider(
                            value: Binding(
                                get: { value },
                                set: { newValue in
                                    if step > 0 {
                                        value = (newValue / step).rounded() * step
                                    } else {
                                        value = newValue
                                    }
                                }
                            ),
                            in: range
                        )
                        .frame(width: 170)

                        ValueBadge(text: String(format: format, value) + unit)
                            .frame(minWidth: 64, alignment: .trailing)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        } label: {
            EmptyView()
        }
        .labelsHidden()
        .padding(.vertical, 3)
    }
}

struct CompactSliderRow: View {
    let title: String
    let icon: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: String
    var isDisabled: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(title, systemImage: icon)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(isDisabled ? .tertiary : .primary)
                Spacer()
                Text(String(format: format, value))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(
                value: Binding(
                    get: { value },
                    set: { newValue in
                        if step > 0 {
                            value = (newValue / step).rounded() * step
                        } else {
                            value = newValue
                        }
                    }
                ),
                in: range
            )
            .controlSize(.small)
            .disabled(isDisabled)
        }
    }
}
