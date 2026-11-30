import Foundation

/* ——— الشبكة: كاش بالذاكرة لمدّة ttl + نسخة على القرص تنعرض إذا النت انقطع ——— */
enum Net {
    static let SITE = "https://premium.dawwirli.watch"
    static var API: String { SITE + "/90min/api" }
    static let ESPN = "https://site.api.espn.com/apis"
    private static var mem: [String: (Date, Data)] = [:]
    private static let lock = NSLock()
    private static let dir: URL = {
        let d = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("net")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }()
    private static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 15
        c.httpAdditionalHeaders = ["User-Agent": "N90-iOS/" + APPV, "Accept-Language": "ar"]
        return URLSession(configuration: c)
    }()

    private static func file(_ u: String) -> URL {
        var h: UInt64 = 1469598103934665603
        for b in u.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return dir.appendingPathComponent(String(h, radix: 16))
    }

    private static func fetch(_ u: String) async throws -> Data {
        guard let url = URL(string: u) else { throw URLError(.badURL) }
        let (d, r) = try await session.data(from: url)
        if let h = r as? HTTPURLResponse, !(200...299).contains(h.statusCode) { throw URLError(.badServerResponse) }
        return d
    }

    static func data(_ u: String, ttl: TimeInterval = 30) async throws -> Data {
        lock.lock(); let hit = mem[u]; lock.unlock()
        if let hit, Date().timeIntervalSince(hit.0) < ttl { return hit.1 }
        do {
            var d: Data
            do { d = try await fetch(u) } catch {
                if u.hasPrefix(API) { d = try await fetch(ESPN + u.dropFirst(API.count)) } else { throw error }
            }
            lock.lock(); let same = mem[u]?.1 == d; mem[u] = (Date(), d); lock.unlock()
            if !same { try? d.write(to: file(u)) }
            return d
        } catch {
            if let old = try? Data(contentsOf: file(u)) { return old }
            throw error
        }
    }

    static func json(_ u: String, ttl: TimeInterval = 30) async throws -> [String: Any] {
        let d = try await data(u, ttl: ttl)
        guard let j = try JSONSerialization.jsonObject(with: d) as? [String: Any] else { throw URLError(.cannotParseResponse) }
        return j
    }
}

/* ——— مساعدات JSON ——— */
typealias J = [String: Any]
extension Dictionary where Key == String, Value == Any {
    func s(_ k: String) -> String {
        if let v = self[k] as? String { return v }
        if let v = self[k] as? NSNumber { return v.stringValue }
        return ""
    }
    func o(_ k: String) -> J? { self[k] as? J }
    func a(_ k: String) -> [J] { self[k] as? [J] ?? [] }
    func b(_ k: String) -> Bool { (self[k] as? Bool) ?? ((self[k] as? NSNumber)?.boolValue ?? false) }
}

/* ——— البطولات (نفس ترتيب الموقع) ——— */
let LEAGUES: [(String, String)] = [
    ("uefa.champions", "دوري أبطال أوروبا"), ("eng.1", "الدوري الإنجليزي"), ("esp.1", "الدوري الإسباني"),
    ("ita.1", "الدوري الإيطالي"), ("ger.1", "الدوري الألماني"), ("fra.1", "الدوري الفرنسي"),
    ("ksa.1", "دوري روشن السعودي"), ("uefa.europa", "الدوري الأوروبي"), ("uefa.europa.conf", "دوري المؤتمر الأوروبي"),
    ("afc.champions", "دوري أبطال آسيا للنخبة"), ("caf.champions", "دوري أبطال أفريقيا"), ("esp.copa_del_rey", "كأس ملك إسبانيا"),
    ("eng.fa", "كأس الاتّحاد الإنجليزي"), ("eng.league_cup", "كأس الرابطة الإنجليزيّة"), ("ita.coppa_italia", "كأس إيطاليا"),
    ("ger.dfb_pokal", "كأس ألمانيا"), ("fra.coupe_de_france", "كأس فرنسا"), ("fifa.world", "كأس العالم"),
    ("fifa.friendly", "مباريات وديّة دوليّة"),
]
private let LNAME_AR: [String: String] = Dictionary(uniqueKeysWithValues: LEAGUES)
private let LNAME_EN: [String: String] = [
    "uefa.champions": "Champions League", "eng.1": "Premier League", "esp.1": "LaLiga",
    "ita.1": "Serie A", "ger.1": "Bundesliga", "fra.1": "Ligue 1",
    "ksa.1": "Saudi Pro League", "uefa.europa": "Europa League", "uefa.europa.conf": "Conference League",
    "afc.champions": "AFC Champions League Elite", "caf.champions": "CAF Champions League", "esp.copa_del_rey": "Copa del Rey",
    "eng.fa": "FA Cup", "eng.league_cup": "EFL Cup", "ita.coppa_italia": "Coppa Italia",
    "ger.dfb_pokal": "DFB-Pokal", "fra.coupe_de_france": "Coupe de France", "fifa.world": "World Cup",
    "fifa.friendly": "International Friendlies",
]
/* 2.7.0: اسم البطولة حسب لغة التطبيق (محسوب كلّ مرّة حتى يتبدّل وقت تبديل اللغة) */
var LNAME: [String: String] { Lang.en ? LNAME_EN : LNAME_AR }
let LPRIO: [String: Int] = Dictionary(uniqueKeysWithValues: LEAGUES.enumerated().map { ($0.element.0, $0.offset) })
let TABLES = ["eng.1", "esp.1", "ita.1", "ger.1", "fra.1", "ksa.1", "uefa.champions"]
@MainActor var LLOGO: [String: String] = [:]

struct Side: Hashable { var id, name, en, logo, score: String; var win: Bool; var color = ""; var alt = "" }
struct Match: Identifiable, Hashable {
    var id, slug: String; var date: Date; var state, sname, clock, detail: String; var h, a: Side; var venue: String
}

/* ——— الأسماء العربيّة للأندية من teams.js بالموقع ——— */
enum Teams {
    static var map: [String: String] = [:]
    static func load() async {
        guard let d = try? await Net.data(Net.SITE + "/90min/teams.js", ttl: 86400), let t = String(data: d, encoding: .utf8) else { return }
        guard let rx = try? NSRegularExpression(pattern: #"'((?:[^'\\]|\\.)+)'\s*:\s*'((?:[^'\\]|\\.)+)'"#) else { return }
        var m: [String: String] = [:]
        let ns = t as NSString
        for r in rx.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
            m[ns.substring(with: r.range(at: 1)).replacingOccurrences(of: "\\'", with: "'")] = ns.substring(with: r.range(at: 2))
        }
        map = m
    }
    static func ar(_ t: J?) -> String {
        guard let t else { return "" }
        let dn = t.s("displayName"), n = t.s("name"), sn = t.s("shortDisplayName")
        if Lang.en { return sn.isEmpty ? (dn.isEmpty ? n : dn) : sn }     // 2.7.0: بالإنكليزي اسم ESPN نفسه
        return map[dn] ?? map[n] ?? map[sn] ?? (sn.isEmpty ? dn : sn)
    }
}

func img(_ u: String?, _ w: Int = 96) -> String {
    guard let u, !u.isEmpty else { return "" }
    guard let r = u.range(of: #"^https?://a\.espncdn\.com/(i/.+?\.png)"#, options: [.regularExpression, .caseInsensitive]) else { return u }
    let path = u[r].replacingOccurrences(of: #"^https?://a\.espncdn\.com/"#, with: "", options: .regularExpression)
    return "https://a.espncdn.com/combiner/i?img=/\(path)&w=\(w)&h=\(w)"
}

private let ISO: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; return f }()
private func iso(_ s: String) -> Date { ISO.date(from: String(s.prefix(16))) ?? .distantPast }

private func side(_ x: J?) -> Side {
    let t = x?.o("team") ?? [:]
    var score = ""
    if let sc = x?["score"] as? J { score = sc.s("displayValue") } else if let x { score = x.s("score") }
    var logo = t.s("logo"); if logo.isEmpty { logo = t.a("logos").first?.s("href") ?? "" }
    return Side(id: t.s("id"), name: Teams.ar(t), en: t.s("displayName"), logo: img(logo), score: score, win: x?.b("winner") ?? false, color: t.s("color"), alt: t.s("alternateColor"))
}

func parseEvent(_ e: J, _ slug: String) -> Match {
    let c = e.a("competitions").first ?? e
    let cs = c.a("competitors")
    var H = cs.first { $0.s("homeAway") == "home" }, A = cs.first { $0.s("homeAway") == "away" }
    if H == nil, cs.count > 0 { H = cs[0] }
    if A == nil, cs.count > 1 { A = cs[1] }
    let st = c.o("status") ?? e.o("status") ?? [:]
    let ty = st.o("type") ?? [:]
    let ds = e.s("date").isEmpty ? c.s("date") : e.s("date")
    let state = ty.s("state").isEmpty ? "pre" : ty.s("state")
    return Match(id: e.s("id"), slug: slug, date: iso(ds), state: state, sname: ty.s("name"), clock: st.s("displayClock"),
                 detail: ty.s("shortDetail"), h: side(H), a: side(A), venue: c.o("venue")?.s("fullName") ?? "")
}

/* حالة المباراة: نوع (live/ft/pre/off) + نصّ */
func status(_ m: Match) -> (String, String) {
    func has(_ p: String, _ s: String) -> Bool { s.range(of: p, options: .regularExpression) != nil }
    if m.sname.contains("POSTPONED") { return ("off", L("مؤجّلة", "Postponed")) }
    if has("CANCEL|ABANDON|FORFEIT", m.sname) { return ("off", L("ملغاة", "Cancelled")) }
    if m.state == "in" {
        if m.sname.contains("HALFTIME") { return ("live", L("استراحة", "HT")) }
        if has("SHOOTOUT|PENALTY", m.sname) { return ("live", L("ركلات الترجيح", "Penalties")) }
        return ("live", (!m.clock.isEmpty && m.clock != "0'") ? m.clock : L("مباشر", "Live"))
    }
    if m.state == "post" { return ("ft", isAET(m) ? L("انتهت بعد الإضافيّ", "AET") : L("انتهت", "FT")) }
    return ("pre", hm(m.date))
}
/* انتهت بعد الوقت الإضافيّ/الترجيح؟ (من بيانات المباراة، مو من النصّ المعروض) */
func isAET(_ m: Match) -> Bool { (m.sname + " " + m.detail).range(of: "AET|PEN|EXTRA|SHOOTOUT", options: .regularExpression) != nil }

let AR = Locale(identifier: "ar@numbers=latn")
func hm(_ d: Date) -> String {
    let c = Calendar.current.dateComponents([.hour, .minute], from: d)
    let h24 = c.hour ?? 0, h = h24 % 12 == 0 ? 12 : h24 % 12
    return String(format: "%d:%02d %@", h, c.minute ?? 0, h24 < 12 ? L("ص", "AM") : L("م", "PM"))
}
func dayStart(_ off: Int) -> Date { Calendar.current.date(byAdding: .day, value: off, to: Calendar.current.startOfDay(for: Date()))! }
private func ymd(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd"; return f.string(from: d) }
func fmt(_ d: Date, _ p: String) -> String { let f = DateFormatter(); f.locale = Lang.locale; f.dateFormat = p; return f.string(from: d) }
func dayLabel(_ off: Int) -> String {
    switch off { case 0: return L("اليوم", "Today"); case -1: return L("أمس", "Yesterday"); case 1: return L("باچر", "Tomorrow"); default: return fmt(dayStart(off), "EEE d") }
}
func dayLong(_ d: Date) -> String { fmt(d, "EEEE d MMMM") }

/* مباريات يوم: أيّام ESPN بتوقيت أمريكا، فنجيب يومنا واليوم اللي قبله ونفلتر حسب يومنا المحلّي */
/* 2.3.0: كانت كلّها على الخيط الرئيسيّ (@MainActor) فتحليل ~38 ردّ كان يعلّگ التمرير وقت التحديث؛ هسّه بالخلفيّة */
private func fetchDayOne(_ days: [String], _ ttl: TimeInterval) async -> [(String, [J]?, String)]? {
    let site = Net.SITE
    let want: Set<String> = Set(LEAGUES.map { $0.0 })
    let parts: [[(String, [J]?, String)]?] = await withTaskGroup(of: [(String, [J]?, String)]?.self) { g in
        for day in days {
            g.addTask {
                guard let j = try? await Net.json("\(site)/90min/social/sb?d=\(day)", ttl: ttl) else { return nil }
                guard let lg = j["lg"] as? [String: Any] else { return nil }
                if lg.isEmpty && !((j["fail"] as? [Any]) ?? []).isEmpty { return nil }
                var out: [(String, [J]?, String)] = []
                for (k, v) in lg {
                    guard want.contains(k), let L = v as? J else { continue }
                    let evs = L["events"] as? [J]
                    out.append((k, evs, L.s("logo")))
                }
                return out
            }
        }
        var all: [[(String, [J]?, String)]?] = []
        for await r in g { all.append(r) }
        return all
    }
    var merged: [(String, [J]?, String)] = []
    var ok = false
    for p in parts { if let p { ok = true; merged.append(contentsOf: p) } }
    return ok ? merged : nil
}

func fetchDay(_ off: Int) async throws -> [Match] {
    let d = dayStart(off), dEnd = d.addingTimeInterval(86400)
    let days = [ymd(dayStart(off - 1)), ymd(d)]
    let ttl: TimeInterval = off == 0 ? 15 : 120
    let api = Net.API
    // 2.6.0: اليوم كلّه بطلب واحد من السيرفر (قبل ~38 طلب وننتظر أبطأها)؛ إذا فشل نرجع للطريقة القديمة
    let one = await fetchDayOne(days, ttl)
    let res: [(String, [J]?, String)] = one != nil ? one! : await withTaskGroup(of: (String, [J]?, String).self) { g in
        for (slug, _) in LEAGUES { for day in days {
            g.addTask {
                guard let j = try? await Net.json("\(api)/site/v2/sports/soccer/\(slug)/scoreboard?dates=\(day)", ttl: ttl) else { return (slug, nil, "") }
                return (slug, j.a("events"), j.a("leagues").first?.a("logos").first?.s("href") ?? "")
            }
        } }
        var out: [(String, [J]?, String)] = []
        for await r in g { out.append(r) }
        return out
    }
    if res.allSatisfy({ $0.1 == nil }) { throw URLError(.notConnectedToInternet) }
    let logos = res.filter { !$0.2.isEmpty }.map { ($0.0, img($0.2)) }
    await MainActor.run { for (k, v) in logos { LLOGO[k] = v } }
    var seen = Set<String>(), all: [Match] = []
    for (slug, evs, _) in res {
        for e in evs ?? [] {
            let m = parseEvent(e, slug)
            let inDay = m.date >= d && m.date < dEnd
            let carry = off == 0 && m.date < d && (m.state == "in" || Date().timeIntervalSince(m.date) < 4 * 3600)
            if (inDay || carry) && seen.insert(m.id).inserted { all.append(m) }
        }
    }
    return all.sorted { $0.date < $1.date }
}

/* ——— تفاصيل المباراة ——— */
struct Ev: Hashable { var min, kind: String; var home: Bool; var who, extra: String; var ids: [String] = []; var og = false; var clip = ""; var pen = false; var assist = "" }
struct Stat: Hashable { var label, h, a: String; var hv, av: Double }
struct Player: Hashable { var num, name, pos: String; var starter: Bool; var place: Int; var id = ""; var short = ""; var subIn = false }
struct Lineup { var formation: String; var players: [Player] }
struct Detail { var m: Match; var events: [Ev]; var stats: [Stat]; var home, away: Lineup?; var mom: Mom? = nil; var h2h: H2h? = nil; var form: [FormT] = []; var raw: [String: (String, String)] = [:] }
/* 2.5: ضغط المباراة — وزن التسديدات/الركنيّات/الأهداف كلّ ٥ دقايق (نفس الموقع) */
struct Mom { var h, a: [Double]; var goals: [(Double, Bool)]; var nb: Int }
private let MOMW: [String: Double] = ["shot-on-target": 3, "shot-off-target": 1.5, "shot-blocked": 1.2, "shot-hit-woodwork": 2.5, "corner-awarded": 1,
    "penalty---scored": 5, "penalty---saved": 3, "penalty---missed": 2]
private func jnum(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap { Double($0) } }
func momOf(_ d: J, _ comp: J, _ state: String) -> Mom? {
    let cm = d.a("commentary")
    if state == "pre" || cm.count < 15 { return nil }
    var side: [String: Bool] = [:]
    for c in comp.a("competitors") { guard let t = c.o("team") else { continue }; let home = c.s("homeAway") == "home"
        for k in ["displayName", "shortDisplayName", "name"] { let n = t.s(k); if !n.isEmpty { side[n.lowercased()] = home } } }
    var H: [Int: Double] = [:], A: [Int: Double] = [:], G: [(Double, Bool)] = [], last = 0, n = 0
    for x in cm {
        guard let pl = x.o("play") else { continue }
        let ty = pl.o("type")?.s("type") ?? ""; let isG = ty.contains("goal") && !ty.contains("own")
        guard let w = isG ? 5 : MOMW[ty] else { continue }
        guard let home = side[(pl.o("team")?.s("displayName") ?? "").lowercased()] else { continue }
        let per = Int(pl.o("period")?.s("number") ?? "") ?? 1
        let raw = (jnum(x.o("time")?["value"]) ?? jnum(pl.o("clock")?["value"]) ?? 0) / 60
        let mn = per == 1 ? min(raw, 47) : per == 2 ? max(45, min(raw, 97)) : min(raw, 125)
        let k = min(Int(mn / 5), 24)
        if home { H[k, default: 0] += w } else { A[k, default: 0] += w }
        n += 1; last = max(last, k); if isG { G.append((mn, home)) }
    }
    if n < 8 { return nil }
    let nb = max(18, last + 1)
    func sm(_ o: [Int: Double]) -> [Double] {
        var r: [Double] = []
        for i in 0..<nb {
            let p: Double = o[i - 1] ?? 0, c: Double = o[i] ?? 0, n: Double = o[i + 1] ?? 0
            r.append(p * 0.25 + c * 0.5 + n * 0.25)
        }
        return r
    }
    return Mom(h: sm(H), a: sm(A), goals: G, nb: nb)
}

private var STATS: [(String, String)] { [
    ("possessionPct", L("الاستحواذ", "Possession")), ("totalShots", L("التسديدات", "Shots")), ("shotsOnTarget", L("على المرمى", "Shots on target")), ("wonCorners", L("الركنيات", "Corners")),
    ("foulsCommitted", L("الأخطاء", "Fouls")), ("offsides", L("التسلّل", "Offsides")), ("yellowCards", L("إنذارات", "Yellow cards")), ("redCards", L("طرد", "Red cards")), ("saves", L("تصدّيات", "Saves")),
    ("totalPasses", L("التمريرات", "Passes")), ("accuratePasses", L("تمريرات صحيحة", "Accurate passes")),
] }

func fetchDetail(_ slug: String, _ id: String) async throws -> Detail {
    let d = try await Net.json("\(Net.API)/site/v2/sports/soccer/\(slug)/summary?event=\(id)", ttl: 15)
    let comp = d.o("header")?.a("competitions").first ?? [:]
    let m = parseEvent(["id": id, "date": comp.s("date"), "competitions": [comp]], slug)
    let hid = m.h.id
    var evs: [Ev] = []
    for e in d.a("keyEvents") {
        let ty = e.o("type")?.s("type") ?? ""
        let kind: String
        if e.b("scoringPlay") || ty.contains("goal") { kind = "goal" }
        else if ty == "yellow-card" { kind = "yellow" } else if ty == "red-card" { kind = "red" } else if ty == "substitution" { kind = "sub" } else { continue }
        let names = e.a("participants").map { $0.o("athlete")?.s("displayName") ?? "" }
        let ids = e.a("participants").map { $0.o("athlete")?.s("id") ?? "" }
        var extra = ""
        let pen = kind == "goal" && !ty.contains("own") && ty.contains("penalty")
        let assist = kind == "goal" && !ty.contains("own") && !ty.contains("penalty") && names.count > 1 ? names[1] : ""
        if kind == "goal" { extra = ty.contains("own") ? L("هدف عكسي", "Own goal") : pen ? L("ركلة جزاء", "Penalty") : !assist.isEmpty ? L("صناعة \(assist)", "Assist: \(assist)") : "" }
        if kind == "sub", names.count > 1 { extra = L("طلع \(names[1])", "Off: \(names[1])") }
        evs.append(Ev(min: e.o("clock")?.s("displayValue") ?? "", kind: kind, home: e.o("team")?.s("id") == hid, who: names.first ?? e.s("shortText"), extra: extra, ids: ids, og: ty.contains("own"), pen: pen, assist: assist))
    }
    evs = withClips(d, evs)
    let bt = d.o("boxscore")?.a("teams") ?? []
    func teamStats(_ tid: String) -> [String: String] {
        guard let t = bt.first(where: { $0.o("team")?.s("id") == tid }) else { return [:] }
        var r: [String: String] = [:]; for s in t.a("statistics") { r[s.s("name")] = s.s("displayValue") }; return r
    }
    let hs = teamStats(hid), asx = teamStats(m.a.id)
    let stats: [Stat] = STATS.compactMap { k, n in
        guard let h = hs[k], let a = asx[k] else { return nil }
        let hv = Double(h.replacingOccurrences(of: "%", with: "")) ?? 0, av = Double(a.replacingOccurrences(of: "%", with: "")) ?? 0
        return k == "possessionPct" ? Stat(label: n, h: "\(Int(hv.rounded()))%", a: "\(Int(av.rounded()))%", hv: hv, av: av) : Stat(label: n, h: h, a: a, hv: hv, av: av)
    }
    func lineup(_ tid: String) -> Lineup? {
        guard let r = d.a("rosters").first(where: { $0.o("team")?.s("id") == tid }) else { return nil }
        let pl = r.a("roster").map { p -> Player in
            let a = p.o("athlete") ?? [:]
            let dn = a.s("displayName"); var ln = a.s("lastName"); if ln.isEmpty { ln = dn.components(separatedBy: " ").last ?? dn }
            if ln.count > 13 { let sn = a.s("shortName"); if !sn.isEmpty { ln = sn } }
            return Player(num: p.s("jersey"), name: dn, pos: p.o("position")?.s("abbreviation") ?? "",
                   starter: p.b("starter"), place: (p["formationPlace"] as? NSNumber)?.intValue ?? Int(p.s("formationPlace")) ?? 99,
                   id: a.s("id"), short: ln, subIn: p.b("subbedIn"))
        }
        if pl.isEmpty { return nil }
        return Lineup(formation: r.s("formation"), players: pl.sorted { a, b in
            if a.starter != b.starter { return a.starter }
            return (a.starter ? a.place : 99) < (b.starter ? b.place : 99)
        })
    }
    var raw: [String: (String, String)] = [:]
    for k in ["possessionPct", "shotsOnTarget", "totalShots"] { if let h = hs[k], let a = asx[k] { raw[k] = (h, a) } }
    return Detail(m: m, events: evs, stats: stats, home: lineup(hid), away: lineup(m.a.id), mom: momOf(d, comp, m.state), h2h: h2hOf(d, m), form: formOf(d), raw: raw)
}

/* ——— الترتيب ——— */
struct Row: Identifiable, Hashable { var id, name, logo, rank, gp, w, d, l, gd, pts, zone: String }
struct TGroup: Identifiable { var name: String; var rows: [Row]; var id: String { name + (rows.first?.id ?? "") } }

func fetchTable(_ slug: String) async throws -> [TGroup] {
    let d = try await Net.json("\(Net.API)/v2/sports/soccer/\(slug)/standings", ttl: 300)
    let ch = d.a("children")
    let groups = ch.isEmpty ? [d] : ch
    return groups.map { g in
        let rows: [Row] = (g.o("standings")?.a("entries") ?? []).map { e in
            var S: [String: String] = [:]
            for s in e.a("stats") { let k = s.s("name").isEmpty ? s.s("type") : s.s("name"); S[k] = s.s("displayValue").isEmpty ? s.s("value") : s.s("displayValue") }
            let t = e.o("team")
            return Row(id: t?.s("id") ?? "", name: Teams.ar(t), logo: img(t?.a("logos").first?.s("href")), rank: S["rank"] ?? "", gp: S["gamesPlayed"] ?? "",
                       w: S["wins"] ?? "", d: S["ties"] ?? "", l: S["losses"] ?? "", gd: S["pointDifferential"] ?? "", pts: S["points"] ?? "", zone: e.o("note")?.s("color") ?? "")
        }.sorted { (Int($0.rank) ?? 99) < (Int($1.rank) ?? 99) }
        return TGroup(name: g.s("name"), rows: rows)
    }
}

/* ——— الأخبار (RSS عربيّ عبر الموقع) + قارئ الخبر ——— */
struct News: Identifiable, Hashable { var t, u, d, im: String; var at: Date; var src: String; var id: String { u } }
let NSRC: [(String, String)] = [("sky", "سكاي نيوز عربية"), ("cnn", "CNN بالعربيّة"), ("rt", "RT عربي")]
private let NSRC_EN: [String: String] = ["sky": "Sky News Arabia", "cnn": "CNN Arabic", "rt": "RT Arabic"]
func srcName(_ k: String) -> String { Lang.en ? (NSRC_EN[k] ?? "") : (NSRC.first { $0.0 == k }?.1 ?? "") }

private final class RSS: NSObject, XMLParserDelegate {
    var out: [News] = []; let src: String
    private var inItem = false, tag = "", cur: [String: String] = [:]
    private static let RFC: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"; return f }()
    init(_ src: String) { self.src = src }
    func parser(_ p: XMLParser, didStartElement n: String, namespaceURI: String?, qualifiedName q: String?, attributes a: [String: String] = [:]) {
        tag = n
        if n == "item" { inItem = true; cur = [:] }
        else if inItem, ["enclosure", "media:content", "media:thumbnail"].contains(n), let u = a["url"], (cur["im"] ?? "").isEmpty { cur["im"] = u }
    }
    func parser(_ p: XMLParser, foundCharacters s: String) { if inItem, ["title", "link", "description", "pubDate"].contains(tag) { cur[tag, default: ""] += s } }
    func parser(_ p: XMLParser, foundCDATA b: Data) { if inItem, let s = String(data: b, encoding: .utf8), ["title", "link", "description", "pubDate"].contains(tag) { cur[tag, default: ""] += s } }
    func parser(_ p: XMLParser, didEndElement n: String, namespaceURI: String?, qualifiedName q: String?) {
        if n == "item" {
            inItem = false
            let desc = cur["description"] ?? ""
            var im = cur["im"] ?? ""
            if im.isEmpty, let r = desc.range(of: #"<img[^>]+src="([^"]+)""#, options: .regularExpression) {
                im = String(desc[r]).replacingOccurrences(of: #"^.*src=""#, with: "", options: .regularExpression).replacingOccurrences(of: "\"", with: "")
            }
            let t = (cur["title"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines), u = (cur["link"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let plain = desc.replacingOccurrences(of: "<[^>]*>", with: " ", options: .regularExpression).replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
            let at = RSS.RFC.date(from: (cur["pubDate"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)) ?? .distantPast
            if !t.isEmpty, u.hasPrefix("https://") { out.append(News(t: t, u: u, d: plain, im: im.hasPrefix("https://") ? im : "", at: at, src: src)) }
        }
        tag = ""
    }
}

func fetchNews() async -> [News] {
    await withTaskGroup(of: [News].self) { g in
        for (k, _) in NSRC {
            g.addTask {
                guard let d = try? await Net.data("\(Net.SITE)/90min/rss/\(k)", ttl: 300) else { return [] }
                let r = RSS(k); let p = XMLParser(data: d); p.delegate = r; p.parse(); return r.out
            }
        }
        var all: [News] = []; for await x in g { all += x }
        return all.sorted { $0.at > $1.at }
    }
}

struct Article { var t, im, by: String; var blocks: [(String, String)] }
func fetchArticle(_ u: String) async throws -> Article {
    let q = u.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? u
    let j = try await Net.json("\(Net.SITE)/90min/read/?u=\(q)", ttl: 3600)
    guard let a = j.o("a") else { throw URLError(.cannotParseResponse) }
    var bl: [(String, String)] = []
    if !a.s("sum").isEmpty { bl.append(("lead", a.s("sum"))) }
    for x in a.a("blocks") {
        if x["p"] != nil { bl.append(("p", x.s("p"))) } else if x["h"] != nil { bl.append(("h", x.s("h"))) } else if x["im"] != nil { bl.append(("im", x.s("im"))) }
    }
    return Article(t: a.s("t"), im: a.s("im"), by: a.s("by"), blocks: bl)
}

func ago(_ t: Date) -> String {
    if t == .distantPast { return "" }
    let m = Int(Date().timeIntervalSince(t) / 60)
    switch m {
    case ..<1: return L("هسّه", "Just now")
    case ..<60: return L("قبل \(m) دقيقة", "\(m)m ago")
    case ..<120: return L("قبل ساعة", "1h ago")
    case ..<1440: return L("قبل \(m / 60) ساعات", "\(m / 60)h ago")
    case ..<2880: return L("أمس", "Yesterday")
    default: return L("قبل \(m / 1440) أيّام", "\(m / 1440)d ago")
    }
}

/* ——— 2.5.2: المواجهات المباشرة + آخر خمس — نفس الموقع ——— */
struct H2g: Hashable { var date: Date; var hn, an: String; var hs, aS: Int }
struct H2h { var w, d, l, gf, ga: Int; var games: [H2g] }
struct FormG: Hashable { var res, opp, logo: String; var away: Bool; var score: String }
struct FormT: Hashable { var name, logo: String; var games: [FormG] }
func h2hOf(_ d: J, _ m: Match) -> H2h? {
    guard let ss = d.a("seasonseries").first(where: { $0.s("type") == "head-to-head" }) else { return nil }
    var L: [(H2g, Bool)] = []
    for e in ss.a("events") {
        if e.s("status") != "post" || e.s("id") == m.id { continue }
        let cs = e.a("competitors")
        guard let H = cs.first(where: { $0.s("homeAway") == "home" }), let A = cs.first(where: { $0.s("homeAway") == "away" }),
              let hs = Int(H.s("score")), let aS = Int(A.s("score")) else { continue }
        func nm(_ c: J) -> String { let id = c.o("team")?.s("id") ?? ""; return id == m.h.id ? m.h.name : id == m.a.id ? m.a.name : Teams.ar(c.o("team")) }
        L.append((H2g(date: iso(e.s("date")), hn: nm(H), an: nm(A), hs: hs, aS: aS), H.o("team")?.s("id") == m.h.id))
    }
    L.sort { $0.0.date > $1.0.date }; L = Array(L.prefix(6))
    if L.isEmpty { return nil }
    var w = 0, dr = 0, l = 0, gf = 0, ga = 0
    for (g, mineHome) in L { let me = mineHome ? g.hs : g.aS, op = mineHome ? g.aS : g.hs; gf += me; ga += op; if me > op { w += 1 } else if me < op { l += 1 } else { dr += 1 } }
    return H2h(w: w, d: dr, l: l, gf: gf, ga: ga, games: L.map { $0.0 })
}
func formOf(_ d: J) -> [FormT] {
    d.a("lastFiveGames").compactMap { t -> FormT? in
        guard let tm = t.o("team") else { return nil }
        let lg = tm.s("logo").isEmpty ? (tm.a("logos").first?.s("href") ?? "") : tm.s("logo")
        let gs = t.a("events").map { e -> FormG in let o = e.o("opponent") ?? [:]
            return FormG(res: e.s("gameResult"), opp: Teams.ar(o), logo: img(o.s("logo")), away: e.s("atVs") == "@", score: e.s("score")) }
        return gs.isEmpty ? nil : FormT(name: Teams.ar(tm), logo: img(lg), games: gs)
    }
}

/* فيديو الهدف بالضبط (2.5.2): كليب OnePlay من ESPN (لاليغا) يرتبط بهدفه — نفس الموقع */
private func fold(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased() }
func withClips(_ d: J, _ evs: [Ev]) -> [Ev] {
    struct V { let src, hay, at: String }
    let V0: [V] = d.a("videos").compactMap { v in
        guard v.o("tracking")?.s("coverageType") == "OnePlay" else { return nil }
        let s = v.o("links")?.o("source"); let hd = s?.o("HD")?.s("href") ?? ""; let src = hd.isEmpty ? (s?.s("href") ?? "") : hd
        guard src.range(of: #"^https://[\w.-]+\.(akamaized\.net|espncdn\.com)/"#, options: .regularExpression) != nil else { return nil }
        return V(src: src, hay: v.s("headline") + " " + v.s("description"), at: v.s("originalPublishDate"))
    }.sorted { $0.at < $1.at }
    let G = evs.indices.filter { evs[$0].kind == "goal" && !evs[$0].og && !evs[$0].who.isEmpty }
    if V0.isEmpty || G.isEmpty { return evs }
    var out: [Int: String] = [:]
    for v in V0 {
        let hay = fold(v.hay); var best: String? = nil; var bi = Int.max
        for g in G {
            let ws = fold(evs[g].who).components(separatedBy: CharacterSet(charactersIn: " -")).filter { $0.count > 2 }
            let i = ws.map { w -> Int in if let r = hay.range(of: w) { return hay.distance(from: hay.startIndex, to: r.lowerBound) }; return Int.max }.min() ?? Int.max
            if i < bi { bi = i; best = evs[g].who }
        }
        guard let b = best else { continue }
        let mine = G.filter { evs[$0].who == b && out[$0] == nil }
        var pick: Int? = nil
        if let r = v.hay.range(of: #"(\d{1,3})'"#, options: .regularExpression) { let mm = v.hay[r].dropLast(); pick = mine.first { String(evs[$0].min.prefix { $0.isNumber }) == mm } }
        if let e = pick ?? mine.first { out[e] = v.src }
    }
    var r = evs; for (i, s) in out { r[i].clip = s }; return r
}
