import Foundation

// 对应 common/ZipExporter.ets：将已下载章节图片打包为 ZIP（无第三方依赖，STORE 模式）

enum ZipExporter {
    static func sanitize(_ name: String) -> String {
        let set = CharacterSet(charactersIn: "/\\:?*\"<>|\n\r\t")
        let cleaned = name.components(separatedBy: set).joined(separator: "_")
        return cleaned.isEmpty ? "album" : cleaned
    }

    /// 将 Downloads/{albumId} 下所有已下载图片打包为 zip，返回临时文件路径
    static func exportAlbum(albumId: Int, albumName: String) throws -> URL {
        let root = Storage.shared.downloadDirectory().appendingPathComponent(String(albumId), isDirectory: true)
        guard FileManager.default.fileExists(atPath: root.path) else {
            throw NSError(domain: "ZipExporter", code: -1, userInfo: [NSLocalizedDescriptionKey: "没有已下载的章节可导出"])
        }
        let files = (try? FileManager.default.subpathsOfDirectory(atPath: root.path)) ?? []
            .filter { !$0.hasSuffix("/") && IMAGE_SUFFIX_LIST.contains(($0 as NSString).pathExtension.lowercased()) }
            .sorted()
        guard !files.isEmpty else {
            throw NSError(domain: "ZipExporter", code: -2, userInfo: [NSLocalizedDescriptionKey: "没有可导出的图片"])
        }

        let prefix = "\(sanitize(albumName))_\(albumId)/"
        var archive = Data()
        var central = Data()
        var offset: UInt32 = 0

        for rel in files {
            let full = root.appendingPathComponent(rel)
            guard let content = try? Data(contentsOf: full) else { continue }
            let entryName = prefix + rel
            let nameBytes = Data(entryName.utf8)
            let crc = crc32(content)
            let size = UInt32(content.count)

            appendUInt32(0x04034b50, to: &archive)
            appendUInt16(20, to: &archive)
            appendUInt16(0x0800, to: &archive) // UTF-8 文件名
            appendUInt16(0, to: &archive)      // STORE
            appendUInt16(0, to: &archive)
            appendUInt16(0, to: &archive)
            appendUInt32(crc, to: &archive)
            appendUInt32(size, to: &archive)
            appendUInt32(size, to: &archive)
            appendUInt16(UInt16(nameBytes.count), to: &archive)
            appendUInt16(0, to: &archive)
            archive.append(nameBytes)
            archive.append(content)

            appendUInt32(0x02014b50, to: &central)
            appendUInt16(20, to: &central)
            appendUInt16(20, to: &central)
            appendUInt16(0x0800, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt32(crc, to: &central)
            appendUInt32(size, to: &central)
            appendUInt32(size, to: &central)
            appendUInt16(UInt16(nameBytes.count), to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt16(0, to: &central)
            appendUInt32(0, to: &central)
            appendUInt32(offset, to: &central)
            central.append(nameBytes)

            offset += UInt32(30 + nameBytes.count + content.count)
        }

        let cdSize = UInt32(central.count)
        appendUInt32(0x06054b50, to: &archive)
        appendUInt16(0, to: &archive)
        appendUInt16(0, to: &archive)
        appendUInt16(UInt16(files.count), to: &archive)
        appendUInt16(UInt16(files.count), to: &archive)
        appendUInt32(cdSize, to: &archive)
        appendUInt32(offset, to: &archive)
        appendUInt16(0, to: &archive)
        archive.append(central)

        let outDir = Storage.shared.zipExportDirectory()
        let url = outDir.appendingPathComponent("\(sanitize(albumName))_\(albumId).zip")
        try archive.write(to: url, options: .atomic)
        return url
    }

    private static func appendUInt16(_ v: UInt16, to data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static func appendUInt32(_ v: UInt32, to data: inout Data) {
        var le = v.littleEndian
        withUnsafeBytes(of: &le) { data.append(contentsOf: $0) }
    }

    private static let crcTable: [UInt32] = {
        (0..<256).map { i in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) == 1 ? (0xedb88320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xffffffff
        for b in data { crc = crcTable[Int((crc ^ UInt32(b)) & 0xff)] ^ (crc >> 8) }
        return crc ^ 0xffffffff
    }
}
