import SwiftUI

struct ReportSheet: View {
    let existing: MedicalReport?
    let date: String
    let onClose: () -> Void
    @EnvironmentObject private var store: RecordStore
    @State private var draft: MedicalReport

    init(existing: MedicalReport?, date: String, onClose: @escaping () -> Void) {
        self.existing = existing
        self.date = date
        self.onClose = onClose
        var initial = existing ?? MedicalReport()
        if existing == nil { initial.date = date }
        _draft = State(initialValue: initial)
    }

    var body: some View {
        FormSheet(
            title: "🏥 医生报告资料",
            onDelete: existing == nil ? nil : delete,
            onCancel: onClose,
            onSave: save
        ) {
            DateField("报告 / 就诊日期", $draft.date)
            TextFieldRow("医院 / 机构", $draft.hospital)
            TextFieldRow("医生", $draft.doctor)
            TextFieldRow(
                "报告主题",
                $draft.title,
                placeholder: "如：血常规、体检报告、过敏原检测"
            )
            TextFieldRow(
                "结论 / 医嘱",
                $draft.content,
                minLines: 4,
                placeholder: "记录关键指标、诊断结论、医生嘱咐"
            )
            PhotoEditor(names: Binding(
                get: { decodePhotoList(draft.photos) },
                set: { draft.photos = encodePhotoList($0) }
            ))
            TextFieldRow("备注", $draft.note, minLines: 2)
        }
    }

    private func save() {
        store.upsert(draft, in: \.medicalReports)
        onClose()
    }

    private func delete() {
        if let existing { store.delete(existing, from: \.medicalReports) }
        onClose()
    }
}
