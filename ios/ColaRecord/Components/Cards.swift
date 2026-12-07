import SwiftUI

struct SectionCard<Content: View>: View {
    let emoji: String
    let title: String
    var subtitle: String? = nil
    var actionText: String? = nil
    var onAction: (() -> Void)? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Text(emoji).font(.system(size: 20))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.onSurfaceVariant)
                    }
                }
                Spacer(minLength: 8)
                if let actionText, let onAction {
                    Button(actionText, action: onAction)
                        .font(.subheadline.weight(.medium))
                        .buttonStyle(.plain)
                        .foregroundStyle(Theme.primary)
                }
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 1)
        )
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    init(_ label: String, _ value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.onSurfaceVariant)
                .frame(width: 88, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
    }
}

struct EmptyHint: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 6)
    }
}

struct Tag: View {
    let text: String
    var background: Color = Theme.primaryContainer
    var foreground: Color = Theme.primary

    init(_ text: String, background: Color = Theme.primaryContainer, foreground: Color = Theme.primary) {
        self.text = text
        self.background = background
        self.foreground = foreground
    }

    var body: some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(background, in: Capsule())
            .foregroundStyle(foreground)
    }
}

struct EntryRow: View {
    let title: String
    var subtitle: String = ""
    var photos: [String] = []
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.onSurfaceVariant)
                            .lineLimit(2)
                    }
                    if !photos.isEmpty {
                        PhotoThumbs(names: photos, size: 44)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "pencil")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.onSurfaceVariant)
            }
            .contentShape(Rectangle())
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }
}

struct MiniBarChart: View {
    let values: [Double]
    let labels: [String]
    var color: Color = Theme.primary

    var body: some View {
        let maxValue = max(values.max() ?? 0, 1)
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                VStack(spacing: 4) {
                    ZStack(alignment: .bottom) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color.opacity(0.10))
                        RoundedRectangle(cornerRadius: 3)
                            .fill(color)
                            .frame(height: max(2, CGFloat(value / maxValue) * 88))
                    }
                    .frame(height: 88)
                    Text(labels.indices.contains(index) ? labels[index] : "")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }
}

struct DateNavBar: View {
    let date: String
    let onChange: (String) -> Void
    @State private var showPicker = false

    var body: some View {
        HStack(spacing: 14) {
            Button {
                onChange(DateUtils.shift(date, -1))
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 32, height: 32)
            }

            Button {
                showPicker = true
            } label: {
                VStack(spacing: 2) {
                    Text(DateUtils.displayDate(date))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(DateUtils.weekday(date) + (DateUtils.isToday(date) ? " · 今天" : ""))
                        .font(.caption2)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)

            Button {
                onChange(DateUtils.shift(date, 1))
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 32, height: 32)
            }
        }
        .foregroundStyle(Theme.primary)
        .sheet(isPresented: $showPicker) {
            DatePickerSheet(date: date) { picked in
                onChange(picked)
                showPicker = false
            } onCancel: {
                showPicker = false
            }
        }
    }
}
