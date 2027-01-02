import SwiftUI
import UniformTypeIdentifiers
import CoreFoundation
import AVFoundation
import UIKit

@main
struct MoyuApp: App {
    var body: some Scene {
        WindowGroup { ReaderView() }
    }
}

struct DictionaryTerm: Identifiable {
    let id = UUID()
    let value: String
}

struct SystemDictionaryView: UIViewControllerRepresentable {
    let term: String

    func makeUIViewController(context: Context) -> UIReferenceLibraryViewController {
        UIReferenceLibraryViewController(term: term)
    }

    func updateUIViewController(_ controller: UIReferenceLibraryViewController, context: Context) {}
}

struct ReaderView: View {
    @State private var bookText = ""
    @State private var bookTitle = "示例阅读"
    @State private var showingImporter = false
    @State private var showingSettings = false
    @State private var showingSearch = false
    @State private var showingFavorites = false
    @State private var showEnglish = true
    @State private var fontSize: Double = 23
    @State private var statusMessage = ""
    @State private var searchText = ""
    @State private var currentParagraphIndex = 0
    @State private var pendingJumpIndex: Int? = nil
    @State private var favoriteTranslations: [String] = UserDefaults.standard.stringArray(forKey: "moyu.favorites") ?? []
    @State private var dictionaryInput = ""
    @State private var dictionaryTerm: DictionaryTerm?
    @State private var speech = AVSpeechSynthesizer()
    @AppStorage("moyu.readerTheme") private var themeRaw = "paper"

    private var paragraphs: [String] {
        bookText.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var progressKey: String { "moyu.progress." + bookTitle }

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

    // 离线常用表达库。先匹配较长表达，再处理同段落中的多个短表达。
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
        "早点休息。": "Get some rest.",
        "我想想办法。": "I'll think of something.",
        "这不是你的错。": "It's not your fault.",
        "我真的不知道。": "I really don't know.",
        "好久不见。": "Long time no see.",
        "你在忙什么？": "What are you up to?",
        "我有点累了。": "I'm a little tired.",
        "到时候再说吧。": "Let's talk about it then.",
        "我们走吧。": "Let's go.",
        "谢谢你。": "Thank you.",
        "我不这么认为。": "I don't think so.",
        "你确定吗？": "Are you sure?",
        "别着急。": "Take your time. / Don't rush.",
        "我尽力了。": "I did my best.",
        "没什么大不了的。": "It's no big deal.",
        "我不知道该怎么办。": "I don't know what to do.",
        "这听起来很有趣。": "That sounds interesting.",
        "我有件事想告诉你。": "There's something I want to tell you.",
        "你能帮我一下吗？": "Could you give me a hand?",
        "我需要一点时间。": "I need a little time.",
        "你在做什么？": "What are you doing?",
        "你怎么了？": "What's wrong?",
        "发生什么事了？": "What happened?",
        "你想干什么？": "What are you trying to do?",
        "你想去哪儿？": "Where do you want to go?",
        "你吃饭了吗？": "Have you eaten?",
        "吃过了吗？": "Have you eaten yet?",
        "我饿了。": "I'm hungry.",
        "我渴了。": "I'm thirsty.",
        "我困了。": "I'm sleepy.",
        "我累坏了。": "I'm exhausted.",
        "我受够了。": "I've had enough.",
        "我不在乎。": "I don't care.",
        "我不介意。": "I don't mind.",
        "我很抱歉。": "I'm really sorry.",
        "对不起。": "I'm sorry.",
        "不好意思。": "Excuse me. / Sorry.",
        "没事的。": "It's all right.",
        "没问题。": "No problem.",
        "当然可以。": "Of course.",
        "当然不行。": "Of course not.",
        "当然不是。": "Of course not.",
        "当然是。": "Of course.",
        "真的吗？": "Really?",
        "你认真的吗？": "Are you serious?",
        "开什么玩笑？": "Are you kidding?",
        "别开玩笑了。": "Stop kidding around.",
        "别这样。": "Don't be like that.",
        "别闹了。": "Cut it out.",
        "别说了。": "Stop talking.",
        "听我说。": "Listen to me.",
        "听着。": "Listen.",
        "看着我。": "Look at me.",
        "看起来不错。": "It looks good.",
        "我觉得也是。": "I think so, too.",
        "我觉得不行。": "I don't think that'll work.",
        "我不明白。": "I don't understand.",
        "我听不懂。": "I don't understand.",
        "我听到了。": "I heard you.",
        "我知道了。": "Got it.",
        "我记住了。": "I'll remember that.",
        "我忘了。": "I forgot.",
        "我差点忘了。": "I almost forgot.",
        "我马上就来。": "I'll be right there.",
        "我马上到。": "I'll be there soon.",
        "我快到了。": "I'm almost there.",
        "我到了。": "I'm here.",
        "我先走了。": "I'm heading off.",
        "我得走了。": "I have to go.",
        "回头见。": "See you later.",
        "明天见。": "See you tomorrow.",
        "改天再说。": "Let's talk another time.",
        "有空吗？": "Are you free?",
        "你有时间吗？": "Do you have time?",
        "你方便吗？": "Is this a good time?",
        "等一下。": "Wait a second.",
        "稍等一下。": "Just a moment.",
        "等我回来。": "Wait until I get back.",
        "快点。": "Hurry up.",
        "慢一点。": "Slow down.",
        "小心一点。": "Be careful.",
        "注意安全。": "Stay safe.",
        "跟我来。": "Follow me.",
        "坐下来。": "Sit down.",
        "起来吧。": "Get up.",
        "进来吧。": "Come in.",
        "出去吧。": "Go outside.",
        "随你便。": "Suit yourself.",
        "看情况吧。": "It depends.",
        "再看看吧。": "Let's wait and see.",
        "以后再说。": "We'll talk about it later.",
        "我再考虑一下。": "I'll think about it.",
        "让我想想。": "Let me think.",
        "我试试看。": "I'll give it a try.",
        "试试看。": "Give it a try.",
        "应该没事。": "It should be fine.",
        "应该可以。": "That should work.",
        "我相信你。": "I believe you.",
        "相信我。": "Trust me.",
        "你可以的。": "You can do it.",
        "我为你高兴。": "I'm happy for you.",
        "我替你难过。": "I feel sorry for you.",
        "真替你开心。": "I'm really happy for you.",
        "真是太好了。": "That's wonderful.",
        "太好了。": "Great!",
        "太糟糕了。": "That's terrible.",
        "真可惜。": "What a shame.",
        "真不敢相信。": "I can't believe it.",
        "我做不到。": "I can't do it.",
        "我能做到。": "I can do it.",
        "这很重要。": "This is important.",
        "这不重要。": "It doesn't matter.",
        "这有什么关系？": "What's the difference?",
        "这是什么意思？": "What does this mean?",
        "你什么意思？": "What do you mean?",
        "你在说什么？": "What are you talking about?",
        "你说什么？": "What did you say?",
        "再说一遍。": "Say that again.",
        "说实话。": "To be honest.",
        "老实说。": "Honestly.",
        "说来话长。": "It's a long story.",
        "事情不是这样的。": "That's not how it happened.",
        "不是你想的那样。": "It's not what you think.",
        "我没有那个意思。": "I didn't mean it that way.",
        "我不是故意的。": "I didn't mean to.",
        "我保证。": "I promise.",
        "答应我。": "Promise me.",
        "你放心。": "Don't worry.",
        "不用客气。": "You're welcome.",
        "不客气。": "You're welcome.",
        "辛苦了。": "Thanks for your hard work.",
        "麻烦你了。": "Sorry to trouble you.",
        "帮我个忙。": "Do me a favor.",
        "能不能帮我？": "Could you help me?",
        "你最好小心点。": "You'd better be careful.",
        "我不想谈这个。": "I don't want to talk about this.",
        "我们谈谈吧。": "Let's talk.",
        "我们以后再谈。": "Let's talk about it later.",
        "我有点事。": "I have something to take care of.",
        "我没时间。": "I don't have time.",
        "我现在没空。": "I'm busy right now.",
        "我在路上。": "I'm on my way.",
        "我正要找你。": "I was just looking for you.",
        "我正想跟你说。": "I was just about to tell you.",
        "你来得正好。": "You came just at the right time.",
        "真巧。": "What a coincidence.",
        "好巧啊。": "What a coincidence.",
        "随时都可以。": "Anytime.",
        "看你的了。": "It's up to you.",
        "由你决定。": "It's your decision.",
        "我无所谓。": "Either way is fine with me.",
        "都可以。": "Either is fine.",
        "没什么特别的。": "Nothing special.",
        "没什么事。": "Nothing's going on.",
        "没什么好说的。": "There's nothing to say.",
        "我不这么觉得。": "I don't think so.",
        "我同意。": "I agree.",
        "我不同意。": "I disagree.",
        "你说了算。": "You call the shots.",
        "别放在心上。": "Don't take it to heart.",
        "别介意。": "Don't mind it.",
        "别误会。": "Don't get me wrong.",
        "别忘了。": "Don't forget.",
        "记得吗？": "Do you remember?",
        "你还记得吗？": "Do you still remember?",
        "我想你了。": "I miss you.",
        "我很想你。": "I miss you a lot.",
        "我喜欢你。": "I like you.",
        "我爱你。": "I love you.",
        "我不喜欢这样。": "I don't like this.",
        "我很高兴。": "I'm glad.",
        "我很失望。": "I'm disappointed.",
        "我有点紧张。": "I'm a little nervous.",
        "我很担心。": "I'm worried.",
        "我放心了。": "What a relief.",
        "吓死我了。": "You scared me to death.",
        "你吓到我了。": "You scared me.",
        "我开车。": "I'll drive.",
        "我来处理。": "I'll take care of it.",
        "交给我吧。": "Leave it to me.",
        "我来想办法。": "I'll figure something out.",
        "我们该走了。": "We should get going.",
        "时间不早了。": "It's getting late.",
        "已经很晚了。": "It's already late.",
        "天快黑了。": "It's getting dark.",
        "下次吧。": "Maybe next time.",
        "下次再说。": "Let's talk next time.",
        "祝你好运。": "Good luck.",
        "玩得开心。": "Have fun.",
        "一路顺风。": "Have a safe trip.",
        "保重。": "Take care.",
        "晚安。": "Good night.",
        "早上好。": "Good morning.",
        "晚上好。": "Good evening.",
        "欢迎回来。": "Welcome back.",
        "恭喜你。": "Congratulations.",
        "生日快乐。": "Happy birthday.",
        "我懂你的意思。": "I know what you mean.",
        "我能理解。": "I can understand.",
        "我理解你的感受。": "I understand how you feel.",
        "这很正常。": "That's perfectly normal.",
        "这很难说。": "It's hard to say.",
        "谁知道呢？": "Who knows?",
        "谁在乎呢？": "Who cares?",
        "有什么不对吗？": "Is something wrong?",
        "你没事吧？": "Are you all right?",
        "需要我帮忙吗？": "Do you need my help?",
        "要不要一起去？": "Do you want to go together?",
        "你愿意吗？": "Would you be willing?",
        "你觉得呢？": "What do you think?",
        "你怎么看？": "What's your take?",
        "我再联系你。": "I'll get back to you.",
        "保持联系。": "Keep in touch.",
        "到家告诉我。": "Let me know when you get home.",
        "到了给我打电话。": "Call me when you arrive.",
        "我等你。": "I'll wait for you.",
        "别让我等太久。": "Don't keep me waiting too long.",
        "我不敢相信你。": "I can't believe you.",
        "这次算了。": "I'll let it slide this time.",
        "就这么定了。": "It's a deal.",
        "成交。": "Deal.",
        "一言为定。": "It's a promise.",
        "说定了。": "It's settled.",
        "没什么好担心的。": "There's nothing to worry about.",
        "一切都会好起来的。": "Everything will be all right.",
        "顺其自然吧。": "Let things take their course.",
        "事情会有办法的。": "We'll find a way.",
        "别放弃。": "Don't give up.",
        "再努力一下。": "Keep trying a little harder.",
        "我尽量。": "I'll try.",
        "我会努力的。": "I'll do my best.",
        "我做错了。": "I made a mistake.",
        "是我不好。": "It's my fault.",
        "怪我。": "It's on me.",
        "算了吧。": "Forget it.",
        "就这样吧。": "Let's leave it at that.",
        "随它去吧。": "Let it go.",
        "我不想再说了。": "I don't want to say any more.",
        "我们回家吧。": "Let's go home.",
        "我送你回去。": "I'll take you back.",
        "你先走吧。": "You go ahead.",
        "我跟你一起去。": "I'll go with you.",
        "我陪你。": "I'll stay with you.",
        "我在这里。": "I'm right here.",
        "我就在附近。": "I'm nearby.",
        "我找不到了。": "I can't find it.",
        "找到了。": "I found it.",
        "我来晚了。": "I'm late.",
        "抱歉让你久等了。": "Sorry to keep you waiting.",
        "让你久等了。": "Sorry to have kept you waiting.",
        "我马上处理。": "I'll handle it right away.",
        "这件事交给我。": "I'll take care of this.",
        "别碰我。": "Don't touch me.",
        "离我远点。": "Stay away from me.",
        "你冷静一点。": "Calm down.",
        "冷静点。": "Calm down.",
        "别生气。": "Don't be angry.",
        "我没有生气。": "I'm not angry.",
        "我只是想知道。": "I just want to know.",
        "我只是问问。": "I'm just asking.",
        "我随口一说。": "I was just saying.",
        "你想多了。": "You're overthinking it.",
        "别多想。": "Don't overthink it.",
        "我不确定。": "I'm not sure.",
        "应该是吧。": "I guess so.",
        "也许吧。": "Maybe.",
        "有可能。": "That's possible.",
        "不可能。": "No way.",
        "绝对不行。": "Absolutely not.",
        "当然没问题。": "Absolutely. No problem.",
        "我同样这么认为。": "I feel the same way.",
        "我也是。": "Me too.",
        "我也是这样。": "Same here.",
        "我也是这么觉得。": "That's how I feel, too.",
        "我不这么想。": "I don't see it that way.",
        "这倒也是。": "That's true.",
        "说得也是。": "You have a point.",
        "有道理。": "That makes sense.",
        "有点道理。": "That makes some sense.",
        "我明白你的意思。": "I understand what you mean.",
        "我知道你想说什么。": "I know what you're trying to say.",
        "别告诉我。": "Don't tell me.",
        "你不会是……吧？": "Don't tell me you're...?",
        "你最好别这样。": "You'd better not do that.",
        "你不用这样。": "You don't have to do that.",
        "不用了，谢谢。": "No, thank you.",
        "不用担心。": "There's no need to worry.",
        "没必要。": "There's no need.",
        "不至于吧。": "It's not that serious.",
        "这可说不准。": "You never know.",
        "到此为止。": "That's enough.",
        "够了。": "That's enough.",
        "我受不了了。": "I can't take it anymore.",
        "我真的受够了。": "I've really had enough.",
        "你真是的。": "Honestly, you...",
        "真拿你没办法。": "I just can't deal with you.",
        "你真让我头疼。": "You are such a headache.",
        "我拿你没办法。": "I don't know what to do with you.",
        "你真可爱。": "You're so cute.",
        "你真好。": "That's so kind of you.",
        "你真厉害。": "You're amazing.",
        "太谢谢你了。": "Thank you so much.",
        "多亏了你。": "Thanks to you.",
        "这都是因为你。": "This is all because of you.",
        "我欠你一个人情。": "I owe you one.",
        "改天请你吃饭。": "I'll treat you to a meal sometime."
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
                    Button { showingFavorites = true } label: {
                        Image(systemName: "star")
                    }
                    .accessibilityLabel("收藏的英文表达")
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
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.plainText], allowsMultipleSelection: false, onCompletion: importResult)
            .sheet(isPresented: $showingSettings) { settingsSheet }
            .sheet(isPresented: $showingSearch) { searchSheet }
            .sheet(isPresented: $showingFavorites) { favoritesSheet }
            .sheet(item: $dictionaryTerm) { term in SystemDictionaryView(term: term.value) }
            .onAppear(perform: loadSavedBook)
        }
        .navigationViewStyle(StackNavigationViewStyle())
    }

    private var readerContent: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                HStack {
                    Text("阅读进度").font(.caption).foregroundColor(secondaryTextColor)
                    Slider(
                        value: Binding(
                            get: { Double(currentParagraphIndex) },
                            set: { currentParagraphIndex = min(max(0, Int($0.rounded())), max(0, paragraphs.count - 1)) }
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
                        .font(.caption).foregroundColor(secondaryTextColor).monospacedDigit()
                }
                .padding(.horizontal, 18).padding(.vertical, 8).background(readerBackground)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 22) {
                        if !statusMessage.isEmpty {
                            Text(statusMessage).font(.footnote).foregroundColor(secondaryTextColor)
                        }
                        ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                            VStack(alignment: .leading, spacing: 7) {
                                Text(paragraph)
                                    .font(.system(size: fontSize, weight: .regular, design: .serif))
                                    .foregroundColor(readerTextColor)
                                    .textSelection(.enabled)

                                if showEnglish, let translation = translation(for: paragraph) {
                                    HStack(alignment: .top, spacing: 8) {
                                        Text(translation)
                                            .font(.system(size: max(14, fontSize - 5)))
                                            .foregroundColor(secondaryTextColor)
                                            .textSelection(.enabled)
                                        Spacer(minLength: 2)
                                        Button { speak(translation) } label: {
                                            Image(systemName: "speaker.wave.2").font(.footnote)
                                        }
                                        .accessibilityLabel("朗读英文")
                                        Button { toggleFavorite(translation) } label: {
                                            Image(systemName: favoriteTranslations.contains(translation) ? "star.fill" : "star")
                                                .font(.footnote)
                                        }
                                        .accessibilityLabel("收藏英文表达")
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(index)
                            .onAppear {
                                currentParagraphIndex = index
                                UserDefaults.standard.set(index, forKey: progressKey)
                            }
                            .contextMenu {
                                Button("查询英文词典") {
                                    dictionaryInput = ""
                                    dictionaryTerm = DictionaryTerm(value: firstEnglishWord(in: translation(for: paragraph) ?? paragraph))
                                }
                                if let translation = translation(for: paragraph) {
                                    Button(favoriteTranslations.contains(translation) ? "取消收藏表达" : "收藏英文表达") {
                                        toggleFavorite(translation)
                                    }
                                    Button("朗读英文") { speak(translation) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 22).padding(.top, 24).padding(.bottom, 48)
                }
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
        let punctuation = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        return text.components(separatedBy: punctuation).joined().lowercased()
    }

    private func translation(for paragraph: String) -> String? {
        let source = normalized(paragraph)
        let matches = phraseTranslations.keys
            .filter { source.contains(normalized($0)) }
            .sorted { normalized($0).count > normalized($1).count }
        guard !matches.isEmpty else { return nil }
        var used: Set<String> = []
        let results = matches.compactMap { phrase -> String? in
            guard let value = phraseTranslations[phrase], !used.contains(value) else { return nil }
            used.insert(value)
            return value
        }
        return results.joined(separator: "  ·  ")
    }

    private func speak(_ text: String) {
        speech.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        speech.speak(utterance)
    }

    private func toggleFavorite(_ phrase: String) {
        if favoriteTranslations.contains(phrase) {
            favoriteTranslations.removeAll { $0 == phrase }
        } else {
            favoriteTranslations.append(phrase)
        }
        UserDefaults.standard.set(favoriteTranslations, forKey: "moyu.favorites")
    }

    private func firstEnglishWord(in text: String) -> String {
        let word = text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).first.map(String.init) ?? text
        return word.isEmpty ? "hello" : word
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
                    Text(themeDescription).font(.footnote).foregroundColor(.secondary)
                }
                Section(header: Text("英文对照")) {
                    Toggle("显示已识别表达的英文", isOn: $showEnglish)
                    Text("当前使用离线常用表达库匹配。可识别一段文字中收录的常见表达；未收录内容不会被自动编造翻译。")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section(header: Text("阅读字号")) {
                    HStack {
                        Text("小")
                        Slider(value: $fontSize, in: 17...34, step: 1)
                        Text("大")
                    }
                    Text("字号：\(Int(fontSize))").foregroundColor(.secondary)
                }
                Section(header: Text("词典查询")) {
                    TextField("输入英文单词", text: $dictionaryInput)
                    Button("打开系统词典") {
                        let term = dictionaryInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !term.isEmpty { dictionaryTerm = DictionaryTerm(value: term) }
                    }
                    Text("使用 iOS 系统内置词典；是否显示释义取决于设备已下载的词典。")
                        .font(.footnote).foregroundColor(.secondary)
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
                    Text("输入人物、地名、关键词或句子进行搜索。").foregroundColor(.secondary)
                } else if searchResults.isEmpty {
                    Text("没有找到匹配内容。").foregroundColor(.secondary)
                } else {
                    ForEach(searchResults, id: \.index) { result in
                        Button {
                            currentParagraphIndex = result.index
                            pendingJumpIndex = result.index
                            showingSearch = false
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("第 \(result.index + 1) 段").font(.caption).foregroundColor(.secondary)
                                Text(result.text).foregroundColor(.primary).lineLimit(3)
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

    private var favoritesSheet: some View {
        NavigationView {
            List {
                if favoriteTranslations.isEmpty {
                    Text("还没有收藏的英文表达。阅读时点击英文旁边的星标即可收藏。")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(favoriteTranslations, id: \.self) { phrase in
                        HStack {
                            Text(phrase)
                            Spacer()
                            Button { speak(phrase) } label: { Image(systemName: "speaker.wave.2") }
                            Button { toggleFavorite(phrase) } label: { Image(systemName: "star.fill") }
                        }
                    }
                }
            }
            .navigationTitle("收藏表达")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showingFavorites = false }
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
        for name in ["GB18030", "GBK", "GB2312", "Big5", "Big5-HKSCS"] {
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
