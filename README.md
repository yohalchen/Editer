# Editer

适用于 Apple Silicon Mac 的本地文本、代码与 Markdown 编辑器。用多标签查看源码，写 Markdown 时可以并排预览排版和代码块。编辑和预览无需登录或联网。

[下载 macOS 版](https://github.com/yohalchen/Editer/releases/latest) · [官网](https://yohal.cn/software/editer) · [MIT License](LICENSE)

![Editer 的 Markdown 编辑与实时预览](docs/preview.webp)

## 安装

需要 macOS 14 或更高版本和 Apple Silicon。下载 Release 中的 `Editer-1.0.2-arm64.zip`，解压后把 Editer 拖入「应用程序」。本版使用 YOHAL Local Code Signing 自签名证书，未使用 Apple Developer ID，未经 Apple 公证。macOS 可能阻止首次启动。请先核对来源和校验值，或从源码构建。

将 ZIP 和同名的 .sha256 文件放在同一目录，在该目录运行以下命令。

```sh
shasum -a 256 -c Editer-1.0.2-arm64.zip.sha256
```

安装不会批量更改系统的默认文件关联。可以在 Finder 中选中文件，通过「显示简介 → 打开方式」选择 Editer。

## 使用

- 点击「＋」新建 Markdown 文档，点击「打开文件」选择本地文件。可同时打开多个文件。
- 支持 74 种语法高亮。扩展名映射见 [formats.json](formats.json)，也可从路径栏右侧的菜单手动选择语言。
- 文档保存时会检查磁盘上的内容是否已变化。发生冲突时请另存为新文件。
- 单文件上限 16 MiB。支持 UTF-8 和带 BOM 的 UTF-16。二进制、混合换行文件会被拒绝。超过 150 万个 UTF-16 代码单元的文件默认以纯文本显示。
- Markdown 预览过滤图片、脚本和外部链接。字体优先使用本机的 JetBrains Mono，未安装时使用 Menlo。

| 操作 | 快捷键 |
| --- | --- |
| 新建 / 打开 | ⌘N / ⌘O |
| 保存 / 另存为 | ⌘S / ⇧⌘S |
| 查找 / 替换 | ⌘F / ⇧⌘F |
| Markdown 分栏预览 | ⇧⌘V |
| 自动换行 | ⇧⌘L |
| 恢复主窗口 | ⌘1 |

## 构建与测试

官方构建固定使用 `cn.yohal.Editer` 和 `signing.sh` 中指定的证书指纹。签名身份缺失、已安装版本身份不一致或验证失败时会终止构建。仓库不提供私钥。若要自行构建，请在自己的分支为应用选用独立的 Bundle ID、应用名与签名身份，并相应调整 Info.plist、signing.sh 与 build.sh，避免覆盖官方安装。

在 Apple Silicon Mac 上安装 Xcode 命令行工具、Node.js 22 或更新版本和 npm。首次安装依赖需要网络。测试会启动独立的应用窗口，需要图形登录会话。

```sh
npm ci --ignore-scripts
npm test
npm run build
open build/Editer.app
```

AppKit 管理窗口、菜单和文件读写。WKWebView 加载本地打包的 Monaco、Shiki 和 Markdown 渲染组件。测试覆盖编码与换行、冲突检测、语法加载、编辑撤销及预览。

## 许可

Copyright (c) 2026 YOHAL

项目采用 [MIT License](LICENSE)。第三方组件保留各自的许可，详见 [第三方声明](THIRD_PARTY.md) 和应用菜单中的「第三方许可」。
