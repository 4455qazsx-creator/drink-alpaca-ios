import SwiftUI
import UIKit

// MARK: - 插画加载（双保险：资源目录优先，散放 PNG 兜底）
// 1. 优先读 Assets.xcassets 里的同名图片集（UIImage(named:) 只认资源目录）
// 2. 资源目录没有时，回退读取安装包里散放的同名 PNG（根目录或 LlamaArt 子目录），
//    这样即使打包方式变化，图片也不会再加载成空白。

enum Artwork {
    private static let cache = NSCache<NSString, UIImage>()

    /// 按名字取图：资源目录 → 包内散放 PNG
    static func uiImage(named name: String) -> UIImage? {
        let key = name as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let img = load(named: name) else { return nil }
        cache.setObject(img, forKey: key)
        return img
    }

    /// SwiftUI 用图；加载不到返回 nil
    static func image(named name: String) -> Image? {
        uiImage(named: name).map { Image(uiImage: $0) }
    }

    private static func load(named name: String) -> UIImage? {
        // 1. 资源目录（Assets.xcassets）
        if let img = UIImage(named: name) {
            return img
        }
        // 2. 散放在安装包里的 PNG
        let bundle = Bundle.main
        let candidates: [URL?] = [
            bundle.url(forResource: name, withExtension: "png"),
            bundle.url(forResource: name, withExtension: "png", subdirectory: "LlamaArt")
        ]
        for case let url? in candidates {
            if let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
                return img
            }
        }
        return nil
    }
}

/// 等比缩放铺满可用空间的插画视图（缺失时为空视图）
struct ArtworkImage: View {
    let name: String

    var body: some View {
        if let img = Artwork.uiImage(named: name) {
            Image(uiImage: img)
                .resizable()
                .aspectRatio(contentMode: .fit)
        }
    }
}