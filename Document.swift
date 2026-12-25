import Foundation

struct FileIssue: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

struct Document {
    let id = UUID().uuidString
    var url: URL?
    var title: String
    var dirty = false
    var original = Data()
    var prefix = Data()
    var encoding = String.Encoding.utf8
    var eol = "\n"
    var text = ""

    static func nextTitle(avoiding names: Set<String>) -> String {
        var index = 0
        var title = "未命名.md"
        while names.contains(title) {
            index += 1
            title = "未命名（\(index)）.md"
        }
        return title
    }

    init(_ name: String) { title = name }
    init(file: URL) throws {
        let path = file.standardizedFileURL.resolvingSymlinksInPath()
        let attributes = try path.resourceValues(forKeys: [.isRegularFileKey,.fileSizeKey])
        guard attributes.isRegularFile == true, let size = attributes.fileSize, size <= 16*1024*1024 else {
            throw FileIssue("请打开不超过 16 MB 的普通文本文件。")
        }
        title = path.lastPathComponent
        url = path
        original = try Data(contentsOf: path)
        for (bytes,codec) in [(Data([239,187,191]),String.Encoding.utf8),(Data([255,254]),.utf16LittleEndian),(Data([254,255]),.utf16BigEndian)] where original.starts(with: bytes) {
            prefix = bytes
            encoding = codec
        }
        let body = original.dropFirst(prefix.count)
        guard let decoded = String(data: body,encoding: encoding), decoded.data(using:encoding) == body,
              !decoded.unicodeScalars.contains(where: { $0.value < 32 && ![9,10,12,13].contains($0.value) }) else {
            throw FileIssue("无法无损读取。支持 UTF-8 和带 BOM 的 UTF-16 文本，请检查文件是否为二进制。")
        }
        let hasCRLF = decoded.contains("\r\n")
        let stripped = decoded.replacingOccurrences(of:"\r\n",with:"")
        let hasCR = stripped.contains("\r"), hasLF = stripped.contains("\n")
        if [hasCRLF,hasCR,hasLF].filter({$0}).count > 1 {
            throw FileIssue("文件混用了多种换行符，为避免改写格式，未载入。")
        }
        eol = hasCRLF ? "\r\n" : (hasCR ? "\r" : "\n")
        text = decoded.replacingOccurrences(of:eol,with:"\n")
    }

    mutating func save(_ value: String, to path: URL) throws {
        if path == url {
            guard let disk = try? Data(contentsOf:path), disk == original else {
                throw FileIssue("磁盘文件已变化或被移走。为保留两份内容，请使用「另存为」。")
            }
        }
        let normalized = value.replacingOccurrences(of:"\r\n",with:"\n").replacingOccurrences(of:"\n",with:eol)
        guard let encoded = normalized.data(using:encoding) else { throw FileIssue("字符编码失败") }
        let data = prefix + encoded
        guard data.count <= 16*1024*1024 else { throw FileIssue("保存内容超出 16 MB 限制。") }
        try data.write(to:path,options:.atomic)
        original = data
        url = path
        title = path.lastPathComponent
    }
}
