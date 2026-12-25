import Foundation
@main struct Tests {
 static func main() throws {
    var names = Set<String>()
    for expected in ["未命名.md", "未命名（1）.md", "未命名（2）.md"] {
        precondition(Document.nextTitle(avoiding: names) == expected)
        names.insert(expected)
    }
    names.remove("未命名（1）.md")
    precondition(Document.nextTitle(avoiding:names) == "未命名（1）.md")
    print("PASS: default Markdown names, numbering and reuse")
    let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer {try? FileManager.default.removeItem(at:path)}
    for (bom,codec) in [(Data(),String.Encoding.utf8),(Data([239,187,191]),.utf8),(Data([255,254]),.utf16LittleEndian),(Data([254,255]),.utf16BigEndian)] {
        for eol in ["\n","\r","\r\n"] {
            let bytes = bom+"测试🙂\(eol)abc\(eol)".data(using:codec)!
            try bytes.write(to:path)
            var doc = try Document(file:path)
            precondition(doc.text == "测试🙂\nabc\n")
            try doc.save(doc.text,to:path)
            let written = try Data(contentsOf:path)
            precondition(written == bytes)
            try Data("changed".utf8).write(to:path)
            do {try doc.save("overwrite",to:path);fatalError()} catch is FileIssue {}
        }
    }
    for bad in [Data([0,8]),Data([0xff,0xc4]),Data("a\rb\nc".utf8),Data(count:16*1024*1024+1)] {
        try bad.write(to:path)
        do {_ = try Document(file:path);fatalError()} catch is FileIssue {}
    }
    print("PASS: 12 round trips, 12 conflicts, 4 rejections")
 }
}
