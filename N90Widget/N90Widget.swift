import WidgetKit
import SwiftUI
#if canImport(ActivityKit)
import ActivityKit
#endif

/* 2.5: ودجت «90 دقيقة» — مباريات اليوم (الحيّة أوّل) على الشاشة الرئيسيّة وشاشة القفل،
   + واجهة النتيجة الحيّة (Live Activity) على شاشة القفل والجزيرة. */

private let SITE = "https://premium.dawwirli.watch"
private let LGS = ["uefa.champions", "eng.1", "esp.1", "ita.1", "ger.1", "fra.1", "ksa.1", "uefa.europa"]
private let BRAND = Color(red: 0.894, green: 0, blue: 0.169)
private let LIVE = Color(red: 1, green: 0.2, blue: 0.32)
private let BG = Color(red: 0.078, green: 0.086, blue: 0.106)

struct WMatch: Hashable { var id, slug, h, a, hs, ag, state, clock: String; var date: Date }

struct ScoresEntry: TimelineEntry { let date: Date; let ms: [WMatch]; let ok: Bool }

private func ymd(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd"; return f.string(from: d) }
private func hhmm(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "HH:mm"; return f.string(from: d) }

private func teamsMap() async -> [String: String] {
    guard let u = URL(string: SITE + "/90min/teams.js"), let r = try? await URLSession.shared.data(from: u), let t = String(data: r.0, encoding: .utf8),
          let rx = try? NSRegularExpression(pattern: #"'((?:[^'\\]|\\.)+)'\s*:\s*'((?:[^'\\]|\\.)+)'"#) else { return [:] }
    var m: [String: String] = [:]; let ns = t as NSString
    for x in rx.matches(in: t, range: NSRange(location: 0, length: ns.length)) { m[ns.substring(with: x.range(at: 1)).replacingOccurrences(of: "\\'", with: "'")] = ns.substring(with: x.range(at: 2)) }
    return m
}

private func loadToday() async -> [WMatch]? {
    let names: [String: String]          // 2.7.0: بالإنكليزي أسماء ESPN نفسها
    if Lang.en { names = [:] } else { names = await teamsMap() }
    let day = ymd(Date()), iso = ISO8601DateFormatter()
    let isoNoSec: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "UTC"); f.dateFormat = "yyyy-MM-dd'T'HH:mmX"; return f }()
    var out: [WMatch] = [], any = false
    await withTaskGroup(of: (String, [[String: Any]]?).self) { g in
        for s in LGS { g.addTask {
            guard let u = URL(string: "\(SITE)/90min/api/site/v2/sports/soccer/\(s)/scoreboard?dates=\(day)"),
                  let r = try? await URLSession.shared.data(from: u), let j = try? JSONSerialization.jsonObject(with: r.0) as? [String: Any] else { return (s, nil) }
            return (s, j["events"] as? [[String: Any]] ?? [])
        } }
        for await (slug, evs) in g {
            guard let evs else { continue }; any = true
            for e in evs {
                guard let c = (e["competitions"] as? [[String: Any]])?.first, let cs = c["competitors"] as? [[String: Any]] else { continue }
                func side(_ ha: String) -> [String: Any] { cs.first { ($0["homeAway"] as? String) == ha } ?? [:] }
                func nm(_ x: [String: Any]) -> String { let t = x["team"] as? [String: Any] ?? [:]; let dn = t["displayName"] as? String ?? "", sn = t["shortDisplayName"] as? String ?? dn
                    return names[dn] ?? names[sn] ?? sn }
                func sc(_ x: [String: Any]) -> String { (x["score"] as? String) ?? ((x["score"] as? [String: Any])?["displayValue"] as? String) ?? "" }
                let st = (e["status"] as? [String: Any]) ?? [:], ty = (st["type"] as? [String: Any]) ?? [:]
                let ds = e["date"] as? String ?? ""
                let d = iso.date(from: ds) ?? isoNoSec.date(from: ds) ?? Date.distantPast
                out.append(WMatch(id: e["id"] as? String ?? "", slug: slug, h: nm(side("home")), a: nm(side("away")), hs: sc(side("home")), ag: sc(side("away")),
                                  state: ty["state"] as? String ?? "pre", clock: st["displayClock"] as? String ?? "", date: d))
            }
        }
    }
    if !any { return nil }
    let now = Date()
    return out.sorted { x, y in
        let r: (WMatch) -> Int = { $0.state == "in" ? 0 : $0.state == "pre" ? 1 : 2 }
        if r(x) != r(y) { return r(x) < r(y) }
        return abs(x.date.timeIntervalSince(now)) < abs(y.date.timeIntervalSince(now))
    }
}

struct ScoresProvider: TimelineProvider {
    private static var demo: [WMatch] { [WMatch(id: "1", slug: "eng.1", h: L("آرسنال", "Arsenal"), a: L("مانشستر سيتي", "Man City"), hs: "2", ag: "1", state: "in", clock: "67'", date: Date()),
                               WMatch(id: "2", slug: "esp.1", h: L("ريال مدريد", "Real Madrid"), a: L("برشلونة", "Barcelona"), hs: "", ag: "", state: "pre", clock: "", date: Date().addingTimeInterval(7200))] }
    func placeholder(in context: Context) -> ScoresEntry { ScoresEntry(date: Date(), ms: Self.demo, ok: true) }
    func getSnapshot(in context: Context, completion: @escaping (ScoresEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { let ms = await loadToday(); completion(ScoresEntry(date: Date(), ms: ms ?? [], ok: ms != nil)) }
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ScoresEntry>) -> Void) {
        Task {
            let ms = await loadToday()
            let live = ms?.contains { $0.state == "in" } ?? false
            let e = ScoresEntry(date: Date(), ms: ms ?? [], ok: ms != nil)
            completion(Timeline(entries: [e], policy: .after(Date().addingTimeInterval(live ? 300 : 1800))))
        }
    }
}

private func mid(_ m: WMatch) -> String { m.state == "pre" ? hhmm(m.date) : "\(m.hs)-\(m.ag)" }

struct ScoresView: View {
    let e: ScoresEntry
    @Environment(\.widgetFamily) var fam
    var body: some View {
        Group {
            switch fam {
            case .accessoryRectangular: rect
            case .accessoryInline: Text(e.ms.first.map { "\($0.h) \(mid($0)) \($0.a)" } ?? L("90 دقيقة", "90 Minutes"))
            default: board
            }
        }
        .environment(\.layoutDirection, Lang.dir)
        .widgetURL(URL(string: e.ms.first.map { "n90://m/\($0.slug)/\($0.id)" } ?? "n90://home"))
    }
    private var rect: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let m = e.ms.first {
                Text(m.state == "in" ? L("مباشر \(m.clock)", "LIVE \(m.clock)") : m.state == "pre" ? L("اليوم \(hhmm(m.date))", "Today \(hhmm(m.date))") : L("انتهت", "FT")).font(.system(size: 11, weight: .semibold))
                Text("\(m.h) \(m.state == "pre" ? "×" : mid(m)) \(m.a)").font(.system(size: 14, weight: .bold)).lineLimit(2)
            } else { Text(L("90 دقيقة", "90 Minutes")).font(.headline); Text(L("ماكو مباريات اليوم", "No matches today")).font(.caption) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
    private var board: some View {
        let n = fam == .systemSmall ? 2 : fam == .systemLarge ? 8 : 4
        let live = e.ms.filter { $0.state == "in" }.count
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("90").font(.system(size: 15, weight: .black)).foregroundStyle(BRAND)
                Text(live > 0 ? L("مباشر الحين: \(live)", "Live now: \(live)") : L("مباريات اليوم", "Today's matches")).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Text(hhmm(e.date)).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            if !e.ok { Spacer(); Text(L("ما كو نت", "No connection")).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity); Spacer() }
            else if e.ms.isEmpty { Spacer(); Text(L("ماكو مباريات اليوم", "No matches today")).font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity); Spacer() }
            else {
                ForEach(e.ms.prefix(n), id: \.self) { m in
                    Link(destination: URL(string: "n90://m/\(m.slug)/\(m.id)")!) {
                        if fam == .systemSmall {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(mid(m)).font(.system(size: 15, weight: .heavy)).foregroundStyle(m.state == "in" ? LIVE : .white)
                                Text("\(m.h) × \(m.a)").font(.system(size: 11)).foregroundStyle(.white).lineLimit(1)
                            }
                        } else {
                            HStack(spacing: 4) {
                                Text(m.h).font(.system(size: 13)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                                Text(mid(m)).font(.system(size: 14, weight: .bold)).foregroundStyle(m.state == "in" ? LIVE : .white).frame(width: 58)
                                    .environment(\.layoutDirection, .leftToRight)
                                Text(m.a).font(.system(size: 13)).lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
                            }.foregroundStyle(.white)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .padding(fam == .systemSmall ? 12 : 14)
        .modifier(WBg())
    }
}

/* خلفيّة الودجت: iOS 17 يطلب containerBackground */
private struct WBg: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) { content.containerBackground(BG, for: .widget) }
        else { content.background(BG) }
    }
}

struct ScoresWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "n90.scores", provider: ScoresProvider()) { ScoresView(e: $0) }
            .configurationDisplayName(L("نتايج 90 دقيقة", "90 Minutes scores"))
            .description(L("مباريات اليوم، الحيّة أوّل", "Today's matches, live first"))
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

#if canImport(ActivityKit)
@available(iOS 16.1, *)
struct N90LiveWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: N90Act.self) { ctx in
            LockView(a: ctx.attributes, s: ctx.state).activityBackgroundTint(BG).activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "n90://m/\(ctx.attributes.slug)/\(ctx.attributes.id)"))
        } dynamicIsland: { ctx in
            let en = ctx.attributes.en ?? false     // 2.7.0: بالإنكليزي المضيف يسار
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(en ? ctx.attributes.h : ctx.attributes.a).font(.system(size: 14, weight: .semibold)).lineLimit(1) }
                DynamicIslandExpandedRegion(.trailing) { Text(en ? ctx.attributes.a : ctx.attributes.h).font(.system(size: 14, weight: .semibold)).lineLimit(1) }
                DynamicIslandExpandedRegion(.center) { Text(en ? "\(ctx.state.hs) - \(ctx.state.ag)" : "\(ctx.state.ag) - \(ctx.state.hs)").font(.system(size: 26, weight: .heavy)) }
                DynamicIslandExpandedRegion(.bottom) { clock(ctx.state).font(.system(size: 13, weight: .semibold)).foregroundStyle(LIVE) }
            } compactLeading: {
                Text(en ? "\(ctx.state.hs)-\(ctx.state.ag)" : "\(ctx.state.ag)-\(ctx.state.hs)").font(.system(size: 14, weight: .heavy))
            } compactTrailing: {
                clock(ctx.state).font(.system(size: 12, weight: .semibold)).foregroundStyle(LIVE).frame(maxWidth: 46)
            } minimal: {
                Text(en ? "\(ctx.state.hs)-\(ctx.state.ag)" : "\(ctx.state.ag)-\(ctx.state.hs)").font(.system(size: 12, weight: .heavy))
            }
            .widgetURL(URL(string: "n90://m/\(ctx.attributes.slug)/\(ctx.attributes.id)"))
        }
    }
}

@available(iOS 16.1, *)
@ViewBuilder private func clock(_ s: N90Act.ContentState) -> some View {
    if s.state == "in", let k = s.kick { Text(timerInterval: k...Date.distantFuture, countsDown: false).monospacedDigit() }
    else { Text(s.label) }
}

@available(iOS 16.1, *)
private struct LockView: View {
    let a: N90Act; let s: N90Act.ContentState
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("90").font(.system(size: 14, weight: .black)).foregroundStyle(BRAND)
                Text(a.league).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 4) {
                    if s.state == "in" { Circle().fill(LIVE).frame(width: 6, height: 6) }
                    clock(s).font(.system(size: 13, weight: .bold)).foregroundStyle(s.state == "in" ? LIVE : .secondary)
                }
            }
            HStack {
                Text(a.h).font(.system(size: 16, weight: .bold)).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                Text("\(s.hs) - \(s.ag)").font(.system(size: 30, weight: .heavy)).monospacedDigit().environment(\.layoutDirection, (a.en ?? false) ? .leftToRight : .rightToLeft)
                Text(a.a).font(.system(size: 16, weight: .bold)).lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
            }.foregroundStyle(.white)
        }
        .padding(16)
        .environment(\.layoutDirection, (a.en ?? false) ? .leftToRight : .rightToLeft)
    }
}
#endif

@main
struct N90Widgets: WidgetBundle {
    var body: some Widget {
        ScoresWidget()
        #if canImport(ActivityKit)
        if #available(iOS 16.1, *) { N90LiveWidget() }
        #endif
    }
}
