import SwiftUI

/// Which part of the photo a widget shows: the middle of the view, from 0 to 1, and how far it is zoomed in.
struct Crop: Codable, Equatable {
    var x = 0.5, y = 0.5, zoom = 1.0
    /// The visible part in pixels, always kept inside the photo.
    func rect(_ size: CGSize, _ shape: Double) -> CGRect {
        let full = size.width / size.height > shape ? CGSize(width: size.height * shape, height: size.height) : CGSize(width: size.width, height: size.width / shape)
        let w = full.width / zoom, h = full.height / zoom
        return CGRect(x: min(max(size.width * x - w / 2, 0), size.width - w), y: min(max(size.height * y - h / 2, 0), size.height - h), width: w, height: h)
    }
}
enum PhotoShape: String, CaseIterable, Identifiable {
    case wide, square
    var id: String { rawValue }
    var ratio: Double { self == .wide ? 344.0 / 164 : 1 }
}
/// How one photo gives way to the next.
enum PhotoChange: String, Codable, CaseIterable, Identifiable {
    case fade, push, rise, zoom, blur, none
    var id: String { rawValue }
    var name: String { ["fade": "Fade", "push": "Push from the side", "rise": "Push from below", "zoom": "Zoom", "blur": "Blur", "none": "None"][rawValue]! }
}
/// One of your photos, in a folder of its own: a copy of it, its crops, and the two cut-outs the widget shows.
struct Photo: Identifiable, Hashable {
    let id: String
    static let folder = settings.appendingPathComponent("photos"), order = folder.appendingPathComponent("order.json")
    private var home: URL { Photo.folder.appendingPathComponent(id) }
    var original: URL { home.appendingPathComponent("original.jpg") }
    /// Already cut and small, because widgets have little memory.
    func file(_ s: PhotoShape) -> URL { home.appendingPathComponent("\(s.rawValue).jpg") }

    static func all() -> [Photo] {
        ((try? JSONDecoder().decode([String].self, from: Data(contentsOf: order))) ?? []).map { Photo(id: $0) }.filter { FileManager.default.fileExists(atPath: $0.file(.wide).path) }
    }
    static func save(order list: [Photo]) throws { try JSONEncoder().encode(list.map(\.id)).write(to: order, options: .atomic) }
    /// The one to show at a time. All widgets agree, and a daily photo changes at midnight.
    static func index(at d: Date, every seconds: Double, of count: Int) -> Int {
        Int(((d.timeIntervalSinceReferenceDate + Double(TimeZone.current.secondsFromGMT(for: d))) / seconds).rounded(.down)) % max(count, 1)
    }

    static func read(_ url: URL) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(src, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 2600] as CFDictionary)
    }
    var crops: [String: Crop] { (try? JSONDecoder().decode([String: Crop].self, from: Data(contentsOf: home.appendingPathComponent("crops.json")))) ?? [:] }
    static func cut(_ image: CGImage, _ crop: Crop, _ shape: PhotoShape) -> CGImage? {
        let width = 688, height = Int((688 / shape.ratio).rounded())
        guard let part = image.cropping(to: crop.rect(CGSize(width: image.width, height: image.height), shape.ratio)),
              let c = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        c.interpolationQuality = .high
        c.draw(part, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage()
    }
    /// Writes the cut-outs, and the copy of the photo too when it is new.
    func save(_ image: CGImage, _ crops: [String: Crop]) throws {
        func write(_ i: CGImage, _ url: URL) throws {
            guard let d = NSBitmapImageRep(cgImage: i).representation(using: .jpeg, properties: [.compressionFactor: 0.9]) else { throw CocoaError(.fileWriteUnknown) }
            try d.write(to: url, options: .atomic)
        }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: original.path) { try write(image, original) }
        for s in PhotoShape.allCases {
            guard let part = Photo.cut(image, crops[s.rawValue] ?? Crop(), s) else { throw CocoaError(.fileWriteUnknown) }
            try write(part, file(s))
        }
        try JSONEncoder().encode(crops).write(to: home.appendingPathComponent("crops.json"), options: .atomic)
    }
    /// Deletes only the widget's own copies. The photo you picked is not touched.
    func remove() throws { try FileManager.default.removeItem(at: home) }

    /// Carries over the one photo from before there could be several.
    static func moveOld() {
        let old = settings.appendingPathComponent("photo.jpg"), oldCrops = settings.appendingPathComponent("crops.json")
        guard all().isEmpty, let image = read(old) else { return }
        let p = Photo(id: UUID().uuidString), crops = (try? JSONDecoder().decode([String: Crop].self, from: Data(contentsOf: oldCrops))) ?? [:]
        guard (try? p.save(image, crops)) != nil, (try? save(order: [p])) != nil else { return }
        for u in [old, oldCrops] + ["wide", "square"].map({ settings.appendingPathComponent("photo-\($0).jpg") }) { try? FileManager.default.removeItem(at: u) }
    }
}
