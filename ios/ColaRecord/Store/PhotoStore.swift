import UIKit

/// 照片统一存到 App 私有 Documents/images，文件名 UUID.jpg。
/// 压缩口径与安卓一致：最长边 1600px，JPEG 质量 85。
final class PhotoStore {
    static let shared = PhotoStore()

    let directory: URL
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        directory = documents.appendingPathComponent("images", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        cache.countLimit = 200
    }

    func fileURL(named name: String) -> URL {
        directory.appendingPathComponent(name, isDirectory: false)
    }

    func exists(_ name: String) -> Bool {
        guard PhotoName.isValid(name) else { return false }
        return FileManager.default.fileExists(atPath: fileURL(named: name).path)
    }

    func image(named name: String, maxPixelSize: Int? = nil) -> UIImage? {
        guard PhotoName.isValid(name) else { return nil }
        let key = maxPixelSize.map { "\(name)@\($0)" } ?? name
        if let cached = cache.object(forKey: key as NSString) { return cached }

        let url = fileURL(named: name)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }

        let image: UIImage?
        if let maxPixelSize {
            image = Self.downsample(url: url, maxPixelSize: maxPixelSize)
        } else {
            image = UIImage(contentsOfFile: url.path)
        }
        if let image {
            cache.setObject(image, forKey: key as NSString)
        }
        return image
    }

    /// 保存一张图片，返回写入的文件名；失败返回 nil。
    func save(image: UIImage) -> String? {
        // 先按 EXIF 方向绘制成正常方向，再缩放。
        let prepared = Self.resized(image, maxDimension: 1600)
        guard let jpeg = prepared.jpegData(compressionQuality: 0.85) else { return nil }
        let name = UUID().uuidString.lowercased() + ".jpg"
        do {
            try jpeg.write(to: fileURL(named: name), options: .atomic)
        } catch {
            return nil
        }
        return name
    }

    func save(data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        return save(image: image)
    }

    func delete(_ name: String) {
        guard PhotoName.isValid(name) else { return }
        try? FileManager.default.removeItem(at: fileURL(named: name))
        cache.removeObject(forKey: name as NSString)
    }

    func clearAll() {
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        cache.removeAllObjects()
    }

    func clearMemoryCache() {
        cache.removeAllObjects()
    }

    /// 图片目录总字节数（递归）。
    func totalBytes() -> Int64 {
        Self.directorySize(directory)
    }

    static func directorySize(_ url: URL) -> Int64 {
        let keys: [URLResourceKey] = [.fileSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return 0 }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true,
                  let size = values.fileSize
            else { continue }
            total += Int64(size)
        }
        return total
    }

    private static func downsample(url: URL, maxPixelSize: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func resized(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        let longest = max(pixelWidth, pixelHeight)
        guard longest > maxDimension else { return image }

        let ratio = maxDimension / longest
        let target = CGSize(
            width: max(1, floor(pixelWidth * ratio)),
            height: max(1, floor(pixelHeight * ratio))
        )
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
