import AppKit
import WebKit
import UniformTypeIdentifiers

class EditorWeb: WKWebView {
    var receive: (([URL])->Void)?
    func files(_ info: NSDraggingInfo) -> [URL] {
        info.draggingPasteboard.readObjects(forClasses:[NSURL.self],options:[.urlReadingFileURLsOnly:true]) as? [URL] ?? []
    }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        files(sender).isEmpty ? super.draggingEntered(sender) : .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        files(sender).isEmpty ? super.draggingUpdated(sender) : .copy
    }
    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !files(sender).isEmpty || super.prepareForDragOperation(sender)
    }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = files(sender)
        if urls.isEmpty { return super.performDragOperation(sender) }
        receive?(urls)
        return true
    }
}

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate, WKScriptMessageHandler {
    var window: NSWindow!
    var web: EditorWeb!
    var documents = [String:Document]()
    var active = ""
    var pending = [URL]()
    var ready = false, busy = false, closing = false
    #if QA
    var qa = ProcessInfo.processInfo.environment["INK_QA"] != nil

    #endif
    func applicationDidFinishLaunching(_ notification: Notification) {
        makeMenu()
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.add(self,name:"ink")
        web = EditorWeb(frame:NSRect(x:0,y:0,width:1168,height:726),configuration:config)
        web.receive = { [weak self] in self?.open($0) }
        web.registerForDraggedTypes([.fileURL,.string])
        window = NSWindow(contentRect:web.frame,styleMask:[.titled,.closable,.miniaturizable,.resizable],backing:.buffered,defer:false)
        window.appearance = NSAppearance(named:.darkAqua)
        window.backgroundColor = NSColor(srgbRed:26/255,green:27/255,blue:29/255,alpha:1)
        web.underPageBackgroundColor = window.backgroundColor
        window.contentView = web
        window.minSize = NSSize(width:540,height:320)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("EditerMain")
        show()
        let file = Bundle.main.url(forResource:"index",withExtension:"html")!
        web.loadFileURL(file,allowingReadAccessTo:file.deletingLastPathComponent())
        #if QA
        if qa {
            pending += CommandLine.arguments.dropFirst().map { URL(fileURLWithPath:$0) }
            DispatchQueue.main.asyncAfter(deadline:.now()+3) { self.test() }
        }
        #endif
    }

    func show(){
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(web)
        NSApp.activate(ignoringOtherApps:true)
    }
    func application(_ application:NSApplication,open urls:[URL]) { open(urls) }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if !flag { if documents.isEmpty && ready { newFile() }; show() }
        return true
    }
    func command(_ op:String,_ args:[String:Any]=[:]) {
        web.callAsyncJavaScript("window.command(op,args)",arguments:["op":op,"args":args],in:nil,in:.page){ result in
            if case let .failure(error) = result { NSLog("%@",error.localizedDescription) }
        }
    }
    func warn(_ message:String){
        #if QA
        if qa { print("ERROR",message);exit(4) }
        #endif
        let alert = NSAlert()
        alert.messageText = "Editer"
        alert.informativeText = message
        alert.runModal()
    }
    func open(_ urls:[URL]){
        guard ready else { pending += urls;return }
        show()
        for url in urls {
            let path = url.standardizedFileURL.resolvingSymlinksInPath()
            if let existing = documents.values.first(where:{$0.url == path}) { command("activate",["id":existing.id]);continue }
            do {
                let doc = try Document(file:path)
                if documents.count == 1, let blank = documents.values.first,blank.url == nil,!blank.dirty { remove(blank.id) }
                add(doc)
            } catch { warn(url.lastPathComponent+"\n"+error.localizedDescription) }
        }
        if documents.isEmpty { newFile() }
    }
    func newFile(){
        let names = Set(documents.values.map(\.title))
        add(Document(Document.nextTitle(avoiding: names)))
        show()
    }
    func add(_ doc:Document){
        documents[doc.id] = doc
        documents[doc.id]?.text = ""
        active = doc.id
        command("add",["id":doc.id,"name":doc.title,"path":doc.url?.path ?? "","text":doc.text])
        title()
    }
    func title(){
        window.title = (documents[active]?.title ?? "")+" — Editer"
        window.isDocumentEdited = documents[active]?.dirty ?? false
    }
    func userContentController(_ controller:WKUserContentController,didReceive message:WKScriptMessage){
        guard message.frameInfo.isMainFrame,let data = message.body as? [String:Any],let op = data["op"] as? String else {return}
        let id = data["id"] as? String ?? ""
        switch op {
        case "ready": ready = true;open(pending);pending.removeAll()
        case "active": active = id;title()
        case "state": documents[id]?.dirty = data["dirty"] as? Bool ?? true;title()
        case "close": closeTab(id)
        case "new": newFile()
        case "open": choose()
        case "error": warn(data["message"] as? String ?? "编辑器初始化失败")
        default: break
        }
    }
    func choose(){
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        if panel.runModal() == .OK { open(panel.urls) }
    }
    func save(_ id:String,as copy:Bool=false,then:@escaping (Bool)->Void = {_ in}){
        guard var doc = documents[id],!busy else {then(false);return}
        var target = doc.url
        if copy || target == nil {
            let panel = NSSavePanel()
            if doc.url == nil, let markdown = UTType(filenameExtension:"md") {
                panel.allowedContentTypes = [markdown]
                panel.allowsOtherFileTypes = true
                panel.isExtensionHidden = false
            }
            panel.nameFieldStringValue = doc.title
            panel.directoryURL = doc.url?.deletingLastPathComponent()
            guard panel.runModal() == .OK else {then(false);return}
            target = panel.url?.standardizedFileURL.resolvingSymlinksInPath()
        }
        guard let url = target else {then(false);return}
        if documents.values.contains(where:{$0.id != id && $0.url == url}) {warn("该文件已在另一个标签打开。");then(false);return}
        busy = true
        web.callAsyncJavaScript("return window.contents(id)",arguments:["id":id],in:nil,in:.page){ result in
            self.busy = false
            do {
                guard let dict = try result.get() as? [String:Any],let text = dict["text"] as? String,let version = dict["version"] as? Int else {throw FileIssue("读取编辑内容失败")}
                try doc.save(text,to:url)
                doc.dirty = false
                self.documents[id] = doc
                self.command("saved",["id":id,"path":url.path,"name":doc.title,"version":version])
                self.title()
                then(true)
            } catch { self.warn(error.localizedDescription);then(false) }
        }
    }
    func confirm(_ id:String,_ done:@escaping (Bool)->Void){
        guard let doc = documents[id],doc.dirty else {done(true);return}
        let alert = NSAlert()
        alert.messageText = "保存对「\(doc.title)」的更改？"
        alert.informativeText = doc.url?.path ?? "不保存将丢失本次编辑。"
        alert.addButton(withTitle:"保存")
        alert.addButton(withTitle:"取消").keyEquivalent = "\u{1b}"
        alert.addButton(withTitle:"不保存")
        switch alert.runModal(){
        case .alertFirstButtonReturn: save(id,then:done)
        case .alertThirdButtonReturn: done(true)
        default: done(false)
        }
    }
    func remove(_ id:String){
        documents.removeValue(forKey:id)
        command("remove",["id":id])
    }
    func closeTab(_ id:String){
        guard !busy,!closing else{return}
        confirm(id){ ok in
            if ok {self.remove(id);if self.documents.isEmpty { self.window.close() }}
        }
    }
    func finish(_ quit:Bool){
        closing = true
        var ids = Array(documents.keys)
        func next(_ ok:Bool){
            if ok,let id = ids.popLast(){confirm(id,next);return}
            closing = false
            if quit {NSApp.reply(toApplicationShouldTerminate:ok)}
            else if ok {for id in Array(documents.keys){remove(id)};window.close()}
        }
        next(true)
    }
    func windowShouldClose(_ sender:NSWindow)->Bool{
        if !busy && !closing {finish(false)}
        return false
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply{
        if busy || closing {return .terminateCancel}
        guard documents.values.contains(where:{$0.dirty}) else {return .terminateNow}
        DispatchQueue.main.async {self.finish(true)}
        return .terminateLater
    }
    func makeMenu(){
        let bar = NSMenu()
        NSApp.mainMenu = bar
        func menu(_ name:String,_ items:[(String,String,String)]){
            let m = NSMenu(title:name)
            bar.addItem(withTitle:name,action:nil,keyEquivalent:"").submenu = m
            for (label,key,action) in items{
                if label.isEmpty {m.addItem(.separator());continue}
                let native = action.hasSuffix(":")
                let item = m.addItem(withTitle:label,action:native ? NSSelectorFromString(action) : #selector(self.performMenu(_:)),keyEquivalent:key.replacingOccurrences(of:"^",with:""))
                if key.hasPrefix("^"){item.keyEquivalentModifierMask = [.command,.shift]}
                if !native {item.target = self;item.representedObject = action}
            }
        }
        menu("Editer",[("关于 Editer","","about"),("MIT 开源协议","","mit"),("第三方许可","","licenses"),("隐藏 Editer","h","hide:"),("退出 Editer","q","terminate:")])
        menu("文件",[("新建","n","new"),("打开…","o","open"),("保存","s","save"),("另存为…","^s","copy"),("在访达中显示","","reveal"),("关闭标签","w","close"),("关闭窗口","^w","performClose:")])
        menu("编辑",[("撤销","z","undo"),("重做","^z","redo"),("","",""),("剪切","x","cut:"),("复制","c","copy:"),("粘贴","v","paste:"),("全选","a","selectAll:"),("","",""),("查找","f","actions.find"),("替换","^f","editor.action.startFindReplaceAction"),("跳转到行","g","editor.action.gotoLine"),("切换行注释","/","editor.action.commentLine")])
        menu("显示",[("Markdown 预览","^v","preview"),("自动换行","^l","wrap"),("放大","=","larger"),("缩小","-","smaller"),("实际大小","0","reset"),("上一个标签","^[","prev"),("下一个标签","^]","next"),("主窗口","1","show"),("最小化","m","performMiniaturize:")])
    }
    @objc func performMenu(_ item:NSMenuItem){
        guard let op = item.representedObject as? String,ready,!closing else{return}
        switch op {
        case "new":newFile()
        case "open":choose()
        case "save","copy":save(active,as:op=="copy")
        case "close":closeTab(active)
        case "show":_ = applicationShouldHandleReopen(NSApp,hasVisibleWindows:false)
        case "about":
            let credits = NSMutableAttributedString(string:"")
            for (title,link) in [("官网","https://yohal.cn/software/editer"),("GitHub","https://github.com/yohalchen/Editer"),("MIT License","https://github.com/yohalchen/Editer/blob/main/LICENSE")] {
                if credits.length > 0 { credits.append(NSAttributedString(string:"  ·  ")) }
                credits.append(NSAttributedString(string:title,attributes:[.link:URL(string:link)!]))
            }
            NSApp.orderFrontStandardAboutPanel(options:[.credits:credits])
        case "mit","licenses":
            guard let url = Bundle.main.url(forResource:op == "mit" ? "LICENSE":"Notices",withExtension:"txt"),
                  let content = try? String(contentsOf:url,encoding:.utf8) else { warn("无法读取许可文件");return }
            let panel = NSAlert()
            panel.messageText = op == "mit" ? "Editer · MIT License" : "第三方许可"
            let scroll = NSScrollView(frame:NSRect(x:0,y:0,width:520,height:320))
            scroll.hasVerticalScroller = true
            let view = NSTextView(frame:scroll.contentView.bounds)
            view.isEditable = false
            view.textContainerInset = NSSize(width:10,height:8)
            view.font = NSFont.systemFont(ofSize:13)
            view.string = content
            scroll.documentView = view
            panel.accessoryView = scroll
            panel.addButton(withTitle:"关闭")
            panel.runModal()
        case "reveal":if let url = documents[active]?.url{NSWorkspace.shared.activateFileViewerSelecting([url])}
        default:command(op)
        }
    }
    #if QA
    func test(){
        web.callAsyncJavaScript("return await runChecks()",arguments:[:],in:nil,in:.page){ result in
            switch result {
            case .failure(let error):print((error as NSError).userInfo);exit(1)
            case .success(let count):print("Passed language count",count)
            }
            if self.documents[self.active]?.title == "Editer-QA.md" {
                #if QA
                guard self.documents[self.active]?.url?.path == ProcessInfo.processInfo.environment["QA_TEMP"] else {exit(2)}
                self.save(self.active){ok in
                    guard ok else {exit(3)}
                    DispatchQueue.main.asyncAfter(deadline:.now()+0.5){self.snapshot()}
                }
                #endif
            } else {self.snapshot()}
        }
    }
    func snapshot(){
        web.evaluateJavaScript("JSON.stringify(inspectEditor())"){ value,error in
            print("QA",value ?? "-",error as Any)
            let bounds = self.web.bounds
            self.web.takeSnapshot(with:nil){image,_ in
                if let data = image?.tiffRepresentation,let png = NSBitmapImageRep(data:data)?.representation(using:.png,properties:[:]) {
                    try? png.write(to:URL(fileURLWithPath:ProcessInfo.processInfo.environment["INK_QA"]!+".png"))
                }
                print(bounds)
                exit(error == nil ? 0:1)
            }
        }
    }
    #endif
}
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
