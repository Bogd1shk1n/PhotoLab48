import UIKit

struct GalleryItem: Identifiable {
    let id: URL
    let url: URL
    let image: UIImage
    let date: Date
}

enum CaptureStorage {
    static var directory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = docs.appendingPathComponent("PhotoLab48Captures", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    @discardableResult
    static func save(data: Data, fileExtension: String) -> URL? {
        let url = directory.appendingPathComponent("IMG_\(intTimestamp()).\(fileExtension)")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    static func loadItems() -> [GalleryItem] {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        let keySet = Set(keys)
        let sorted = urls.sorted { a, b in
            let valuesA = try? a.resourceValues(forKeys: keySet)
            let valuesB = try? b.resourceValues(forKeys: keySet)
            let dateA = valuesA?.contentModificationDate ?? .distantPast
            let dateB = valuesB?.contentModificationDate ?? .distantPast
            return dateA > dateB
        }
        return sorted.compactMap { url in
            guard let image = UIImage(contentsOfFile: url.path) else { return nil }
            let values = try? url.resourceValues(forKeys: keySet)
            let date = values?.contentModificationDate ?? .distantPast
            return GalleryItem(id: url, url: url, image: image, date: date)
        }
    }

    private static func intTimestamp() -> Int {
        Int(Date().timeIntervalSince1970 * 1000)
    }
}
