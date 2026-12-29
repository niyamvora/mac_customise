// The practice widget of every theme: pick a deck of your words, match them, see what moved, and on to the next set.
// It does what the Play page of dashboard.datahashira.com does, and saves into the same account.
// Compiled together with desk.swift and a theme's src/widgets.swift, which gives it a `PracticeLook`.
// Nothing is sent before you press "Sign in". After that only your finished games are, to mcp.datahashira.com, and your decks come from there: when the
// widgets start, after a game, and when the pointer comes to a widget that is more than five minutes behind. It never looks by itself.
import AuthenticationServices
import AVFoundation
import CryptoKit
import SwiftUI

// MARK: what the server says
struct Word: Codable, Equatable {
    let item_key, written, meaning: String
    /// Two that can't share a board, because either answer would look right for the other: `clash` in packages/shared/src/words.ts of the server.
    func clashes(_ other: Word) -> Bool {
        func plain(_ s: String) -> String { s.precomposedStringWithCanonicalMapping.lowercased().replacingOccurrences(of: #"[^\p{L}\p{M}\p{N}]+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces) }
        func senses(_ w: Word) -> Set<String> { Set(w.meaning.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression).components(separatedBy: CharacterSet(charactersIn: "/,;")).map(plain)).subtracting([""]) }
        return plain(written) == plain(other.written) || !senses(self).isDisjoint(with: senses(other))
    }
}
/// `rounds` is all of its words, dealt into boards of up to five. `next_at` says when a deck with nothing to play has its next word, in milliseconds.
struct WordDeck: Decodable { let key, label: String, count: Int, next_at: Double?, rounds: [[Word]] }
struct Dealt: Decodable {
    struct Language: Decodable { let code, name: String }
    let language: Language, languages: [Language], decks: [WordDeck]
}
/// What a game has changed.
struct Saved: Decodable {
    let words_added: Int, moved_up, moved_down, resting, no_longer_weak, today_seconds: Int?
    var best_before: Int? = nil   // the most pairs you had matched in this deck in as many minutes
    var text: String {
        if words_added > 0 { return "Added to your deck, ready in 10 minutes" }
        let all = [(moved_up, "moved up"), (moved_down, "moved down"), (resting, "still resting"), (no_longer_weak, "no longer weak")].filter { $0.0 ?? 0 > 0 }.prefix(3).map { "\($0.0!) \($0.1)" }
        return all.isEmpty ? "Saved to your practice time" : all.joined(separator: ", ")
    }
}

// MARK: a game
/// Its rules are those of the Play page: what happens first to a word counts, a wrong pair counts against the word you misread, and the last pair of a board says nothing because it matches itself.
/// Time counts from tap to tap. Two minutes without one are not practice: nothing of them counts, and a clock rests until the next tap and then goes on from your last one.
/// Without a limit a game goes on until you have matched every word of the deck, or end it yourself. In a number of minutes it goes round the deck again.
struct Game {
    enum Side: String { case meaning, written }
    enum Tap { case held, pair, wrong, nothing }
    /// guide = the new word that is just coming in, shown together with its meaning.
    struct Stage { let words: [Word]; var guide: Word? }
    static var idle = 120.0, left = 30.0   // seconds without a tap: then a clock rests, and when it runs out this long after the last tap, nobody was playing any more. As in play-time.ts of the Play page. The check doesn't wait that long
    let id = UUID(), deck: WordDeck, language: String, limit: Double?   // nil = no limit
    private(set) var time: ClosedRange<Date>?, paused = false   // what the clock shows, with a limit
    private(set) var stages: [Stage], stage = 0, group = 0, board = 0, meanings: [Word] = [], writtens: [Word] = [], matched: [String] = [], held: (side: Side, word: Word)?
    private(set) var pairs = 0, row = 0, misses = 0, hints = 0, seconds = 0.0, first: [String: String] = [:], missed: [Word] = [], late = false   // row = pairs without a miss or a hint in between; late = the time is up
    private let words, spare: [Word]   // every word of the deck once, and all your words
    private var touched: Date, queue: [Word], left: Set<String>   // the words that are still to come, and those of the deck that you have not matched yet

    init(_ deck: WordDeck, _ language: String, minutes: Int = 0, spare: [Word] = [], at now: Date = Date()) {
        self.deck = deck; self.language = language; self.spare = spare; touched = now; limit = minutes == 0 ? nil : Double(minutes * 60); time = limit.map { now...now + $0 }
        var keys: Set<String> = []; words = deck.rounds.joined().filter { keys.insert($0.item_key).inserted }; left = keys   // the server fills a short board up with words that come again
        let board = deck.rounds.first ?? []
        stages = deck.key == "learn" ? Game.steps(board) : [Stage(words: board)]; queue = deck.key == "learn" ? [] : Array(words.dropFirst(board.count))
        lay()
    }
    /// New words come in one after the other, and then the group is matched twice more.
    private static func steps(_ group: [Word]) -> [Stage] { group.indices.map { Stage(words: Array(group[...$0]), guide: group[$0]) } + [Stage(words: group), Stage(words: group)] }
    var learning: Bool { deck.key == "learn" }
    var guide: Word? { stages[stage].guide }
    var cleared: Bool { matched.count == meanings.count }
    private var through: Bool { cleared && stage == stages.count - 1 }
    var finished: Bool { through && (learning ? late || group == deck.rounds.count - 1 : time == nil && queue.isEmpty) }
    /// Through the group of new words that is on, or through the whole deck.
    var progress: Double {
        func part(_ n: Int, _ all: Int) -> Double { Double(n) / Double(max(1, all)) }
        return learning ? (Double(stage) + part(matched.count, meanings.count)) / Double(stages.count) : part(words.count - left.count, words.count)
    }
    /// What the result shows: the words you have just learned, which are those of every group you got through, or the ones to look at again.
    var listed: [Word] { learning ? Array(deck.rounds.prefix(group + (through ? 1 : 0)).joined()) : missed }

    private mutating func lay() { board += 1; meanings = stages[stage].words.shuffled(); writtens = stages[stage].words.shuffled(); matched = []; held = nil }
    private mutating func touch(_ now: Date) {
        let gap = max(0, now.timeIntervalSince(touched)); touched = now; paused = false
        if gap < Game.idle { seconds += gap } else if let limit, !late { time = now...now + max(0, limit - seconds) }
    }
    /// When the clock runs out, or rests if there is no tap until then. nil = no clock is going.
    var due: Date? { late || paused ? nil : time.map { min($0.upperBound, touched + Game.idle) } }
    /// The clock is due. true = it has run out, false = it rests.
    mutating func out() -> Bool { paused = touched + Game.idle <= time!.upperBound; return !paused }
    private mutating func note(_ w: Word, _ result: String) { if guide == nil, first[w.item_key] == nil { first[w.item_key] = result } }
    private mutating func miss(_ w: Word) { if !missed.contains(w) { missed.append(w) } }
    mutating func tap(_ side: Side, _ word: Word, at now: Date = Date()) -> Tap {
        touch(now)
        guard !matched.contains(word.item_key) else { return .nothing }
        guard let other = held, other.side != side else { held = (side, word); return .held }
        held = nil
        guard other.word == word else { misses += 1; row = 0; miss(other.word); miss(word); note(side == .written ? word : other.word, "wrong"); return .wrong }
        if meanings.count - matched.count > 1 { note(word, "right") }
        pairs += 1; row += 1; matched.append(word.item_key); left.remove(word.item_key); return .pair
    }
    /// The sound for the pair you have just made: the end of the game, every fifth pair, every third in a row, or any other.
    var cheer: String { finished ? "complete" : pairs % 5 == 0 ? "xp" : row % 3 == 0 ? "streak" : "correct" }
    /// The partner of the word you are holding, or else any open pair.
    mutating func hint(at now: Date = Date()) -> Word? {
        guard let w = held?.word ?? meanings.first(where: { !matched.contains($0.item_key) }) else { return nil }
        touch(now); hints += 1; row = 0; miss(w); note(w, "hint"); return w
    }
    /// The next words that can stand beside `open`. If they are too few, words of the deck and then your other words fill up a new board, and always a game against the clock.
    private mutating func deal(_ n: Int, beside open: [Word], fill: Bool) -> [Word] {
        func away(_ all: [Word]) -> [Word] { all.filter { !meanings.contains($0) }.shuffled() }
        if time != nil, queue.isEmpty { queue = away(words) }
        var new: [Word] = []
        for w in queue + (fill || time != nil ? away(words) + away(spare) : []) where new.count < n && !(open + new).contains(where: w.clashes) { new.append(w) }
        queue.removeAll(where: new.contains); return new
    }
    /// The words keep coming: once two pairs are found, the next words take their places, and the open ones stay where they are. New words that you learn come in steps instead.
    mutating func refill() {
        guard !learning, matched.count > 1, !cleared else { return }
        let new = deal(matched.count, beside: meanings.filter { !matched.contains($0.item_key) }, fill: false), gone = matched.prefix(new.count)
        func swap(_ side: [Word]) -> [Word] { var left = new.shuffled(); return side.map { gone.contains($0.item_key) ? left.removeLast() : $0 } }
        meanings = swap(meanings); writtens = swap(writtens); matched.removeFirst(new.count)
    }
    /// A new board, when this one is empty: the next step or the next group of new words. In the other decks you were faster than the next words, or the ones that wait could not stand beside the last ones.
    mutating func next() {
        guard cleared, !finished else { return }
        if !through { stage += 1 } else if learning { group += 1; stage = 0; stages = Game.steps(deck.rounds[group]) } else { meanings = []; stages = [Stage(words: deal(5, beside: [], fill: true))] }
        lay()
    }
    /// The new words that you are on are still learned to the end. If you had stopped playing before, only the time up to your last tap counts.
    mutating func timeUp() { late = true; if let limit, !learning, limit - seconds < Game.left { seconds = limit } }

    /// What the server gets. A game that was only looked at isn't sent.
    var body: Data? {
        guard pairs + misses > 0 else { return nil }
        let words = learning ? [] : first.map { ["item_key": $0.key, "result": $0.value] }
        let new = learning ? listed.map { ["written_form": $0.written, "meaning": $0.meaning, "result": first[$0.item_key] ?? "right"] } : []
        let limit = learning ? nil : limit.map { Int($0) }   // with one, the server counts a right answer and no wrong one, and keeps your best
        return try? JSONSerialization.data(withJSONObject: ["id": id.uuidString.lowercased(), "language_code": language, "game": "word_match", "deck": deck.key, "limit_seconds": limit ?? NSNull(),
                                                            "active_seconds": Int(min(seconds, 21600)), "pairs": pairs, "misses": misses, "hints": hints, "words": words, "new_words": new] as [String: Any])
    }
}
/// What to say for a word: "[place] + không?" is said as "không?".
func spoken(_ s: String) -> String { s.replacingOccurrences(of: #"\[[^\]]*\]|[+…]"#, with: " ", options: .regularExpression).split(separator: " ").joined(separator: " ") }

// MARK: the account, the decks and the game that is on
final class Practice: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    /// What stays on this Mac, in one file that only you can read. The apps are not signed by Apple, so with the Keychain macOS would ask for your password after every update.
    /// What was added later is optional: a file from before has to be read too, or you would be signed out.
    struct Kept: Codable { var client = "", refresh = "", language: String?, quiet = false, games: [Unsent] = [], minutes: Int? }
    struct Unsent: Codable { let id: UUID, body: Data }
    enum Trouble: Error { case signedOut, refused }

    @Published fileprivate(set) var kept = Kept()
    @Published fileprivate(set) var dealt: Dealt?
    @Published fileprivate(set) var game: Game? { didSet { if let g = game, !g.paused, g.id != oldValue?.id || oldValue!.paused { watch(g.id) } } }   // a new one, or one that goes on
    @Published fileprivate(set) var end: (game: Game, saved: Saved?)?
    @Published fileprivate(set) var lit: (words: [String], wrong: Bool)?   // side and word of the tiles that are lit for a moment
    @Published fileprivate(set) var note = ""
    @Published fileprivate(set) var busy = false
    @Published fileprivate(set) var waiting = false   // for the browser
    var signedIn: Bool { !kept.refresh.isEmpty }

    static let server = URL(string: "https://mcp.datahashira.com/")!, back = "themes-practice://signed-in"
    private let file: URL?, web = URLSession(configuration: { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 15; return c }())
    private var access: (token: String, until: Date)?, loaded = Date.distantPast, again = false, attempt = 0
    private var session: ASWebAuthenticationSession?
    private lazy var quit = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
    private lazy var voice = AVSpeechSynthesizer()
    static let sounds = ["tap", "select", "correct", "wrong", "xp", "streak", "complete", "goal"]   // shared/sounds, the ones of the Play page
    private var players: [String: NSSound] = [:]
    private weak var widget: Widget?
    // the check puts a pretend server and a pretend browser in here
    lazy var send: (URLRequest) async throws -> (Data, Int) = { [web] in let (d, a) = try await web.data(for: $0); return (d, (a as? HTTPURLResponse)?.statusCode ?? 0) }
    lazy var browse: (URL) async throws -> URL = { [unowned self] in try await browser($0) }

    /// Without a file it remembers nothing.
    init(file: URL? = URL.applicationSupportDirectory.appending(path: "mac_customise/practice.json")) {
        self.file = file; super.init()
        if let file, let d = try? Data(contentsOf: file), let k = try? JSONDecoder().decode(Kept.self, from: d) { kept = k }
    }
    private func keep() {
        guard let file, let d = try? JSONEncoder().encode(kept) else { return }
        let new = file.appendingPathExtension("new")
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        if FileManager.default.createFile(atPath: new.path, contents: d, attributes: [.posixPermissions: 0o600]) { rename(new.path, file.path) }   // never half a file, and never one that others can read
    }

    // MARK: talking to the server
    private func ask(_ path: String, _ body: Data? = nil, type: String = "application/json", token: String? = nil) async throws -> (Data, Int) {
        var r = URLRequest(url: URL(string: path, relativeTo: Practice.server)!)
        if let body { r.httpMethod = "POST"; r.httpBody = body; r.setValue(type, forHTTPHeaderField: "Content-Type") }
        if let token { r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        return try await send(r)
    }
    private func form(_ fields: KeyValuePairs<String, String>) -> String {
        var c = URLComponents(); c.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        return (c.percentEncodedQuery ?? "").replacingOccurrences(of: "+", with: "%2B")
    }
    private struct Tokens: Decodable { let access_token, refresh_token: String, expires_in: Double }
    /// A refresh token works once, so the new one is written down before anything else happens.
    @MainActor private func trade(_ fields: KeyValuePairs<String, String>) async throws {
        let (d, status) = try await ask("token", Data(form(fields).utf8), type: "application/x-www-form-urlencoded")
        guard status == 200, let t = try? JSONDecoder().decode(Tokens.self, from: d) else { throw status == 400 || status == 401 ? Trouble.signedOut : .refused }
        kept.refresh = t.refresh_token; keep(); access = (t.access_token, Date() + t.expires_in - 60)
    }
    @MainActor private func served(_ path: String, _ body: Data? = nil) async throws -> (Data, Int) {
        for _ in 0..<2 {
            if access.map({ $0.until < Date() }) ?? true { try await trade(["grant_type": "refresh_token", "refresh_token": kept.refresh, "client_id": kept.client]) }
            let r = try await ask(path, body, token: access!.token)
            if r.1 != 401 { return r }
            access = nil   // the server has a new key: one more try with a new token
        }
        throw Trouble.signedOut
    }
    /// Sends the games that are waiting, and gets the decks. One at a time: two would use the same refresh token.
    @MainActor func sync() async {
        guard signedIn else { return }
        guard !busy else { again = true; return }
        busy = true; defer { busy = false }
        let unsent = "Not sent yet. It is kept here"
        repeat {
            again = false
            do {
                for g in kept.games {
                    let (d, status) = try await served("practice/games", g.body)
                    guard [200, 400, 413, 422].contains(status) else { continue }   // the last three mean never. After anything else it waits for the next time, and doesn't hold up the decks
                    if end?.game.id == g.id { end?.saved = try? JSONDecoder().decode(Saved.self, from: d); if best { play("goal") } }
                    kept.games.removeAll { $0.id == g.id }; keep()
                }
                let (d, status) = try await served("practice" + (kept.language.map { "?" + form(["lang": $0]) } ?? ""))
                guard status == 200 else { throw status == 403 ? Trouble.signedOut : .refused }
                dealt = try JSONDecoder().decode(Dealt.self, from: d); loaded = Date(); note = kept.games.isEmpty ? "" : unsent
            } catch Trouble.signedOut { kept.refresh = ""; access = nil; keep(); note = "Please sign in again"
            } catch { note = kept.games.isEmpty ? "Can't reach your words right now" : unsent }
        } while again && signedIn
    }
    /// The widgets have started. When an update or a restart ends them in the middle of a game, what you have played is kept and sent the next time.
    func live(in w: Widget) {
        widget = w; w.arrived = { [unowned self] in arrived() }; w.extras = { [unowned self] in menu() }; Task { await sync() }
        signal(SIGTERM, SIG_IGN); quit.setEventHandler { [unowned self] in stop(); exit(0) }; quit.resume()
    }
    /// The pointer has come to the widget.
    func arrived() { if game == nil, end == nil, loaded < Date() - 300 { Task { await sync() } } }

    // MARK: signing in, in your browser
    @MainActor func signIn() async {
        session?.cancel()   // pressed again: the browser was left without an answer
        attempt += 1; let mine = attempt
        waiting = true; note = ""
        defer { if mine == attempt { waiting = false } }
        func random() -> String { text(Data((0..<32).map { _ in UInt8.random(in: 0...255) })) }
        func text(_ d: Data) -> String { d.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
        let secret = random(), state = random()
        do {
            struct Client: Decodable { let client_id: String }
            let me = try JSONSerialization.data(withJSONObject: ["client_name": "Practice widget", "redirect_uris": [Practice.back], "token_endpoint_auth_method": "none", "grant_types": ["authorization_code", "refresh_token"], "response_types": ["code"], "scope": "practice"] as [String: Any])
            let client = try JSONDecoder().decode(Client.self, from: try await ask("register", me).0).client_id
            let page = form(["response_type": "code", "client_id": client, "redirect_uri": Practice.back, "scope": "practice", "state": state, "resource": Practice.server.absoluteString + "mcp",
                             "code_challenge": text(Data(SHA256.hash(data: Data(secret.utf8)))), "code_challenge_method": "S256"])
            let answer = URLComponents(url: try await browse(URL(string: "authorize?" + page, relativeTo: Practice.server)!.absoluteURL), resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard mine == attempt, answer.first(where: { $0.name == "state" })?.value == state, let code = answer.first(where: { $0.name == "code" })?.value else { throw Trouble.refused }
            kept.client = client
            try await trade(["grant_type": "authorization_code", "code": code, "redirect_uri": Practice.back, "client_id": client, "code_verifier": secret])
            await sync()
        } catch { if mine == attempt { note = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin ? "" : "That did not work. Please try again" } }
    }
    @MainActor private func browser(_ page: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { done in
            let s = ASWebAuthenticationSession(url: page, callbackURLScheme: "themes-practice") { @Sendable url, error in   // on any thread
                if let url { done.resume(returning: url) } else { done.resume(throwing: error ?? Trouble.refused) }
            }
            s.presentationContextProvider = self; session = s; s.start()
        }
    }
    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor { NSApp.windows.first ?? ASPresentationAnchor() }
    func signOut() {
        let old = kept.refresh, client = kept.client
        kept = Kept(quiet: kept.quiet); keep(); access = nil; dealt = nil; game = nil; end = nil; note = ""; loaded = .distantPast
        Task { _ = try? await ask("revoke", Data(form(["token": old, "client_id": client]).utf8), type: "application/x-www-form-urlencoded") }
    }
    /// For the widget's right-click menu.
    func menu() -> [NSMenuItem] {
        guard signedIn, !busy else { return [] }
        return [Item("Sign Out of Practice" + (kept.games.isEmpty ? "" : " and Lose \(kept.games.count) Unsent")) { [unowned self] in signOut() }]
    }

    // MARK: playing
    func start(_ deck: WordDeck) {
        guard let dealt, let first = deck.rounds.first, !first.isEmpty else { return }
        let g = Game(deck, dealt.language.code, minutes: kept.minutes ?? 0, spare: dealt.decks.first { $0.key == "all" }.map { Array($0.rounds.joined()) } ?? [])
        play("tap"); end = nil; lit = nil; game = g; guide()
    }
    /// Comes back when the clock is due. Every tap puts off its rest, so it may have to wait again.
    private func watch(_ id: UUID) {
        guard let due = game?.due else { return }
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + max(0, due.timeIntervalSinceNow)) { [weak self] in
            guard let self, game?.id == id, let due = game!.due else { return }
            if due > Date() { watch(id) } else if game!.out() { timeUp(id) }
        }
    }
    /// How long the next games are, in minutes. 0 = no limit.
    func limit(_ minutes: Int) { kept.minutes = minutes; keep() }
    func timeUp(_ id: UUID) {
        guard game?.id == id else { return }
        game!.timeUp(); if !game!.learning { play("complete"); withAnimation(.easeOut(duration: 0.34)) { stop() } }
    }
    /// Were these the most pairs that you have matched in this time?
    var best: Bool { end.map { !$0.game.learning && $0.game.time != nil && $0.saved != nil && $0.game.pairs > $0.saved!.best_before ?? 0 } ?? false }
    /// The deck that was just played, dealt anew. nil = nothing in it for now, or it isn't here yet.
    var next: WordDeck? { busy ? nil : dealt?.decks.first { $0.key == end?.game.deck.key && !$0.rounds.isEmpty } }
    func tap(_ side: Game.Side, _ word: Word) {
        guard let was = game, !was.cleared else { return }
        if side == .written { say(word) }
        switch game!.tap(side, word) {
        case .held: play("select")
        case .wrong: play("wrong"); light([side.rawValue + word.item_key, (side == .written ? Game.Side.meaning : .written).rawValue + was.held!.word.item_key], wrong: true, 0.6)
        case .pair:
            lit = nil; let g = game!; play(g.cheer)
            throwBits([(g.meanings, 10.0), (g.writtens, 135.5)].flatMap { bits(14, from: CGRect(x: $1, y: 48 + 35 * Double($0.firstIndex(of: word)!), width: 118.5, height: 30)) }
                + (g.finished || g.pairs % 5 == 0 ? bits(36, from: CGRect(x: 10, y: 224, width: 40, height: 26)) : []))   // places as in PracticeSign.board
            DispatchQueue.main.asyncAfter(deadline: .now() + (g.finished ? 0.9 : 0.5)) { [weak self] in self?.goOn(from: g) }
        case .nothing: break
        }
    }
    func hint() { if lit == nil, let w = game?.hint() { play("tap"); show(w) } }
    private func show(_ w: Word) { light([Game.Side.meaning.rawValue + w.item_key, Game.Side.written.rawValue + w.item_key], wrong: false, 1.8) }
    private func play(_ name: String) {
        guard !kept.quiet, let s = players[name] ?? Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "sounds").flatMap({ NSSound(contentsOf: $0, byReference: false) }) else { return }
        players[name] = s; s.volume = 0.35; s.stop(); s.play()   // under the spoken word
    }
    /// They fly past the rim of the widget, so they have a see-through window of their own, which is gone when they are.
    private func throwBits(_ bits: [Bit]) {
        guard let w = widget, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let rim = 90.0, f = w.panel.frame.insetBy(dx: -rim * w.k, dy: -rim * w.k), view = NSView(frame: NSRect(origin: .zero, size: f.size)), root = CALayer()
        root.frame = view.bounds; view.layer = root; view.wantsLayer = true
        let window = desktopPanel("bits", view, f.size); window.ignoresMouseEvents = true; window.level = w.panel.level; window.setFrame(f, display: false); window.orderFront(nil)
        CATransaction.begin(); CATransaction.setCompletionBlock { window.orderOut(nil) }
        for b in bits { root.addSublayer(b.layer(scale: window.backingScaleFactor, k: w.k) { CGPoint(x: ($0.x + rim) * w.k, y: f.height - ($0.y + rim) * w.k) }) }
        CATransaction.commit()
    }
    private func light(_ words: [String], wrong: Bool, _ seconds: Double) {
        lit = (words, wrong); DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in if self?.lit?.words == words { self?.lit = nil } }
    }
    /// `was` = the game right after a pair. If that didn't empty the board, this is only the time for new words, also when you have emptied it since.
    private func goOn(from was: Game) {
        guard game?.id == was.id else { return }
        withAnimation(.easeOut(duration: 0.34)) { if !was.cleared { game!.refill() } else if game!.finished { stop() } else { game!.next() } }
        if was.cleared { guide() }
    }
    private func guide() {
        guard let g = game, let w = g.guide else { return }
        say(w); DispatchQueue.main.async { [weak self] in if self?.game?.id == g.id { self?.show(w) } }   // when its tiles are there
    }
    /// The end, or your own end: what you have played by then counts.
    func stop() {
        guard let g = game else { return }
        game = nil; lit = nil
        guard let body = g.body else { return }
        end = (g, nil); kept.games.append(Unsent(id: g.id, body: body)); keep()   // it survives a restart, and waits for the network
        Task { await sync() }
    }
    func toDecks() { end = nil; arrived() }
    func say(_ w: Word) {
        guard !kept.quiet, let v = AVSpeechSynthesisVoice(language: dealt?.language.code) else { return }
        let u = AVSpeechUtterance(string: spoken(w.written)); u.voice = v; u.rate = 0.9 * AVSpeechUtteranceDefaultSpeechRate
        voice.stopSpeaking(at: .immediate); voice.speak(u)
    }
    func hush() { kept.quiet.toggle(); keep(); if kept.quiet { voice.stopSpeaking(at: .immediate); players.values.forEach { $0.stop() } } }
    func nextLanguage() {
        guard let dealt, !busy, let i = dealt.languages.firstIndex(where: { $0.code == dealt.language.code }) else { return }
        kept.language = dealt.languages[(i + 1) % dealt.languages.count].code; keep(); Task { await sync() }
    }
}

// MARK: what flies when two words match
/// A leaf or a dot. Its places are those of the widget's drawing, from the top left.
struct Bit {
    let from, to: CGPoint, size, seconds: Double, leaf: Bool, color: Color
    func layer(scale: Double, k: Double, at place: (CGPoint) -> CGPoint) -> CALayer {
        let l = CAShapeLayer(), s = size * k, p = CGMutablePath(), fly = CAAnimationGroup()
        if leaf { p.move(to: .zero); p.addArc(tangent1End: CGPoint(x: s, y: 0), tangent2End: CGPoint(x: s, y: s), radius: s); p.addArc(tangent1End: CGPoint(x: 0, y: s), tangent2End: .zero, radius: s) } else { p.addEllipse(in: CGRect(x: 0, y: 0, width: s, height: s)) }
        l.bounds = CGRect(x: 0, y: 0, width: s, height: s); l.path = p; l.fillColor = NSColor(color).cgColor; l.contentsScale = scale; l.position = place(to); l.opacity = 0
        fly.animations = [("position", NSValue(point: place(from)), NSValue(point: place(to))), ("transform.scale", 1, 0.2), ("opacity", 1, 0)].map { (key: String, from: Any, to: Any) in let a = CABasicAnimation(keyPath: key); a.fromValue = from; a.toValue = to; return a }
        fly.duration = seconds; fly.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1); l.add(fly, forKey: nil)
        return l
    }
}
/// Those of the Play page in its colours, a little smaller and not as far: they fly every way from the middle of `r`, and down a little.
func bits(_ count: Int, from r: CGRect) -> [Bit] {
    let colors = [0x5BC42E, 0x2FB8F0, 0xFFC42E, 0xFF5B5B, 0xB469F5, 0xFF9D2E].map { Color($0) }
    return (0..<count).map { i in
        let way = Double.random(in: 0...2 * .pi), far = Double.random(in: 32...84), at = CGPoint(x: r.minX + r.width * .random(in: 0.2...0.8), y: r.midY)
        return Bit(from: at, to: CGPoint(x: at.x + cos(way) * far, y: at.y + sin(way) * far + 15), size: .random(in: 6...12), seconds: .random(in: 0.6...1), leaf: i % 2 == 0, color: colors[i % colors.count])
    }
}

// MARK: the sign
/// How a theme wants it:the board and what is written on it, the band at the top, and how round its corners are.
struct PracticeLook { var board = paper, text = ink; let accent: Color; var corner = 18.0 }

struct PracticeSign: View {
    @ObservedObject var p: Practice
    let look: PracticeLook
    @Environment(\.accessibilityReduceMotion) private var still
    private let bad = Color(0xCF4A3C)
    private func font(_ size: Double, _ weight: Font.Weight = .heavy) -> Font { .system(size: size, weight: weight, design: .rounded) }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: look.corner, style: .continuous)
        VStack(spacing: 0) {
            HStack(spacing: 6) { band }.font(font(15)).foregroundStyle(paper).padding(.horizontal, 14).frame(height: 38).background(look.accent).overlay(alignment: .bottom) { ink.frame(height: 3) }
            Group {
                if let g = p.game { board(g) } else if !p.signedIn { door } else if let e = p.end { result(e.game, e.saved).transition(comes(from: 8)) } else { decks }
            }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity)
        }.frame(width: 264, height: 260).background(look.board).clipShape(shape).overlay(shape.strokeBorder(ink, lineWidth: 3)).foregroundStyle(look.text)
    }

    // MARK: its parts
    private func icon(_ name: String, _ label: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { symbol(name).font(.system(size: 12, weight: .black)).frame(width: 24, height: 26).contentShape(Rectangle()) }.buttonStyle(.plain).accessibilityLabel(label)
    }
    private func button(_ text: String, full: Bool = true, _ act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(text).font(font(13)).foregroundStyle(full ? paper : look.text).lineLimit(1).minimumScaleFactor(0.8).padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: 30)
                .background(full ? look.accent : .clear, in: Capsule()).overlay(Capsule().strokeBorder(full ? ink : look.text.opacity(0.5), lineWidth: 2)).contentShape(Capsule())
        }.buttonStyle(.plain)
    }
    private func small(_ text: String) -> some View { Text(text).font(font(11, .semibold)).opacity(0.8).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8) }

    @ViewBuilder private var band: some View {
        if let g = p.game {
            icon("xmark", "End this game", p.stop)
            if g.time == nil || g.learning {
                Capsule().fill(paper.opacity(0.35)).frame(height: 8).overlay { GeometryReader { r in Capsule().fill(yellow).frame(width: max(8, r.size.width * g.progress)) } }
                    .animation(still ? nil : .easeOut(duration: 0.6), value: g.progress)
                    .accessibilityElement().accessibilityLabel("Done").accessibilityValue("\(Int(g.progress * 100)) percent")
            } else { Spacer(minLength: 0) }
            if let t = g.time {   // it goes by itself, a step a second
                Group { if g.late || g.paused { Text(g.late ? "Last ones" : "Paused").font(font(11)).opacity(g.late ? 1 : 0.75) } else { Text(timerInterval: t, countsDown: true).monospacedDigit() } }.multilineTextAlignment(.center).lineLimit(1).frame(width: g.late || g.paused ? 56 : 44)
                if !g.learning { Spacer(minLength: 0) }
            }
            icon(p.kept.quiet ? "speaker.slash.fill" : "speaker.wave.2.fill", p.kept.quiet ? "Sounds on" : "Sounds off", p.hush)
        } else {
            Text(p.signedIn ? p.end?.game.deck.label ?? "Practice" : "Practice"); Spacer(minLength: 0)
            if p.signedIn, p.end == nil, let d = p.dealt {
                if d.languages.count > 1 { Button(action: p.nextLanguage) { Text("\(d.language.name) ▸").contentShape(Rectangle()) }.buttonStyle(.plain).font(font(12, .bold)).accessibilityLabel("\(d.language.name). Next language")
                } else { Text(d.language.name).font(font(12, .bold)) }
            }
        }
    }
    private var door: some View {
        VStack(spacing: 10) {
            Text("Match your words here").font(font(15))
            small(p.waiting ? "Go on in your browser, then come back" : p.note.isEmpty ? "With your account from\nmcp.datahashira.com" : p.note)
            button(p.waiting ? "Open it again" : "Sign in") { Task { await p.signIn() } }.frame(width: 150).padding(.top, 4)
        }
    }
    @ViewBuilder private var decks: some View {
        if let d = p.dealt {
            VStack(spacing: 5) {
                HStack(spacing: 5) {
                    ForEach([0, 1, 3, 5], id: \.self) { minutes in   // those of the Play page
                        let on = p.kept.minutes ?? 0 == minutes
                        Button { p.limit(minutes) } label: {
                            Text(minutes == 0 ? "No limit" : "\(minutes) min").font(font(11)).foregroundStyle(on ? paper : look.text).frame(maxWidth: .infinity).frame(height: 23)
                                .background(on ? look.accent : .clear, in: Capsule()).overlay(Capsule().strokeBorder(on ? ink : look.text.opacity(0.5), lineWidth: 1.5)).contentShape(Capsule())
                        }.buttonStyle(.plain).accessibilityLabel(minutes == 0 ? "Play without a limit" : "Play for \(minutes) min").accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                ForEach(d.decks, id: \.key) { deck in
                    let open = deck.rounds.first?.isEmpty == false
                    Button { p.start(deck) } label: {
                        HStack(spacing: 4) {
                            Text(deck.label).font(font(13)); Spacer(minLength: 0)
                            Text(open ? deck.count.formatted() : deck.next_at.map { back(Date(timeIntervalSince1970: $0 / 1000)) } ?? "None").font(font(open ? 12 : 10.5, .bold).monospacedDigit())
                            if open { symbol("chevron.right").font(.system(size: 9, weight: .black)).opacity(0.6) }
                        }.lineLimit(1).padding(.horizontal, 11).frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(look.text.opacity(open ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(look.text.opacity(open ? 0.6 : 0.3), lineWidth: 1.5)).contentShape(Rectangle())
                            .foregroundStyle(look.text.opacity(open ? 1 : 0.65))
                    }.buttonStyle(.plain)   // an empty one doesn't start. Switched off, macOS would make it too faint to read when it is back
                }
                if !p.note.isEmpty { small(p.note) }
            }
        } else if p.busy { small("Getting your words…")
        } else { VStack(spacing: 10) { small(p.note); button("Try again") { Task { await p.sync() } }.frame(width: 150) } }
    }
    /// When a deck has its next word: the time today, or the day.
    private func back(_ d: Date) -> String { d < Date() ? "Now" : "Back " + (Calendar.current.isDateInToday(d) ? clock(d) : d.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))) }

    private func board(_ g: Game) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 7) {
                ForEach([Game.Side.meaning, .written], id: \.self) { side in
                    VStack(spacing: 5) {
                        ForEach(side == .meaning ? g.meanings : g.writtens, id: \.item_key) { tile(g, side, $0).transition(comes(from: 0)) }
                        ForEach(g.meanings.count..<max(5, g.meanings.count), id: \.self) { i in   // every tile keeps its height, and the new words still to come have their places
                            RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(look.text.opacity(g.learning && i < g.stages.last!.words.count ? 0.3 : 0), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        }
                    }
                }
            }.id(g.board).transition(comes(from: 0))   // new tiles for a new board, or the old ones would move back
            ZStack {
                HStack(spacing: 0) {
                    HStack(spacing: 3) { symbol("star.fill").font(.system(size: 10, weight: .black)).foregroundStyle(yellow); Text("\(g.pairs)").font(font(13).monospacedDigit()) }
                        .overlay(alignment: .trailing) { rise(Text("+1").font(font(13)), g.pairs).offset(x: 20) }.accessibilityElement().accessibilityLabel("Pairs").accessibilityValue("\(g.pairs)")
                    Spacer(minLength: 0)
                    pop(Text("\(g.row) in a row").font(font(11)).opacity(g.row > 2 ? 1 : 0), g.row).accessibilityHidden(g.row < 3)
                }.padding(.horizontal, 4)
                Button(action: p.hint) {
                    HStack(spacing: 4) { symbol("lightbulb.fill").font(.system(size: 11, weight: .black)); Text("Hint").font(font(13)) }.foregroundStyle(ink).frame(width: 84, height: 26)
                        .background(yellow, in: Capsule()).overlay(Capsule().strokeBorder(ink, lineWidth: 2)).contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityLabel("Hint")
            }.frame(height: 26)
        }.transition(.identity)
    }
    private func tile(_ g: Game, _ side: Game.Side, _ w: Word) -> some View {
        let done = g.matched.contains(w.item_key), held = g.held?.side == side && g.held?.word == w
        let flash = p.lit?.words.contains(side.rawValue + w.item_key) == true, wrong = flash && p.lit!.wrong
        let bright = held || flash || g.guide == w, r = RoundedRectangle(cornerRadius: 8, style: .continuous), text = side == .meaning ? w.meaning : w.written
        return Button { p.tap(side, w) } label: {
            pulse(shake(pop(Text(text).font(font(text.count > 22 ? 10.5 : 12.5, .bold)).lineLimit(2).minimumScaleFactor(0.7).multilineTextAlignment(.center)
                .foregroundStyle(done || wrong ? paper : bright ? ink : look.text).padding(.leading, 5).padding(.trailing, done ? 20 : 5).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(done ? look.accent : wrong ? bad : bright ? yellow : look.text.opacity(0.08), in: r)
                .overlay(r.strokeBorder(held ? ink : look.text.opacity(done ? 0.3 : 0.6), lineWidth: held ? 2.5 : 1.5))
                .overlay(alignment: .trailing) { Tick().trim(from: 0, to: done ? 1 : 0).stroke(paper, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)).frame(width: 9, height: 7).padding(.trailing, 7).animation(still || !done ? nil : .easeOut(duration: 0.5), value: done) }, done), wrong), flash && !wrong)
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(text).accessibilityValue(done ? "Matched" : wrong ? "Not a pair" : held ? "Picked" : bright ? "Shown" : "")
    }

    // MARK: how they move, as on the Play page. Each one plays once, when what it goes with changes, and not at all if you have less motion on in System Settings
    private struct Tick: Shape { func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.minY)) } } }
    private func comes(from y: Double) -> AnyTransition { .asymmetric(insertion: still ? .identity : .offset(y: y).combined(with: .opacity), removal: .identity) }
    private func pop<V: View, T: Equatable>(_ v: V, _ when: T) -> some View {
        v.keyframeAnimator(initialValue: 1.0, trigger: when) { [still] v, s in v.scaleEffect(still ? 1 : s) } keyframes: { _ in CubicKeyframe(1.13, duration: 0.15); SpringKeyframe(1, duration: 0.19, spring: .bouncy) }
    }
    private func shake<V: View>(_ v: V, _ on: Bool) -> some View {
        v.keyframeAnimator(initialValue: 0.0, trigger: on) { [on = on && !still] v, x in v.offset(x: on ? x : 0) } keyframes: { _ in
            CubicKeyframe(-6, duration: 0.088); CubicKeyframe(6, duration: 0.088); CubicKeyframe(-4, duration: 0.088); CubicKeyframe(3, duration: 0.088); CubicKeyframe(0, duration: 0.088)
        }
    }
    private func pulse<V: View>(_ v: V, _ on: Bool) -> some View {
        v.keyframeAnimator(initialValue: 0.0, trigger: on) { [on = on && !still] v, t in v.opacity(on ? 0.625 + 0.375 * cos(2 * .pi * t) : 1) } keyframes: { _ in MoveKeyframe(0); LinearKeyframe(4, duration: 1.8) }   // four times
    }
    private func rise<V: View>(_ v: V, _ when: Int) -> some View {
        v.fixedSize().keyframeAnimator(initialValue: 1.0, trigger: when) { [still] v, t in v.offset(y: -20 * t).opacity(still ? 0 : min(1, (1 - t) * 1.2)) } keyframes: { _ in MoveKeyframe(0); CubicKeyframe(1, duration: 0.9) }.accessibilityHidden(true)
    }
    private func result(_ g: Game, _ saved: Saved?) -> some View {
        VStack(spacing: 5) {
            let pairs = "\(g.pairs) \(g.pairs == 1 ? "pair" : "pairs")"
            Text(g.learning && !g.listed.isEmpty ? "You learned \(g.listed.count) new \(g.listed.count == 1 ? "word" : "words")" : p.best ? "New best: \(pairs)" : g.finished ? "Every word matched" : "You matched \(pairs)").font(font(16))
            small(saved?.text ?? (p.busy ? "Saving…" : p.note.isEmpty ? "This one was not taken" : p.note))
            VStack(spacing: 0) {
                if !g.learning, !g.listed.isEmpty { Text("Look at these again").font(font(11.5)).padding(.vertical, 3) }
                ForEach(g.listed.suffix(g.learning ? 5 : 4), id: \.item_key) { w in   // the latest ones
                    Button { p.say(w) } label: {
                        HStack(spacing: 8) { Text(w.written).font(font(11.5, .bold)); Spacer(minLength: 0); Text(w.meaning).font(font(11, .semibold)).opacity(0.8) }.lineLimit(1).frame(height: 17).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Hear \(w.written): \(w.meaning)")
                }
            }.padding(.horizontal, 6)
            Spacer(minLength: 0)
            small("\(length(g.seconds)) in this game" + (saved?.today_seconds.map { ", \(length(Double($0))) today" } ?? ""))
            HStack(spacing: 8) {
                button("Decks", full: false, p.toDecks)
                if let n = p.next { button(g.learning ? "Learn more" : "Next") { p.start(n) } } else if p.busy { button("Next") {}.disabled(true).opacity(0.5) }
            }
        }
    }
    private func length(_ s: Double) -> String { Duration.seconds(s.rounded()).formatted(.time(pattern: .minuteSecond)) }
}

// MARK: check
/// The rules of the game, then signing in, playing and losing the network with a pretend server. Nothing leaves this Mac.
@MainActor func checkPractice() {
    let w = (1...5).map { Word(item_key: "vocabulary:w\($0)", written: "w\($0)", meaning: "m\($0)") }, t = Date()
    func read(_ d: Data?) -> [String: Any] { d.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:] }
    func results(_ g: Game) -> [String: String] { Dictionary(uniqueKeysWithValues: (read(g.body)["words"] as? [[String: String]] ?? []).map { ($0["item_key"]!, $0["result"]!) }) }

    var g = Game(WordDeck(key: "due", label: "Due now", count: 9, next_at: nil, rounds: [Array(w[0..<4]), [w[0], w[4]]]), "vi", at: t)
    need(g.body == nil, "a game that was only looked at should not be sent")
    need(g.tap(.meaning, w[0], at: t + 10) == .held && g.tap(.meaning, w[1], at: t + 11) == .held && g.tap(.written, w[2], at: t + 12) == .wrong, "two words that don't belong together should be wrong")
    _ = g.tap(.written, w[0], at: t + 13); need(g.tap(.meaning, w[0], at: t + 500) == .pair && g.tap(.meaning, w[0], at: t + 500) == .nothing, "two that belong together should be a pair, once")
    var cheers = [g.cheer]
    _ = g.tap(.meaning, w[1], at: t + 501); need(g.hint(at: t + 501) == w[1] && g.row == 0, "a hint should show the partner of the word you hold, and end the row")
    for x in w[1...3] { _ = g.tap(.meaning, x, at: t + 502); _ = g.tap(.written, x, at: t + 502); cheers.append(g.cheer) }
    need(g.cleared && !g.finished && g.pairs == 4 && g.seconds == 15, "eight minutes without a tap should not count: \(g.seconds)")
    g.next(); need(g.meanings.count == 5 && Set(g.meanings.map(\.item_key)).count == 5 && g.progress == 0.8, "a new board should be filled up with words from before: \(g.meanings)")
    for x in [w[4]] + w[0...3] { _ = g.tap(.written, x, at: t + 503); _ = g.tap(.meaning, x, at: t + 503); cheers.append(g.cheer) }
    need(cheers == ["correct", "correct", "correct", "streak", "xp", "correct", "streak", "correct", "complete"], "the pairs have the wrong sounds: \(cheers)")
    for s in Practice.sounds { need(Bundle.main.url(forResource: s, withExtension: "wav", subdirectory: "sounds").flatMap { NSSound(contentsOf: $0, byReference: false) } != nil, "the sound \(s) is missing") }
    let sent = read(g.body), all = results(g)
    need(g.finished && all[w[0].item_key] == "right" && all[w[1].item_key] == "hint" && all[w[2].item_key] == "wrong" && all[w[4].item_key] == "right" && all[w[3].item_key] == nil && all.values.filter { $0 == "wrong" }.count == 1, "the word you misread should be wrong, and the last pair of a board should not count: \(all)")
    need(sent["limit_seconds"] is NSNull && sent["pairs"] as? Int == 9 && sent["misses"] as? Int == 1 && sent["hints"] as? Int == 1 && sent["active_seconds"] as? Int == 16 && sent["deck"] as? String == "due" && UUID(uuidString: sent["id"] as! String) == g.id, "the server would not take this game: \(sent)")

    // the words keep coming
    let v = [("mắc", "expensive"), ("chào", "hello"), ("đi", "to go"), ("ăn", "eat"), ("nước", "water"), ("đắt", "Expensive (in the north) / dear"), ("tiền", "money"), ("cao", "tall")].map { Word(item_key: $0.0, written: $0.0, meaning: $0.1) }
    need(v[0].clashes(v[5]) && !v[0].clashes(v[1]) && !Word(item_key: "", written: "ban", meaning: "committee").clashes(Word(item_key: "", written: "bạn", meaning: "you")) && Word(item_key: "", written: "Tôi bận.", meaning: "a").clashes(Word(item_key: "", written: "tôi bận", meaning: "b")), "only words that can be taken for each other should be kept apart")
    var c = Game(WordDeck(key: "smart", label: "Smart practice", count: 9, next_at: nil, rounds: [Array(v[0..<5]), Array(v[5...]) + v[0...1]]), "vi", at: t)
    func match(_ x: Word) { _ = c.tap(.meaning, x, at: t); _ = c.tap(.written, x, at: t); }
    let first = (c.meanings, c.writtens)
    match(v[1]); c.refill(); need(c.meanings == first.0 && c.matched == [v[1].item_key], "one pair should wait for a second one")
    match(v[3]); _ = c.tap(.meaning, v[4], at: t); c.refill()
    for (was, now) in [(first.0, c.meanings), (first.1, c.writtens)] { need(zip(was, now).allSatisfy { [v[1], v[3]].contains($0) ? [v[6], v[7]].contains($1) : $0 == $1 } && Set(now.map(\.item_key)).count == 5, "two new words should take the places of the two pairs, and the others stay: \(was) \(now)") }
    need(c.matched.isEmpty && c.held?.word == v[4] && c.progress == 0.25, "the word you hold should stay in your hand")
    _ = c.tap(.written, v[4], at: t); match(v[6]); c.refill(); need(c.matched.count == 2 && !c.meanings.contains(v[5]), "a word should not come while one with the same meaning is open")
    match(v[0]); c.refill(); need(c.meanings.contains(v[5]) && c.matched.count == 2 && !c.finished, "and then it should")
    for x in [v[2], v[7]] { match(x); c.refill() }; need(!c.cleared, "one word is still open"); match(v[5]); c.refill()
    need(c.finished && c.pairs == 8 && c.progress == 1 && c.cheer == "complete" && results(c).count == 7, "every word of the set should come once: \(c.pairs) \(results(c))")

    var l = Game(WordDeck(key: "learn",label: "Learn new words", count: 9, next_at: nil, rounds: [Array(w[0..<3]), Array(w[3...])]), "vi", at: t)
    need(l.stages.map(\.words.count) == [1, 2, 3, 3, 3] && l.guide == w[0], "new words should come in one by one, and then twice all together")
    _ = l.tap(.meaning, w[0]); _ = l.tap(.written, w[0]); l.next(); _ = l.tap(.meaning, w[0]); _ = l.tap(.written, w[1])   // wrong, but while a word is being shown nothing counts
    need((read(l.body)["new_words"] as? [Any])?.isEmpty == true, "words that you have not finished learning should not be added")
    func learned(_ g: Game) -> [String] { (read(g.body)["new_words"] as? [[String: String]] ?? []).map { $0["written_form"]! + $0["result"]! } }
    func play(_ g: inout Game, while on: (Game) -> Bool) { while on(g) { for x in g.meanings { _ = g.tap(.meaning, x); _ = g.tap(.written, x) }; if on(g) { g.next() } } }
    play(&l) { $0.group == 0 }; need(!l.finished && l.guide == w[3] && l.progress == 0 && learned(l) == ["w1right", "w2right", "w3right"] && results(l).isEmpty, "the next new words should come, and those you have learned be added: \(read(l.body))")
    play(&l) { !$0.finished }; need(learned(l).count == 5 && l.cheer == "complete", "it should end when there are no more: \(learned(l))")
    var short = Game(l.deck, "vi", minutes: 1, at: t); short.next(); short.timeUp(); play(&short) { !$0.finished }
    need(learned(short).count == 3 && read(short.body)["limit_seconds"] is NSNull, "when the time is up, the new words that you are on should still be learned, and no others: \(learned(short))")

    // no limit = every word of the deck, once. In a number of minutes it goes round again
    let many = (1...300).map { Word(item_key: "k\($0)", written: "w \($0)", meaning: "m \($0)") }
    var long = Game(WordDeck(key: "all", label: "Everything", count: 300, next_at: nil, rounds: stride(from: 0, to: 300, by: 5).map { Array(many[$0..<$0 + 5]) }), "vi", at: t), seen: [Word] = []
    func one(_ g: inout Game) { let x = g.meanings.first { !g.matched.contains($0.item_key) }!; seen.append(x); _ = g.tap(.meaning, x, at: t); _ = g.tap(.written, x, at: t); g.refill() }
    while !long.finished, seen.count < 400 { one(&long) }
    need(seen.count == 300 && Set(seen.map(\.item_key)).count == 300 && long.progress == 1, "a game without a limit should bring every word once: \(seen.count)")
    seen = []; var timed = Game(WordDeck(key: "weak", label: "Weak words", count: 2, next_at: nil, rounds: [Array(many[0..<5])]), "vi", minutes: 3, spare: many, at: t)
    for _ in 0..<200 { let was = timed.meanings; one(&timed); need(Set(timed.meanings.map(\.item_key)).count == 5 && !timed.finished && (timed.meanings == was || timed.meanings.contains { !was.contains($0) }), "a game against the clock should not run out of words") }
    var open = timed   // left alone after its last tap
    for s in [90.0, 170] { _ = timed.tap(.meaning, timed.meanings[0], at: t + s) }
    timed.timeUp(); need(read(timed.body)["limit_seconds"] as? Int == 180 && read(timed.body)["active_seconds"] as? Int == 180 && timed.pairs == 200, "a game against the clock should be sent with its time: \(read(timed.body))")
    _ = open.tap(.meaning, open.meanings[0], at: t + 40); need(open.due == t + 160 && !open.out() && open.paused && open.due == nil, "two minutes after the last tap the clock should rest")
    _ = open.tap(.meaning, open.meanings[1], at: t + 5000); need(!open.paused && open.seconds == 40 && open.time!.upperBound == t + 5140 && open.due == t + 5120, "the next tap should go on from the last one: \(open.seconds) \(open.time!)")
    _ = open.tap(.meaning, open.meanings[0], at: t + 5060); need(open.due == t + 5140 && open.out() && !open.paused, "a clock that runs out before two minutes are over should not rest")
    open.timeUp(); need(read(open.body)["limit_seconds"] as? Int == 180 && read(open.body)["active_seconds"] as? Int == 100, "when you left before the time was up, it should count up to your last tap: \(read(open.body))")
    need(spoken("[place] + ở đâu…?") == "ở đâu ?", "signs in a word should not be said: \(spoken("[place] + ở đâu…?"))")

    let folder = URL.temporaryDirectory.appending(path: "practice-\(UUID())"), file = folder.appending(path: "practice.json"); defer { try? FileManager.default.removeItem(at: folder) }
    var log: [String] = [], down = false, ill = false, valid = "", token = 0, taken: [String] = []
    func pretend(_ p: Practice) {
        p.kept.quiet = true   // a check makes no sound
        p.browse = { page in
            let q = URLComponents(url: page, resolvingAgainstBaseURL: false)!.queryItems!, get = { n in q.first { $0.name == n }?.value ?? "" }
            need(page.host() == "mcp.datahashira.com" && get("scope") == "practice" && get("redirect_uri") == Practice.back && get("code_challenge").count == 43 && get("client_id") == "me", "the browser gets the wrong page: \(page)")
            return URL(string: "\(Practice.back)?code=c%2B1&state=\(get("state"))&iss=x")!
        }
        p.send = { r in
            let path = r.url!.path(), body = String(decoding: r.httpBody ?? Data(), as: UTF8.self); log.append(path)
            if down { throw URLError(.notConnectedToInternet) }
            switch path {
            case "/register": return (Data(#"{"client_id":"me"}"#.utf8), 201)
            case "/token":
                guard body.contains("code=c%2B1") && body.contains("code_verifier=") || !valid.isEmpty && body.contains("refresh_token=\(valid)&") else { return (Data(#"{"error":"invalid_grant"}"#.utf8), 400) }
                token += 1; valid = "r\(token)"; return (Data(#"{"access_token":"a\#(token)","refresh_token":"\#(valid)","expires_in":3600}"#.utf8), 200)
            case "/practice", "/practice/games":
                guard r.value(forHTTPHeaderField: "Authorization") == "Bearer a\(token)" else { return (Data(), 401) }
                if ill, path == "/practice/games" { return (Data(), 500) }
                if path == "/practice/games" { taken.append(read(r.httpBody)["id"] as! String); return (Data(#"{"words_added":0,"moved_up":3,"moved_down":1,"resting":0,"today_seconds":65}"#.utf8), 200) }
                return (Data(#"{"language":{"code":"xx","name":"X"},"languages":[],"decks":[{"key":"all","label":"Everything","count":2,"next_at":null,"rounds":[[{"item_key":"a","written":"a","meaning":"A"},{"item_key":"b","written":"b","meaning":"B"}]]},{"key":"due","label":"Due now","count":0,"next_at":1.8e12,"rounds":[]}]}"#.utf8), 200)
            default: return (Data(), 404)
            }
        }
    }
    func wait(_ act: @escaping () async -> Void) { var done = false; Task { await act(); done = true }; let limit = Date() + 10; while !done { RunLoop.main.run(until: Date() + 0.005); need(Date() < limit, "the practice widget does not come to an end") } }
    func play(_ p: Practice) { p.start(p.dealt!.decks[0]); for x in p.game!.meanings { p.tap(.meaning, x); p.tap(.written, x) }; p.stop(); wait { await p.sync() } }

    let p = Practice(file: file); pretend(p)
    wait { await p.sync() }; p.arrived(); need(log.isEmpty, "nothing should be sent before you sign in: \(log)")
    wait { await p.signIn() }
    need(p.signedIn && p.dealt?.decks.count == 2 && p.note.isEmpty && log == ["/register", "/token", "/practice"], "signing in should bring the decks: \(log) \(p.note)")
    need((try? FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions]) as? Int == 0o600, "others can read the file with your sign-in")
    p.start(p.dealt!.decks[1]); need(p.game == nil, "an empty deck should not start")
    play(p); need(p.end?.saved?.text == "3 moved up, 1 moved down" && taken.count == 1 && p.kept.games.isEmpty && p.next?.key == "all", "a finished game should be saved, and the next one ready: \(p.note)")
    ill = true; play(p); need(p.kept.games.count == 1 && !p.note.isEmpty && p.next != nil, "a game that the server can't save should wait, and not hold up the next one")
    ill = false; wait { await p.sync() }; need(taken.count == 2 && p.kept.games.isEmpty && p.note.isEmpty, "it should be sent the next time")
    down = true; play(p); need(p.end?.saved == nil && !p.note.isEmpty && p.signedIn, "without a network it should say so")
    down = false; let q = Practice(file: file); pretend(q); wait { await q.sync() }   // the widgets start again
    need(taken.count == 3 && q.kept.games.isEmpty && q.dealt != nil, "a game from before should be sent when the network is back: \(taken)")
    q.limit(1); need(Practice(file: file).kept.minutes == 1, "it should remember how long you play")
    q.start(q.dealt!.decks[0]); let on = q.game!, x = on.meanings[0]; q.tap(.meaning, x); q.tap(.written, x); q.timeUp(UUID()); need(q.game?.id == on.id && on.time != nil, "only its own time should end a game")
    q.timeUp(on.id); wait { await q.sync() }; need(q.game == nil && q.end?.saved != nil && q.best && taken.count == 4, "when the time is up the game should end and be saved")
    func soon(_ what: String, _ yes: () -> Bool) { let limit = Date() + 5; while !yes() { RunLoop.main.run(until: Date() + 0.005); need(Date() < limit, what) } }
    let real = Game.idle; Game.idle = 0.05; q.start(q.dealt!.decks[0]); let z = q.game!.meanings[0]
    soon("a clock should rest when nobody plays") { q.game?.paused == true }; q.tap(.meaning, z); need(q.game!.paused == false, "a tap should wake it"); soon("and it should rest again") { q.game?.paused == true }
    Game.idle = real; q.game = Game(q.dealt!.decks[0], "xx", minutes: 1, at: Date() - 59.9); need(!q.game!.paused, "a new game should not rest"); soon("a clock should run out by itself") { q.game == nil }; wait { await q.sync() }
    try! Data(#"{"client":"me","refresh":"r","quiet":true,"games":[]}"#.utf8).write(to: folder.appending(path: "old.json")); need(Practice(file: folder.appending(path: "old.json")).signedIn, "an update should not sign you out")
    token = 9; log = []; wait { await q.sync() }; need(q.signedIn && log == ["/practice", "/token", "/practice"], "a token that the server does not know any more should be replaced: \(log)")
    valid = ""; token = 20; wait { await q.sync() }; need(!q.signedIn && !Practice(file: file).signedIn && !q.note.isEmpty, "when the server has signed you out, it should ask you to sign in")
}
/// One of each page, with made-up counts, for the theme's pictures. The first is the one that the Themes app shows.
@MainActor func practicePages() -> [(name: String, p: Practice)] {
    let some = [("chào", "hello"), ("cảm ơn", "thank you"), ("nước", "water"), ("bao nhiêu tiền?", "how much is it?"), ("ngon", "delicious, tasty"), ("đi", "to go")].map { Word(item_key: $0.0, written: $0.0, meaning: $0.1) }
    func deck(_ key: String, _ label: String, _ n: Int, _ rounds: [[Word]]) -> WordDeck { WordDeck(key: key, label: label, count: n, next_at: nil, rounds: rounds) }
    let set = [Array(some[0..<5]), Array(some[1...])], vi = Dealt.Language(code: "vi", name: "Vietnamese")
    let decks = [deck("smart", "Smart practice", 24, set), deck("due", "Due now", 18, set), deck("weak", "Weak words", 0, []), deck("learn", "Learn new words", 940, [set[0]]), deck("all", "Everything", 312, set)]
    func page(_ change: (Practice) -> Void) -> Practice { let p = Practice(file: nil); p.kept.refresh = "x"; p.dealt = Dealt(language: vi, languages: [vi], decks: decks); change(p); return p }
    let saved = Saved(words_added: 0, moved_up: 8, moved_down: 1, resting: 1, no_longer_weak: nil, today_seconds: 725)
    func played(_ g: Game) -> Game { var g = g; for x in g.meanings.prefix(2) { _ = g.tap(.meaning, x); _ = g.tap(.written, x) }; _ = g.tap(.meaning, g.meanings[2]); return g }
    func done(_ g: Game) -> Game { var g = g; if !g.learning { _ = g.tap(.meaning, some[1]); _ = g.tap(.written, some[3]) }; while !g.finished { for x in g.meanings { _ = g.tap(.meaning, x); _ = g.tap(.written, x) }; g.next() }; return g }
    return [("", page { _ in }), ("-door", page { $0.kept.refresh = "" }),
            ("-board", page { let g = played(Game(decks[0], "vi")); $0.game = g; $0.lit = (["meaning\(g.meanings[3].item_key)", "written\(g.meanings[4].item_key)"], true) }), ("-learn", page { $0.game = Game(decks[3], "vi") }), ("-timed", page { $0.game = played(Game(decks[0], "vi", minutes: 3)) }), ("-paused", page { var g = played(Game(decks[0], "vi", minutes: 3)); _ = g.out(); $0.game = g }),
            ("-result", page { $0.end = (done(Game(decks[0], "vi")), saved) }), ("-learned", page { $0.end = (done(Game(decks[3], "vi")), Saved(words_added: 5, moved_up: 0, moved_down: 0, resting: 0, no_longer_weak: 0, today_seconds: 725)) }),
            ("-offline", page { $0.dealt = nil; $0.note = "Can't reach your words right now" })]
}
