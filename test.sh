#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p build
swiftc tests.swift Document.swift -o build/test
build/test
QA=1 ./build.sh
dir=$(mktemp -d)
export QA_TEMP=$dir/Editer-QA.md
printf '# Editer\n\n文本与 **Markdown** 实时预览。\n\n## 支持的功能\n\n- 代码高亮\n- 表格与列表\n\n```swift\nlet message = "Hello"\n```\n\n| 文件 | 模式 |\n| --- | --- |\n| .swift | 代码 |\n| .md | 预览 |\n\n<img src=x>\n' > "$QA_TEMP"
INK_QA=$PWD/build/markdown build/qa/Editer.app/Contents/MacOS/Editer main.swift Info.plist build.sh "$QA_TEMP"
grep -q '已验证 ✅' "$QA_TEMP"
INK_QA=$PWD/build/swift build/qa/Editer.app/Contents/MacOS/Editer Info.plist build.sh editor.js "${1:-$PWD/main.swift}"
./build.sh
