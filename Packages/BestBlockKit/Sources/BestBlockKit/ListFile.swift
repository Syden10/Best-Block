import Foundation

/// Filter lists are stored LZFSE-compressed as `<file>.lzfse`: about 30% of their size, and
/// decompressing a 3 MB list takes under 10 ms. Plain files are read too, so Best Block's own
/// small lists can ship uncompressed and stay easy to edit.
enum ListFile {
    static func compressedURL(_ url: URL) -> URL { url.appendingPathExtension("lzfse") }

    static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: compressedURL(url).path)
    }

    /// Contents of `url`, from its compressed copy if there is one.
    static func read(_ url: URL) -> Data? {
        if let packed = try? Data(contentsOf: compressedURL(url), options: .mappedIfSafe) {
            return try? (packed as NSData).decompressed(using: .lzfse) as Data
        }
        return try? Data(contentsOf: url)
    }

    /// Writes `data` compressed, next to where a plain `url` would be.
    static func write(_ data: Data, to url: URL) throws {
        let packed = try (data as NSData).compressed(using: .lzfse) as Data
        try packed.write(to: compressedURL(url), options: .atomic)
    }
}
