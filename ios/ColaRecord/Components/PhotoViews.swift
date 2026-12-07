import SwiftUI
import PhotosUI

struct PhotoThumb: View {
    let name: String
    var size: CGFloat = 44

    var body: some View {
        Group {
            if let image = PhotoStore.shared.image(named: name, maxPixelSize: Int(size * 3)) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.black.opacity(0.06)
                    .overlay(
                        Image(systemName: "photo")
                            .foregroundStyle(.secondary)
                    )
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct ViewerItem: Identifiable {
    let name: String
    var id: String { name }
}

struct PhotoThumbs: View {
    let names: [String]
    var size: CGFloat = 44
    @State private var viewing: ViewerItem?

    var body: some View {
        if !names.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(names, id: \.self) { name in
                        Button {
                            viewing = ViewerItem(name: name)
                        } label: {
                            PhotoThumb(name: name, size: size)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .fullScreenCover(item: $viewing) { item in
                PhotoViewer(name: item.name)
            }
        }
    }
}

struct PhotoEditor: View {
    @Binding var names: [String]
    var maxCount: Int = 9

    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var viewing: ViewerItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("照片")
                .font(.caption)
                .foregroundStyle(Theme.onSurfaceVariant)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(names, id: \.self) { name in
                        ZStack(alignment: .topTrailing) {
                            Button {
                                viewing = ViewerItem(name: name)
                            } label: {
                                PhotoThumb(name: name, size: 84)
                            }
                            .buttonStyle(.plain)

                            Button {
                                names.removeAll { $0 == name }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, Color.black.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                            .offset(x: 5, y: -5)
                        }
                    }

                    if names.count < maxCount {
                        PhotosPicker(
                            selection: $pickerItems,
                            maxSelectionCount: maxCount - names.count,
                            matching: .images
                        ) {
                            VStack(spacing: 4) {
                                Image(systemName: "plus")
                                Text("加照片").font(.caption2)
                            }
                            .frame(width: 84, height: 84)
                            .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(Color.black.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4]))
                            )
                            .foregroundStyle(Theme.primary)
                        }
                    }
                }
            }

            Text("照片仅存本机，备份时会一起打包（\(names.count)/\(maxCount)）")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                for item in items {
                    guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
                    if let name = PhotoStore.shared.save(data: data) {
                        names.append(name)
                    }
                }
                pickerItems = []
            }
        }
        .fullScreenCover(item: $viewing) { item in
            PhotoViewer(name: item.name)
        }
    }
}

struct PhotoViewer: View {
    let name: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let image = PhotoStore.shared.image(named: name) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .ignoresSafeArea()
            } else {
                Text("照片已丢失")
                    .foregroundStyle(.white.opacity(0.7))
            }
            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.black.opacity(0.4), in: Circle())
                    }
                    .padding(16)
                }
                Spacer()
            }
        }
        .onTapGesture { dismiss() }
    }
}
