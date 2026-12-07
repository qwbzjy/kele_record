import SwiftUI

// MARK: - 表单容器

struct FormSheet<Content: View>: View {
    let title: String
    var onDelete: (() -> Void)? = nil
    let onCancel: () -> Void
    let onSave: () -> Void
    @ViewBuilder var content: () -> Content

    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    content()
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onCancel)
                }
                ToolbarItemGroup(placement: .confirmationAction) {
                    if onDelete != nil {
                        Button("删除", role: .destructive) {
                            confirmDelete = true
                        }
                    }
                    Button("保存", action: onSave)
                        .fontWeight(.semibold)
                }
            }
            .alert("确认删除", isPresented: $confirmDelete) {
                Button("删除", role: .destructive) { onDelete?() }
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后无法恢复，确定要删除这条记录吗？")
            }
        }
        .presentationDetents([.large])
    }
}

struct FieldContainer<Content: View>: View {
    let label: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
            content()
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.black.opacity(0.12), lineWidth: 1)
                )
        }
    }
}

// MARK: - 文本 / 数字

struct TextFieldRow: View {
    let label: String
    @Binding var text: String
    var minLines: Int = 1
    var placeholder: String = ""

    init(
        _ label: String,
        _ text: Binding<String>,
        minLines: Int = 1,
        placeholder: String = ""
    ) {
        self.label = label
        _text = text
        self.minLines = minLines
        self.placeholder = placeholder
    }

    var body: some View {
        FieldContainer(label: label) {
            TextField(placeholder, text: $text, axis: minLines > 1 ? .vertical : .horizontal)
                .lineLimit(minLines > 1 ? minLines...6 : 1...1)
                .textFieldStyle(.plain)
        }
    }
}

struct NumberField: View {
    let label: String
    @Binding var value: Int
    var suffix: String = ""

    init(_ label: String, _ value: Binding<Int>, suffix: String = "") {
        self.label = label
        _value = value
        self.suffix = suffix
    }

    var body: some View {
        FieldContainer(label: label) {
            HStack(spacing: 6) {
                TextField("0", text: Binding(
                    get: { value == 0 ? "" : String(value) },
                    set: { newValue in
                        let digits = newValue.filter(\.isNumber).prefix(4)
                        value = Int(digits) ?? 0
                    }
                ))
                .keyboardType(.numberPad)
                .textFieldStyle(.plain)
                if !suffix.isEmpty {
                    Text(suffix)
                        .font(.subheadline)
                        .foregroundStyle(Theme.onSurfaceVariant)
                }
            }
        }
    }
}

// MARK: - 时间 / 日期

struct TimeField: View {
    let label: String
    @Binding var value: String
    @State private var showPicker = false

    init(_ label: String, _ value: Binding<String>) {
        self.label = label
        _value = value
    }

    var body: some View {
        FieldContainer(label: label) {
            HStack {
                Button {
                    showPicker = true
                } label: {
                    Text(value.isEmpty ? "点击选择" : value)
                        .foregroundStyle(value.isEmpty ? Color.secondary : Color.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)

                if !value.isEmpty {
                    Button {
                        value = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            TimePickerSheet(initial: value) { picked in
                value = picked
                showPicker = false
            } onCancel: {
                showPicker = false
            }
        }
    }
}

struct DateField: View {
    let label: String
    @Binding var value: String
    @State private var showPicker = false

    init(_ label: String, _ value: Binding<String>) {
        self.label = label
        _value = value
    }

    var body: some View {
        FieldContainer(label: label) {
            Button {
                showPicker = true
            } label: {
                HStack {
                    Text(value.isEmpty ? "点击选择" : value)
                        .foregroundStyle(value.isEmpty ? Color.secondary : Color.primary)
                    Spacer()
                    Image(systemName: "calendar")
                        .foregroundStyle(Theme.primary)
                }
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $showPicker) {
            DatePickerSheet(date: value) { picked in
                value = picked
                showPicker = false
            } onCancel: {
                showPicker = false
            }
        }
    }
}

/// 时间选择：打开就是两个滚轮，直接上下滑，无需点箭头或菜单。
struct TimePickerSheet: View {
    let onPick: (String) -> Void
    let onCancel: () -> Void

    @State private var hour: Int
    @State private var minute: Int

    init(initial: String, onPick: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        self.onPick = onPick
        self.onCancel = onCancel
        // 为空时默认当前时间，大多数记录就是"刚刚发生"
        let minutes = DateUtils.minutesOfTime(initial)
            ?? DateUtils.minutesOfTime(DateUtils.nowTime()) ?? 8 * 60
        _hour = State(initialValue: minutes / 60)
        _minute = State(initialValue: minutes % 60)
    }

    private var result: String { String(format: "%02d:%02d", hour, minute) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 4) {
                HStack {
                    Spacer()
                    Button {
                        if let now = DateUtils.minutesOfTime(DateUtils.nowTime()) {
                            hour = now / 60
                            minute = now % 60
                        }
                    } label: {
                        Label("设为现在", systemImage: "clock.arrow.circlepath")
                            .font(.footnote)
                    }
                    .padding(.trailing, 16)
                }
                HStack(spacing: 0) {
                    wheel(title: "时", selection: $hour, count: 24)
                    Text(":")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    wheel(title: "分", selection: $minute, count: 60)
                }
            }
            .padding(.horizontal, 8)
            .navigationTitle("选择时间")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("确定") { onPick(result) }
                }
            }
        }
        .presentationDetents([.height(330)])
    }

    private func wheel(title: String, selection: Binding<Int>, count: Int) -> some View {
        Picker(title, selection: selection) {
            ForEach(0..<count, id: \.self) { option in
                Text(String(format: "%02d", option))
                    .font(.system(.title3, design: .rounded))
                    .monospacedDigit()
                    .tag(option)
            }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity)
        .labelsHidden()
    }
}

struct DatePickerSheet: View {
    let onPick: (String) -> Void
    let onCancel: () -> Void
    @State private var selection: Date

    init(date: String, onPick: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        self.onPick = onPick
        self.onCancel = onCancel
        _selection = State(initialValue: DateUtils.parseDate(date) ?? Date())
    }

    var body: some View {
        NavigationStack {
            DatePicker("", selection: $selection, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding()
                .frame(maxWidth: .infinity)
                .navigationTitle("选择日期")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("取消", action: onCancel)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("确定") {
                            onPick(DateUtils.isoString(from: selection))
                        }
                    }
                }
        }
        .presentationDetents([.height(440)])
    }
}

// MARK: - 评分 / 选项

struct ScoreRow: View {
    let label: String
    let labels: [String]
    @Binding var score: Int

    init(_ label: String, _ labels: [String], _ score: Binding<Int>) {
        self.label = label
        self.labels = labels
        _score = score
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(labels.enumerated()), id: \.offset) { index, text in
                        let value = index + 1
                        Chip(text: text, selected: score == value) {
                            score = score == value ? 0 : value
                        }
                    }
                }
            }
        }
    }
}

struct ChoiceChips: View {
    let label: String
    let options: [String]
    @Binding var selection: String

    init(_ label: String, _ options: [String], _ selection: Binding<String>) {
        self.label = label
        self.options = options
        _selection = selection
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(options, id: \.self) { option in
                        Chip(text: option, selected: selection == option) {
                            selection = selection == option ? "" : option
                        }
                    }
                }
            }
        }
    }
}

struct QuickChips: View {
    let options: [String]
    let onPick: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    Button(option) { onPick(option) }
                        .font(.caption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.background, in: Capsule())
                        .overlay(Capsule().stroke(Color.black.opacity(0.12), lineWidth: 1))
                        .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct Chip: View {
    let text: String
    let selected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(text)
                .font(.subheadline)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    selected ? Theme.primaryContainer : Theme.background,
                    in: Capsule()
                )
                .overlay(
                    Capsule().stroke(
                        selected ? Theme.primary : Color.black.opacity(0.12),
                        lineWidth: selected ? 1.2 : 1
                    )
                )
                .foregroundStyle(selected ? Theme.primary : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

struct LabeledSwitch: View {
    let label: String
    @Binding var isOn: Bool

    init(_ label: String, _ isOn: Binding<Bool>) {
        self.label = label
        _isOn = isOn
    }

    var body: some View {
        Toggle(label, isOn: $isOn)
            .font(.subheadline)
            .tint(Theme.primary)
    }
}
