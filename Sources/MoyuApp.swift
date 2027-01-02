import SwiftUI
import UniformTypeIdentifiers
import CoreFoundation

@main
struct MoyuApp: App {
    var body: some Scene {
        WindowGroup { ReaderView() }
    }
}

struct ReaderView: View {
    @State private var bookText = ""
    @State private var bookTitle = "示例阅读"
    @State private var showingImporter = false
    @State private var showingSettings = false
    @State private var showingSearch = false
    @State private var showEnglish = true
    @State private var fontSize: Double = 23
    @State private var statusMessage = ""
    @State private var searchText = ""
    @State private var currentParagraphIndex = 0
    @State private var pendingJumpIndex: Int? = nil
    @AppStorage("moyu.readerTheme") private var themeRaw = "paper"

    private var paragraphs: [String] {
        bookText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var progressKey: String {
        "moyu.progress." + bookTitle
    }

    private var readerBackground: Color {
        switch themeRaw {
        case "eye": return Color(red: 0.94, green: 0.91, blue: 0.82)
        case "night": return Color(red: 0.09, green: 0.10, blue: 0.12)
        default: return Color(UIColor.systemBackground)
        }
    }

    private var readerTextColor: Color {
        themeRaw == "night" ? Color(red: 0.84, green: 0.84, blue: 0.80) :
            (themeRaw == "eye" ? Color(red: 0.24, green: 0.22, blue: 0.18) : Color.primary)
    }

    private var secondaryTextColor: Color {
        themeRaw == "night" ? Color(red: 0.62, green: 0.65, blue: 0.67) :
            (themeRaw == "eye" ? Color(red: 0.42, green: 0.39, blue: 0.32) : Color.secondary)
    }

    private let sampleText = """
    她抬起头，看着窗外的雨。

    你怎么这么晚才回来？

    我只是有点累，想一个人待一会儿。

    你在想什么？

    没关系，慢慢来。
    """

    // 离线常用表达库：只显示已收录的表达，不会擅自翻译整段小说。
    private let phraseTranslations: [String: String] = [
        "你怎么这么晚才回来？": "Why did you come back so late?",
        "我只是有点累，想一个人待一会儿。": "I'm just a little tired. I want to be alone for a while.",
        "你在想什么？": "What are you thinking about?",
        "没关系，慢慢来。": "It's okay. Take your time.",
        "我知道你很担心。": "I know you're worried.",
        "别想太多了。": "Don't overthink it.",
        "你去哪儿了？": "Where have you been?",
        "你还好吗？": "Are you okay?",
        "我没事。": "I'm fine.",
        "真的没关系。": "It's really okay.",
        "我不太确定。": "I'm not quite sure.",
        "我也是这么想的。": "That's what I think, too.",
        "你说得对。": "You're right.",
        "我明白了。": "I see.",
        "等我一下。": "Wait for me a moment.",
        "我马上回来。": "I'll be right back.",
        "随便你。": "It's up to you.",
        "听起来不错。": "That sounds good.",
        "我开玩笑的。": "I'm just kidding.",
        "你别担心。": "Don't worry.",
        "早点休息。": "Get some rest early.",
        "我想想办法。": "I'll think of something.",
        "这不是你的错。": "It's not your fault.",
        "我真的不知道。": "I really don't know.",
        "好久不见。": "Long time no see.",
        "你在忙什么？": "What are you busy with?",
        "我有点累了。": "I'm a little tired.",
        "到时候再说吧。": "Let's talk about it then.",
        "我们走吧。": "Let's go.",
        "谢谢你。": "Thank you."
    ]

    private var searchResults: [(index: Int, text: String)] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        return paragraphs.enumerated().compactMap { index, paragraph in
            paragraph.localizedCaseInsensitiveContains(query) ? (index, paragraph) : nil
        }
    }

    var body: some View {
        NavigationView {
            Group {
                if paragraphs.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "book").font(.largeTitle).foregroundColor(.secondary)
                        Text("还没有小说").font(.headline)
                        Text("点击右上角的文件夹，选择 TXT 小说。")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(readerBackground)
                } else {
                    readerContent
                }
            }
            .background(readerBackground)
            .navigationTitle(bookTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showingSettings = true } label: {
                        Image(systemName: "textformat.size")
                    }
                    .accessibilityLabel("阅读设置")
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { showingSearch = true } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .accessibilityLabel("搜索小说")
                    Button { showingImporter = true } label: {
                        Image(systemName: "folder")
                    }
                    .accessibilityLabel("导入小说")
                }
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.plainText],
                allowsMultipleSelection: false,
                onCompletion: importResult
            )
            .sheet(isPresented: $showingSettings) { settingsSheet }
            .sheet(isPresented: $showingSearch) { searchSheet }
            .onAppear(perform: loadSavedBook)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var readerContent: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                HStack {
                    Text("阅读进度")
                        .font(.caption)
                        .foregroundColor(secondaryTextColor)
                    Slider(
                        value: Binding(
                            get: { Double(currentParagraphIndex) },
                            set: { currentParagraphIndex = min(max(0, Int($0.rounded()), 0), max(0, paragraphs.count - 1)) }
                        ),
                        in: 0...Double(max(1, paragraphs.count - 1)),
                        onEditingChanged: { editing in
                            if !editing {
                                pendingJumpIndex = currentParagraphIndex
                                UserDefaults.standard.set(currentParagraphIndex, forKey: progressKey)
                            }
                        }
                    )
                    Text("\(Int((Double(currentParagraphIndex + 1) / Double(max(1, paragraphs.count))) * 100))%")
                        .font(.caption)
                        .foregroundColor(secondaryTextColor)
                        .monospacedDigit()
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(readerBackground)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        if !statusMessage.isEmpty {
                            Text(statusMessage)
                                .font(.footnote)
                                .foregroundColor(secondaryTextColor)
                        }
                        ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                            VStack(alignment: .leading, spacing: 7) {
                                Text(paragraph)
                                    .font(.system(size: fontSize, weight: .regular, design: .serif))
                                    .foregroundColor(readerTextColor)
                                    .textSelection(.enabled)

                                if showEnglish, let translation = translation(for: paragraph) {
                                    Text(translation)
                                        .font(.system(size: max(14, fontSize - 5)))
                                        .foregroundColor(secondaryTextColor)
                                        .textSelection(.enabled)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(index)
                            .onAppear {
                                currentParagraphIndex = index
                                UserDefaults.standard.set(index, forKey: progressKey)
                            }
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 24)
                    .padding(.bottom, 48)
                }
                .coordinateSpace(name: "readerScroll")
            }
            .background(readerBackground)
            .onChange(of: currentParagraphIndex) { index in
                UserDefaults.standard.set(index, forKey: progressKey)
            }
            .onChange(of: pendingJumpIndex) { index in
                if let target = index {
                    withAnimation { proxy.scrollTo(target, anchor: .top) }
                    pendingJumpIndex = nil
                }
            }
        }
    }

    private func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "　", with: "")
    }

    private func translation(for paragraph: String) -> String? {
        let key = normalized(paragraph)
        if let exact = phraseTranslations[key] { return exact }
        return phraseTranslations.first { normalized($0.key) == key }?.value
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("阅读主题")) {
                    Picker("显示模式", selection: $themeRaw) {
                        Text("默认").tag("paper")
                        Text("护眼").tag("eye")
                        Text("深夜").tag("night")
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    Text(themeDescription)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Section(header: Text("英文对照")) {
                    Toggle("显示已收录表达的英文", isOn: $showEnglish)
                    Text("目前使用内置常用表达库离线匹配。未收录的句子只显示中文，不会自动生成未经核实的译文；后续可继续扩充表达库。")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
                Section(header: Text("阅读字号")) {
                    HStack {
                        Text("小")
                        Slider(value: $fontSize, in: 17...34, step: 1)
                        Text("大")
                    }
                    Text("字号：\(Int(fontSize))")
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("阅读设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showingSettings = false }
                }
            }
        }
    }

    private var themeDescription: String {
        switch themeRaw {
        case "eye": return "米黄色暖色背景，适合日常长时间阅读。"
        case "night": return "深色背景与柔和文字，适合夜间阅读。"
        default: return "跟随系统外观显示。"
        }
    }

    private var searchSheet: some View {
        NavigationView {
            List {
                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("输入人物、地名、关键词或句子进行搜索。")
                        .foregroundColor(.secondary)
                } else if searchResults.isEmpty {
                    Text("没有找到匹配内容。")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(searchResults, id: \.index) { result in
                        Button {
                            currentParagraphIndex = result.index
                            pendingJumpIndex = result.index
                            showingSearch = false
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("第 \(result.index + 1) 段")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(result.text)
                                    .foregroundColor(.primary)
                                    .lineLimit(3)
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "搜索小说内容")
            .navigationTitle("搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showingSearch = false }
                }
            }
        }
    }

    private func importResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let canRead = url.startAccessingSecurityScopedResource()
            defer { if canRead { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                guard let text = decodeText(data) else {
                    statusMessage = "无法识别这个 TXT 文件的编码，请尝试另存为 UTF-8。"
                    return
                }
                bookText = text
                bookTitle = url.deletingPathExtension().lastPathComponent
                currentParagraphIndex = 0
                saveBook(text, title: bookTitle)
                UserDefaults.standard.set(0, forKey: progressKey)
                statusMessage = "已导入并保存"
            } catch {
                statusMessage = "导入失败：\(error.localizedDescription)"
            }
        case .failure(let error):
            statusMessage = "导入失败：\(error.localizedDescription)"
        }
    }

    private func decodeText(_ data: Data) -> String? {
        let encodings: [String.Encoding] = [
            .utf8, .utf16, .utf16LittleEndian, .utf16BigEndian,
            .utf32, .utf32LittleEndian, .utf32BigEndian
        ]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding) {
                return text.replacingOccurrences(of: "\u{FEFF}", with: "")
            }
        }

        let charsetNames = ["GB18030", "GBK", "GB2312", "Big5", "Big5-HKSCS"]
        for name in charsetNames {
            let cfEncoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
            if cfEncoding != kCFStringEncodingInvalidId {
                let nsEncoding = CFStringConvertEncodingToNSStringEncoding(cfEncoding)
                if let text = String(data: data, encoding: String.Encoding(rawValue: nsEncoding)) {
                    return text.replacingOccurrences(of: "\u{FEFF}", with: "")
                }
            }
        }
        return nil
    }

    private func saveBook(_ text: String, title: String) {
        UserDefaults.standard.set(text, forKey: "moyu.savedBookText")
        UserDefaults.standard.set(title, forKey: "moyu.savedBookTitle")
    }

    private func loadSavedBook() {
        if let saved = UserDefaults.standard.string(forKey: "moyu.savedBookText"), !saved.isEmpty {
            bookText = saved
            bookTitle = UserDefaults.standard.string(forKey: "moyu.savedBookTitle") ?? "我的小说"
            currentParagraphIndex = min(
                UserDefaults.standard.integer(forKey: "moyu.progress." + bookTitle),
                max(0, paragraphs.count - 1)
            )
            pendingJumpIndex = currentParagraphIndex
        } else {
            bookText = sampleText
            currentParagraphIndex = 0
        }
    }
}
