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
    @State private var showEnglish = true
    @State private var fontSize: Double = 23
    @State private var statusMessage = ""

    private var paragraphs: [String] {
        bookText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private let sampleText = """
    她抬起头，看着窗外的雨。

    你怎么这么晚才回来？

    我只是有点累，想一个人待一会儿。
    """

    private let phraseTranslations: [String: String] = [
        "你怎么这么晚才回来？": "Why did you come back so late?",
        "我只是有点累，想一个人待一会儿。": "I'm just a little tired. I want to be alone for a while.",
        "你在想什么？": "What are you thinking about?",
        "没关系，慢慢来。": "It's okay. Take your time.",
        "我知道你很担心。": "I know you're worried.",
        "别想太多了。": "Don't overthink it."
    ]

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
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            if !statusMessage.isEmpty {
                                Text(statusMessage)
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                            }
                            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(paragraph)
                                        .font(.system(size: fontSize, weight: .regular, design: .serif))
                                        .foregroundColor(.primary)
                                        .textSelection(.enabled)

                                    if showEnglish, let translation = phraseTranslations[paragraph] {
                                        Text(translation)
                                            .font(.system(size: max(15, fontSize - 4)))
                                            .foregroundColor(.secondary)
                                            .textSelection(.enabled)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.horizontal, 22)
                        .padding(.top, 24)
                        .padding(.bottom, 48)
                    }
                }
            }
            .navigationTitle(bookTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showingSettings = true } label: {
                        Image(systemName: "textformat.size")
                    }
                    .accessibilityLabel("阅读设置")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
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
            .sheet(isPresented: $showingSettings) {
                settingsSheet
            }
            .onAppear(perform: loadSavedBook)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("英文对照")) {
                    Toggle("显示已收录表达的英文", isOn: $showEnglish)
                    Text("当前版本先提供常用表达示例。尚未收录的句子会保留中文原文，不会显示未经核实的译文。")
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
                saveBook(text, title: bookTitle)
                statusMessage = "已导入并保存"
            } catch {
                statusMessage = "导入失败：\(error.localizedDescription)"
            }
        case .failure(let error):
            statusMessage = "导入失败：\(error.localizedDescription)"
        }
    }

    private func decodeText(_ data: Data) -> String? {
        // Prefer Unicode encodings, then common Chinese Windows encodings.
        let encodings: [String.Encoding] = [
            .utf8, .utf16, .utf16LittleEndian, .utf16BigEndian,
            .utf32, .utf32LittleEndian, .utf32BigEndian
        ]
        for encoding in encodings {
            if let text = String(data: data, encoding: encoding) {
                return text.replacingOccurrences(of: "\\u{FEFF}", with: "")
            }
        }

        // Many downloaded Chinese TXT novels use GB18030/GBK/GB2312 or Big5.
        let charsetNames = ["GB18030", "GBK", "GB2312", "Big5", "Big5-HKSCS"]
        for name in charsetNames {
            let cfEncoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
            if cfEncoding != kCFStringEncodingInvalidId {
                let nsEncoding = CFStringConvertEncodingToNSStringEncoding(cfEncoding)
                if let text = String(data: data, encoding: String.Encoding(rawValue: nsEncoding)) {
                    return text.replacingOccurrences(of: "\\u{FEFF}", with: "")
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
        } else {
            bookText = sampleText
        }
    }
}
