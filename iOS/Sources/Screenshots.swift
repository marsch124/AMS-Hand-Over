import SwiftUI
import Photos

/// One of the last screenshots in the photo library, with a small picture.
struct ShotThumb: Identifiable {
    let asset: PHAsset
    var id: String { demoID ?? asset.localIdentifier }
    let image: UIImage
    /// Invented screenshots for guide pictures (DEBUG); nil for real ones.
    var demoID: String? = nil
}

enum Screenshots {
    static var status: PHAuthorizationStatus { PHPhotoLibrary.authorizationStatus(for: .readWrite) }
    static var allowed: Bool {
        #if DEBUG
        if GuideDemo.on { return true }
        #endif
        return status == .authorized || status == .limited
    }

    static func requestAccess() async -> Bool {
        if allowed { return true }
        let s = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        return s == .authorized || s == .limited
    }

    /// The five newest screenshots.
    static func latest(_ count: Int = 5) async -> [ShotThumb] {
        guard allowed else { return [] }
        let o = PHFetchOptions()
        o.predicate = NSPredicate(format: "(mediaSubtypes & %d) != 0", PHAssetMediaSubtype.photoScreenshot.rawValue)
        o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        o.fetchLimit = count
        let r = PHAsset.fetchAssets(with: .image, options: o)
        var assets: [PHAsset] = []
        r.enumerateObjects { a, _, _ in assets.append(a) }
        var out: [ShotThumb] = []
        for a in assets {
            if let img = await thumbnail(a) { out.append(ShotThumb(asset: a, image: img)) }
        }
        return out
    }

    private static func thumbnail(_ a: PHAsset) async -> UIImage? {
        await withCheckedContinuation { cont in
            let o = PHImageRequestOptions()
            o.deliveryMode = .highQualityFormat; o.isNetworkAccessAllowed = true; o.resizeMode = .fast
            var done = false
            PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: 240, height: 420), contentMode: .aspectFill, options: o) { img, _ in
                guard !done else { return }
                done = true
                cont.resume(returning: img)
            }
        }
    }

    static func isScreenshot(identifier: String?) -> Bool? {
        guard allowed, let identifier else { return nil }
        let r = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
        guard let a = r.firstObject else { return nil }
        return a.mediaSubtypes.contains(.photoScreenshot)
    }

    /// The original file of a photo, written into a temporary folder.
    static func exportOriginal(_ a: PHAsset) async throws -> URL {
        let res = PHAssetResource.assetResources(for: a)
        guard let r = res.first(where: { $0.type == .photo }) ?? res.first else { throw CocoaError(.fileReadUnknown) }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("handover-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(r.originalFilename)
        let o = PHAssetResourceRequestOptions(); o.isNetworkAccessAllowed = true
        try await PHAssetResourceManager.default().writeData(for: r, toFile: dest, options: o)
        return dest
    }
}
