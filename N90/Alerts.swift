import Foundation
import SwiftUI
import UserNotifications
import BackgroundTasks

/* ——— تنبيهات 2.2 للآيفون ———
   الآيفون ما يسمح لتطبيق (بدون خادم دفع Apple) يبقى شغّال بالخلفيّة، فالتنبيهات على ثلاث طبقات:
   1) مجدولة بالجهاز: قبل المباراة بربع ساعة + صفّارة البداية — توصل دايمًا حتى لو التطبيق مسدود.
   2) والتطبيق مفتوح: نسأل كلّ 25ث ونطلّع الأهداف/الطرد/الاستراحة/النهاية/التشكيلة فورًا.
   3) تحديث بالخلفيّة (iOS يقرّر وقته): نفحص مبارياتك ونطلّع اللي صار. */
let N90_BG = "watch.dawwirli.n90.refresh"

@MainActor
final class Alerts: ObservableObject {
    static let shared = Alerts()
    static var BG: String { N90_BG }

    nonisolated static var KINDS: [(String, String, String)] { [
        ("pre", L("قبل المباراة", "Before kick-off"), L("تذكير قبل البداية بربع ساعة", "Reminder 15 minutes before kick-off")),
        ("line", L("التشكيلة الرسمية", "Confirmed lineups"), L("أوّل ما تنزل، عادةً قبل المباراة بساعة", "As soon as they're out, usually an hour before")),
        ("ko", L("بداية المباراة", "Kick-off"), L("صفّارة البداية", "The opening whistle")),
        ("goal", L("الأهداف", "Goals"), L("اسم اللاعب والدقيقة والنتيجة، وركلات الجزاء الضائعة", "Scorer, minute and score, plus missed penalties")),
        ("var", L("إلغاء هدف", "Disallowed goals"), L("إذا الـVAR لغى هدف ورجعت النتيجة", "When VAR rules out a goal")),
        ("red", L("البطاقات الحمراء", "Red cards"), L("الطرد مع اسم اللاعب", "Sending-offs with the player's name")),
        ("half", L("الاستراحة والشوط الثاني", "Half-time & second half"), L("نتيجة الشوط الأوّل وبداية الثاني", "Half-time score and second-half start")),
        ("ft", L("النتيجة النهائيّة", "Full-time"), L("صفّارة النهاية والفائز", "Final whistle and result")),
    ] }

    struct P: Codable, Identifiable, Hashable { var id, slug: String; var date: Date; var h, a, hl, al, why: String }

    @Published var rev = 0
    @Published private(set) var plan: [P] = []
    @Published var allowed = false
    private let ud = UserDefaults.standard

    init() {
        if let d = ud.data(forKey: "al_plan"), let p = try? JSONDecoder().decode([P].self, from: d) { plan = p }
    }

    func on(_ k: String) -> Bool { (ud.object(forKey: "al_k_" + k) as? Bool) ?? true }
    func set(_ k: String, _ v: Bool) { ud.set(v, forKey: "al_k_" + k); rev += 1; Task { await replan() } }
    var leagues: Set<String> { Set(ud.stringArray(forKey: "al_lg") ?? []) }
    func setLeague(_ s: String, _ v: Bool) {
        var l = leagues; if v { l.insert(s) } else { l.remove(s) }
        ud.set(Array(l), forKey: "al_lg"); rev += 1; Task { await replan() }
    }
    var muted: Set<String> { Set(ud.stringArray(forKey: "al_mute") ?? []) }
    func mute(_ id: String, _ v: Bool = true) {
        var l = muted; if v { l.insert(id) } else { l.remove(id) }
        ud.set(Array(l.suffix(200)), forKey: "al_mute"); rev += 1
        if v { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["pre_" + id, "ko_" + id]) }
        Task { await replan() }
    }

    var anything: Bool { !Store.shared.favs.isEmpty || !Store.shared.reminds.isEmpty || !leagues.isEmpty }

    private func why(_ m: Match) -> String? {
        if muted.contains(m.id) { return nil }
        let f = Store.shared.favs
        if f.contains(m.h.id) { return m.h.name }
        if f.contains(m.a.id) { return m.a.name }
        if Store.shared.reminds.contains(m.id) { return L("مباراة تتابعها", "Match you follow") }
        if leagues.contains(m.slug) { return LNAME[m.slug] ?? "" }
        return nil
    }

    /* ——— الإذن ——— */
    func checkAuth() async {
        let s = await UNUserNotificationCenter.current().notificationSettings()
        allowed = s.authorizationStatus == .authorized || s.authorizationStatus == .provisional || s.authorizationStatus == .ephemeral
    }
    @discardableResult func ask() async -> Bool {
        let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await checkAuth(); if ok { await replan() }
        return ok
    }

    /* ——— الخطّة: مبارياتك اليوم وباچر + جدولة التذكير والبداية بالجهاز ——— */
    private var planning = false
    func replan() async {
        if planning { return }
        planning = true; defer { planning = false }
        let now = Date()
        var list: [P] = []
        if anything {
            if Teams.map.isEmpty { await Teams.load() }
            let a = (try? await fetchDay(0)) ?? [], b = (try? await fetchDay(1)) ?? []
            if a.isEmpty && b.isEmpty && !plan.isEmpty { return }   // النت مقطوع: نخلّي الخطّة القديمة
            var seen = Set<String>()
            for m in a + b where seen.insert(m.id).inserted {
                guard let w = why(m) else { continue }
                if m.state == "post" && now.timeIntervalSince(m.date) > 4 * 3600 { continue }
                if m.sname.contains("POSTPONED") || m.sname.contains("CANCEL") { continue }
                list.append(P(id: m.id, slug: m.slug, date: m.date, h: m.h.name, a: m.a.name, hl: m.h.logo, al: m.a.logo, why: w))
            }
            list.sort { $0.date < $1.date }
        }
        plan = list; rev += 1
        if let d = try? JSONEncoder().encode(list) { ud.set(d, forKey: "al_plan") }
        await schedule(list)
        Alerts.scheduleBG()
    }

    private func schedule(_ list: [P]) async {
        let c = UNUserNotificationCenter.current()
        let pend = await c.pendingNotificationRequests()
        c.removePendingNotificationRequests(withIdentifiers: pend.map { $0.identifier }.filter { $0.hasPrefix("pre_") || $0.hasPrefix("ko_") || !$0.contains("_") })
        await checkAuth()
        guard allowed else { return }
        let now = Date()
        for p in list.filter({ $0.date > now }).prefix(28) {
            if on("pre"), p.date.addingTimeInterval(-900) > now.addingTimeInterval(20) {
                await add("pre_" + p.id, p, L("⏰ تبدأ بعد ربع ساعة", "⏰ Kick-off in 15 minutes"), "\(p.h) × \(p.a)\n\(LNAME[p.slug] ?? "")", at: p.date.addingTimeInterval(-900), sound: "n90_pa.wav")
            }
            if on("ko") {
                await add("ko_" + p.id, p, L("🟢 انطلقت المباراة", "🟢 Kick-off"), "\(p.h) × \(p.a)", at: p.date, sound: "n90_ko.wav")
            }
        }
    }

    private func content(_ p: P, _ title: String, _ body: String, sound: String?) -> UNMutableNotificationContent {
        let n = UNMutableNotificationContent()
        n.title = title; n.body = body
        n.subtitle = LNAME[p.slug] ?? ""
        if let sound, sound != "default" { n.sound = UNNotificationSound(named: UNNotificationSoundName(sound)) } else { n.sound = .default }
        n.threadIdentifier = p.id
        n.categoryIdentifier = "match"
        n.userInfo = ["match": p.id, "slug": p.slug]
        return n
    }

    private func add(_ id: String, _ p: P, _ title: String, _ body: String, at: Date, sound: String?) async {
        let n = content(p, title, body, sound: sound)
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: at)
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
    }

    /* إشعار فوري (أهداف/طرد/…) مع شعار الفريق */
    private func post(_ p: P, _ kind: String, _ title: String, _ body: String, logo: String, sound: String? = nil, key: String = "") async {
        guard on(kind), !muted.contains(p.id), allowed else { return }
        let n = content(p, title, body, sound: sound ?? (kind == "goal" ? "n90_goal2.wav" : kind == "var" ? "n90_var2.wav" : kind == "line" || kind == "red" ? nil : kind == "half" || kind == "ft" ? "n90_end.wav" : "n90_ko.wav"))
        if let a = await attach(logo) { n.attachments = [a] }
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "ev_\(p.id)_\(kind)_\(key)", content: n, trigger: nil))
    }

    private func attach(_ url: String) async -> UNNotificationAttachment? {
        guard !url.isEmpty else { return nil }
        let u = url.replacingOccurrences(of: #"w=\d+&h=\d+"#, with: "w=160&h=160", options: .regularExpression)
        guard let d = try? await Net.data(u, ttl: 86400), d.count > 100 else { return nil }
        let f = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        guard (try? d.write(to: f)) != nil else { return nil }
        return try? UNNotificationAttachment(identifier: "logo", url: f, options: nil)
    }

    func demo() async {
        await checkAuth()
        if !allowed { guard await ask() else { return } }
        let p = P(id: "demo", slug: "", date: Date(), h: L("فريقك", "Your team"), a: L("الخصم", "Opponent"), hl: "", al: "", why: "")
        let n = content(p, L("⚽ هدف! فريقك", "⚽ Goal! Your team"), L("فريقك 2 - 1 الخصم\nهذا تنبيه تجريبي · 90'", "Your team 2 - 1 Opponent\nThis is a test alert · 90'"), sound: "n90_goal2.wav")
        n.subtitle = L("تجربة", "Test"); n.userInfo = [:]
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "demo_" + UUID().uuidString, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: 3, repeats: false)))
    }

    /* ——— المتابعة الحيّة ——— */
    private func st(_ id: String) -> [String: Any]? { ud.dictionary(forKey: "al_s_" + id) }
    private func put(_ id: String, _ o: [String: Any]) { ud.set(o, forKey: "al_s_" + id) }
    func done(_ id: String) -> Bool { (st(id)?["done"] as? Bool) ?? false }

    func active(_ p: P, _ now: Date = Date()) -> Bool {
        let lead: TimeInterval = on("line") ? 75 * 60 : 5 * 60
        return !muted.contains(p.id) && !done(p.id) && now >= p.date.addingTimeInterval(-lead) && now.timeIntervalSince(p.date) < 4 * 3600
    }
    var activeNow: [P] { plan.filter { active($0) } }

    private static let ET: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "America/New_York"); f.dateFormat = "yyyyMMdd"; return f
    }()

    private var ticking = false
    /** دورة وحدة: يجيب النتائج ويطلّع التنبيهات. يرجّع true إذا أكو مباراة حيّة هسّه. */
    @discardableResult func tick() async -> Bool {
        if ticking { return false }
        ticking = true; defer { ticking = false }
        await checkAuth()
        let act = activeNow
        if act.isEmpty { return false }
        var live = false
        for (slug, ps) in Dictionary(grouping: act, by: { $0.slug }) {
            var evs: [String: J] = [:]
            for d in Set(ps.map { Alerts.ET.string(from: $0.date) }) {
                if let j = try? await Net.json("\(Net.API)/site/v2/sports/soccer/\(slug)/scoreboard?dates=\(d)", ttl: 12) {
                    for e in j.a("events") { evs[e.s("id")] = e }
                }
            }
            for p in ps {
                guard let e = evs[p.id] else { continue }
                let m = parseEvent(e, slug)
                let det = e.a("competitions").first?.a("details") ?? []
                await step(p, m, det)
                LiveActs.sync(m)
                if m.state == "in" { live = true }
            }
        }
        rev += 1
        return live
    }

    private func num(_ s: String) -> Int { Int(s) ?? 0 }
    private func score(_ m: Match) -> String { "\(m.h.name) \(num(m.h.score)) - \(num(m.a.score)) \(m.a.name)" }
    private func clk(_ d: J) -> String { d.o("clock")?.s("displayValue") ?? "" }
    private func clv(_ d: J) -> String { d.o("clock")?.s("value") ?? "" }

    private func step(_ p: P, _ m: Match, _ det: [J]) async {
        let now = Date()
        let keys: [(String, J, J?)] = det.map { d in
            let ath = d.a("athletesInvolved").first
            return ("\(d.o("type")?.s("id") ?? "")|\(clv(d))|\(ath?.s("id") ?? "")", d, ath)
        }
        let h = num(m.h.score), a = num(m.a.score)
        guard var o = st(p.id) else {
            // أوّل مرّة نشوفها: نسجّل الحالة بلا تنبيهات (حتى ما ينزل سيل أحداث قديمة)
            var o0: [String: Any] = ["state": m.state, "sname": m.sname, "h": h, "a": a, "seen": keys.map { $0.0 }]
            if m.state == "post" { o0["done"] = true }
            put(p.id, o0); return
        }
        let seen = Set((o["seen"] as? [String]) ?? [])
        let ps = (o["state"] as? String) ?? "", psn = (o["sname"] as? String) ?? ""
        let ph = (o["h"] as? Int) ?? 0, pa = (o["a"] as? Int) ?? 0

        // التشكيلة: كلّ 5 دقايق قبل المباراة بساعة وربع
        let lc = (o["lc"] as? Double) ?? 0
        if m.state == "pre", on("line"), (o["line"] as? Bool) != true, m.date.timeIntervalSince(now) < 75 * 60, now.timeIntervalSince1970 - lc > 300 {
            o["lc"] = now.timeIntervalSince1970
            if let s = try? await Net.json("\(Net.API)/site/v2/sports/soccer/\(p.slug)/summary?event=\(p.id)", ttl: 60) {
                let r = s.a("rosters")
                if r.count >= 2, r.allSatisfy({ $0.a("roster").count >= 11 }) {
                    o["line"] = true
                    let fm = r.prefix(2).map { $0.s("formation") }
                    let sub = fm.allSatisfy({ !$0.isEmpty }) ? "\(m.h.name) (\(fm[0])) × \(m.a.name) (\(fm[1]))" : "\(m.h.name) × \(m.a.name)"
                    await post(p, "line", L("📋 التشكيلة الرسميّة نزلت", "📋 Lineups are out"), L("\(sub)\nتبدأ \(hm(m.date))", "\(sub)\nKick-off \(hm(m.date))"), logo: m.h.logo)
                }
            }
        }

        // البداية: إذا التذكير المجدول ما انجدول (أو تأخّرت المباراة) نطلّعها هنا
        if ps == "pre" && m.state == "in" {
            let pend = await UNUserNotificationCenter.current().pendingNotificationRequests().map { $0.identifier }
            let deliv = await UNUserNotificationCenter.current().deliveredNotifications().map { $0.request.identifier }
            if pend.contains("ko_" + p.id) { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["ko_" + p.id]) }
            if !deliv.contains("ko_" + p.id) { await post(p, "ko", L("🟢 انطلقت المباراة", "🟢 Kick-off"), "\(m.h.name) × \(m.a.name)", logo: m.h.logo) }
        }

        let fresh = keys.filter { !seen.contains($0.0) }
        let goals = fresh.filter { $0.1.b("scoringPlay") }
        for (i, g) in goals.enumerated() {
            let d = g.1
            let tid = d.o("team")?.s("id") ?? ""
            let home: Bool
            if goals.count == 1 && h > ph && a == pa { home = true } else if goals.count == 1 && a > pa && h == ph { home = false } else { home = tid == m.h.id }
            let team = home ? m.h : m.a
            let who = g.2?.s("displayName") ?? ""
            let tag = d.b("ownGoal") ? L(" (هدف عكسي)", " (own goal)") : d.b("penaltyKick") ? L(" (ركلة جزاء)", " (penalty)") : ""
            let line = [who + tag, clk(d)].filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: " · ")
            await post(p, "goal", L("⚽ هدف! \(team.name)", "⚽ Goal! \(team.name)"), "\(score(m))\n\(line)", logo: team.logo, key: "g\(i)\(clv(d))")
        }
        if goals.isEmpty && h + a > ph + pa && m.state == "in" {   // النتيجة تغيّرت قبل ما توصل تفاصيل الهدف
            let team = h > ph ? m.h : m.a
            await post(p, "goal", L("⚽ هدف! \(team.name)", "⚽ Goal! \(team.name)"), score(m), logo: team.logo, key: "s\(h)-\(a)")
        }
        for g in fresh where g.1.b("penaltyKick") && !g.1.b("scoringPlay") && (g.1.o("type")?.s("text") ?? "").range(of: "Miss|Saved", options: [.regularExpression, .caseInsensitive]) != nil {
            let team = g.1.o("team")?.s("id") == m.a.id ? m.a : m.h
            await post(p, "goal", L("❌ ضاعت ركلة جزاء · \(team.name)", "❌ Penalty missed · \(team.name)"), "\(g.2?.s("displayName") ?? "") \(clk(g.1))\n\(score(m))", logo: team.logo, sound: "default", key: "pm\(clv(g.1))")
        }
        for g in fresh where g.1.b("redCard") {
            let team = g.1.o("team")?.s("id") == m.a.id ? m.a : m.h
            await post(p, "red", L("🟥 طرد · \(team.name)", "🟥 Red card · \(team.name)"), "\(g.2?.s("displayName") ?? "") \(clk(g.1))\n\(score(m))", logo: team.logo, key: "r\(clv(g.1))")
        }
        if h + a < ph + pa && m.state != "pre" { await post(p, "var", L("📺 VAR · انلغى الهدف", "📺 VAR · Goal disallowed"), L("بعد مراجعة الفيديو رجعت النتيجة: \(score(m))", "Score after VAR review: \(score(m))"), logo: m.h.logo, key: "v\(h)-\(a)") }

        let ht = m.sname.contains("HALFTIME"), wasHt = psn.contains("HALFTIME")
        if ht && !wasHt { await post(p, "half", L("⏸ نهاية الشوط الأوّل", "⏸ Half-time"), score(m), logo: m.h.logo, key: "ht") }
        if wasHt && !ht && m.state == "in" { await post(p, "half", L("▶️ بدأ الشوط الثاني", "▶️ Second half underway"), score(m), logo: m.h.logo, sound: "n90_ko.wav", key: "2h") }
        if m.state == "post" && ps != "post" {
            let res = h > a ? L("فاز \(m.h.name)", "\(m.h.name) win") : a > h ? L("فاز \(m.a.name)", "\(m.a.name) win") : L("تعادل", "Draw")
            let ex = (m.sname + m.detail).range(of: "AET|PEN|SHOOTOUT", options: .regularExpression) != nil ? L(" بعد الإضافيّ", " (AET)") : ""
            await post(p, "ft", L("🏁 انتهت المباراة\(ex)", "🏁 Full-time\(ex)"), "\(score(m))\n\(res)", logo: a > h ? m.a.logo : m.h.logo)
            o["done"] = true
        }

        o["state"] = m.state; o["sname"] = m.sname; o["h"] = h; o["a"] = a
        let cur = keys.map { $0.0 }
        o["seen"] = cur + Array(seen.subtracting(cur).prefix(max(0, 120 - cur.count)))
        put(p.id, o)
    }

    /* ——— تحديث الخلفيّة (iOS يختار الوقت؛ نطلب الأقرب لمبارياتك) ——— */
    nonisolated static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: N90_BG, using: nil) { task in
            let w = Task { @MainActor in
                await Alerts.shared.replan()
                await Alerts.shared.tick()
                task.setTaskCompleted(success: true)
            }
            task.expirationHandler = { w.cancel(); task.setTaskCompleted(success: false) }
        }
    }

    static func scheduleBG() {
        let s = Alerts.shared
        guard s.anything else { BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: N90_BG); return }
        let now = Date()
        let r = BGAppRefreshTaskRequest(identifier: N90_BG)
        let soon = s.plan.contains { s.active($0, now.addingTimeInterval(15 * 60)) }
        r.earliestBeginDate = now.addingTimeInterval(soon ? 15 * 60 : 60 * 60)
        try? BGTaskScheduler.shared.submit(r)
    }

    /* زرّ «اكتم هالمباراة» بالإشعار */
    nonisolated static func categories() {
        let mute = UNNotificationAction(identifier: "mute", title: L("اكتم هالمباراة", "Mute this match"), options: [])
        UNUserNotificationCenter.current().setNotificationCategories([UNNotificationCategory(identifier: "match", actions: [mute], intentIdentifiers: [], options: [])])
    }
}
