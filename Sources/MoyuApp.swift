import SwiftUI
import UniformTypeIdentifiers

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
    @State private var statusMessage = "导入 TXT 小说，开始阅读"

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
        NavigationStack {
            Group {
                if paragraphs.isEmpty {
                    ContentUnavailableView("还没有小说", systemImage: "book", description: Text("点击右上角的导入按钮，选择 TXT 小说文件。"))
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(paragraph)
                                        .font(.system(size: fontSize, weight: .regular, design: .serif))
                                        .foregroundStyle(.primary)
                                        .textSelection(.enabled)

                                    if showEnglish, let translation = phraseTranslations[paragraph] {
                                        Text(translation)
                                            .font(.system(size: max(15, fontSize - 4)))
                                            .foregroundStyle(.secondary)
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
                ToolbarItem(placement: .topBarLeading) {
                    Button { showingSettings = true } label: {
                        Image(systemName: "textformat.size")
                    }
                    .accessibilityLabel("阅读设置")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showingImporter = true } label: {
                        Image(systemName: "folder")
                    }
                    .accessibilityLabel("导入小说")
                }
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.plainText, .text],
                allowsMultipleSelection: false,
                onCompletion: importResult
            )
            .sheet(isPresented: $showingSettings) {
                settingsSheet
                    .presentationDetents([.medium])
            }
            .onAppear(perform: loadSavedBook)
        }
    }

    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("英文对照") {
                    Toggle("显示已收录表达的英文", isOn: $showEnglish)
                    Text("当前版本先提供常用表达示例。尚未收录的句子会保留中文原文，不会显示未经核实的译文。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("阅读字号") {
                    HStack {
                        Text("小")
                        Slider(value: $fontSize, in: 17...34, step: 1)
                        Text("大")
                    }
                    Text("字号：\(Int(fontSize))")
                        .foregroundStyle(.secondary)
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
                guard let text = String(data: data, encoding: .utf8)
                    ?? String(data: data, encoding: .utf16)
                    ?? String(data: data, encoding: .gb18030) else {
                    statusMessage = "文件编码暂不支持，请尝试 UTF-8 格式 TXT"
                    return
                }
                bookText = text
                bookTitle = url.deletingPathExtension().lastPathComponent
                saveBook(text, title: bookTitle)
                statusMessage = "已导入：\(bookTitle)"
            } catch {
                statusMessage = "导入失败：\(error.localizedDescription)"
            }
        case .failure(let error):
            statusMessage = "导入失败：\(error.localizedDescription)"
        }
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
