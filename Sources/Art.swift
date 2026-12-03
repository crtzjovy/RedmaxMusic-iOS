import Foundation
import AVFoundation
import UIKit

enum Art {
    private static let cache = NSCache<NSString, UIImage>()
    private static var misses = Set<String>()
    private static let lock = NSLock()
    private static let queue = DispatchQueue(label: "redmax.art", qos: .userInitiated, attributes: .concurrent)

    static func cached(_ song: Song) -> UIImage? {
        return cache.object(forKey: song.id as NSString)
    }

    static func load(_ song: Song, completion: @escaping (UIImage?) -> Void) {
        if let img = cached(song) { completion(img); return }
        lock.lock()
        let missed = misses.contains(song.id)
        lock.unlock()
        if missed { completion(nil); return }
        queue.async {
            let img = extract(song)
            if let img = img {
                cache.setObject(img, forKey: song.id as NSString)
            } else {
                lock.lock()
                misses.insert(song.id)
                lock.unlock()
            }
            DispatchQueue.main.async { completion(img) }
        }
    }

    private static func extract(_ song: Song) -> UIImage? {
        let asset = AVURLAsset(url: song.url)
        for item in asset.commonMetadata {
            guard item.commonKey == AVMetadataKey.commonKeyArtwork else { continue }
            var data = item.dataValue
            if data == nil { data = item.value as? Data }
            if let d = data, let img = UIImage(data: d) {
                return downscale(img, maxSide: 600)
            }
        }
        return nil
    }

    private static func downscale(_ img: UIImage, maxSide: CGFloat) -> UIImage {
        let size = img.size
        let longest = max(size.width, size.height)
        if longest <= maxSide || longest == 0 { return img }
        let scale = maxSide / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            img.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
