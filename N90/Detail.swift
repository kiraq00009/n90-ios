import SwiftUI
import AVKit

struct ClipURL: Identifiable { let url: URL; var id: String { url.absoluteString } }

struct DetailView: View {
    let slug: String; let id: String; let preview: Match?
    var watch: () -> Void
    @EnvironmentObject var store: Store
    @State private var d: Detail? = nil
    @State private var err = false
    @State private var tab = "ev"
    @State private var clip: ClipURL? = nil

    var body: some View {
        let m = d?.m ?? preview
        ScrollView {
            VStack(spacing: 0) {
                if let m { head(m) } else if err { EmptyBox(title: L("ما كدرنا نجيب المباراة", "Couldn't load the match"), body_: L("تأكّد من النت وارجع جرّب.", "Check your connection and try again.")) } else { Skel(h: 180).padding(16) }
                if let m {
                    PredBox(m: m)
                    MatchActs(m: m, evs: d?.events ?? [])
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Chip(text: L("الأحداث", "Events"), on: tab == "ev") { tab = "ev" }
                            Chip(text: L("الإحصائيات", "Stats"), on: tab == "st") { tab = "st" }
                            Chip(text: L("التشكيلة", "Lineups"), on: tab == "ln") { tab = "ln" }
                            if TABLES.contains(slug) { Chip(text: L("الترتيب", "Standings"), on: tab == "tb") { tab = "tb" } }
                            Chip(text: L("آخر المباريات", "Form"), on: tab == "fm") { tab = "fm" }
                        }.padding(.horizontal, 16)
                    }.padding(.vertical, 14)
                    if let dd = d { content(dd, m) } else { Skel(h: 220).padding(.horizontal, 12) }
                }
            }.padding(.bottom, 28)
        }
        .background(C.turf)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 8) { Logo(url: LLOGO[slug] ?? "", size: 20); Text(LNAME[slug] ?? "").font(rx(14, .semibold)).foregroundStyle(C.mute) }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $clip) { c in ClipPlayer(url: c.url) }
        .task {
            while !Task.isCancelled {
                do { d = try await fetchDetail(slug, id); err = false } catch { if d == nil { err = true } }
                if d?.m.state != "in" { break }
                try? await Task.sleep(nanoseconds: 30_000_000_000)
            }
        }
    }

    @ViewBuilder private func head(_ m: Match) -> some View {
        let (cls, txt) = status(m)
        CardBox {
            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 0) {
                    BigTeam(s: m.h, fav: store.favs.contains(m.h.id)) { store.toggleFav(m.h.id, name: m.h.name) }
                    VStack(spacing: 4) {
                        if cls == "pre" || cls == "off" { Text(txt).font(rx(20, .heavy)).foregroundStyle(cls == "off" ? C.dim : C.chalk) }
                        else { Score(h: m.h.score, a: m.a.score, size: 40) }
                        HStack(spacing: 5) {
                            if cls == "live" { LiveDot() }
                            Text(cls == "pre" ? dayLong(m.date) : txt).font(rx(12, .semibold)).foregroundStyle(cls == "live" ? C.live : C.mute).multilineTextAlignment(.center)
                        }
                    }.frame(width: 110)
                    BigTeam(s: m.a, fav: store.favs.contains(m.a.id)) { store.toggleFav(m.a.id, name: m.a.name) }
                }
                if !m.venue.isEmpty { Text(m.venue).font(rx(12)).foregroundStyle(C.dim).padding(.top, 12) }
                if m.state == "in" {
                    Button(action: watch) {
                        HStack(spacing: 8) { LiveDot(color: .white); Text(L("شوف البثّ المباشر", "Watch live")).font(rx(14, .bold)).foregroundStyle(.white) }
                            .padding(.horizontal, 22).padding(.vertical, 10).background(Capsule().fill(C.brand))
                    }.buttonStyle(.plain).padding(.top, 14)
                }
            }.padding(.vertical, 18).padding(.horizontal, 8)
        }.padding(.horizontal, 12).padding(.top, 8)
    }

    @ViewBuilder private func content(_ dd: Detail, _ m: Match) -> some View {
        switch tab {
        case "ev":
            if dd.m.state == "post" { SumCard(dd: dd).padding(.horizontal, 12).padding(.bottom, 10) }
            if let mo = dd.mom { MomCard(m: dd.m, mo: mo).padding(.horizontal, 12).padding(.bottom, 10) }
            if dd.events.isEmpty { EmptyBox(title: m.state == "pre" ? L("المباراة بعد ما بدت", "The match hasn't started yet") : L("ماكو أحداث مسجّلة", "No events yet"), body_: m.state == "pre" ? L("الأهداف والبطاقات تطلع هنا أوّل بأوّل.", "Goals and cards will appear here as they happen.") : "") }
            else {
                CardBox { VStack(spacing: 0) { ForEach(Array(dd.events.reversed().enumerated()), id: \.offset) { i, e in
                    if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                    if let pid = e.ids.first, !pid.isEmpty {
                        NavigationLink(value: Route.player(pid)) { EventRow(e: e).contentShape(Rectangle()) }.buttonStyle(.plain)
                    } else { EventRow(e: e) }
                    if !e.clip.isEmpty, let u = URL(string: e.clip) {
                        HStack {
                            if !e.home { Spacer(minLength: 0) }
                            Button { clip = ClipURL(url: u) } label: {
                                HStack(spacing: 4) { Image(systemName: "play.fill").font(.system(size: 10)); Text(L("شوف الهدف", "Watch goal")).font(rx(12, .semibold)) }
                                    .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 4).background(Capsule().fill(C.brand))
                            }.buttonStyle(.plain)
                            if e.home { Spacer(minLength: 0) }
                        }.padding(.horizontal, 14).padding(.bottom, 10)
                    }
                } } }.padding(.horizontal, 12)
            }
        case "st":
            if dd.stats.isEmpty { EmptyBox(title: L("الإحصائيات ما توفّرت بعد", "Stats aren't available yet")) }
            else { CardBox { VStack(spacing: 16) { ForEach(dd.stats, id: \.label) { StatRow(s: $0) } }.padding(16) }.padding(.horizontal, 12) }
        case "ln":
            if dd.home == nil && dd.away == nil { EmptyBox(title: L("التشكيلة تنعلن قبل المباراة بساعة تقريبًا", "Lineups are announced about an hour before kick-off")) }
            else {
                PitchCard(m: dd.m.h.color.isEmpty && preview != nil ? { var x = dd.m; x.h.color = preview!.h.color; x.h.alt = preview!.h.alt; x.a.color = preview!.a.color; x.a.alt = preview!.a.alt; return x }() : dd.m, d: dd)
                    .padding(.horizontal, 12)
            }
        case "fm":
            if dd.h2h == nil && dd.form.isEmpty { EmptyBox(title: L("ماكو بيانات للمباريات السابقة", "No previous match data")) }
            else {
                if let h = dd.h2h { H2hCard(m: dd.m, h: h).padding(.horizontal, 12).padding(.bottom, 10) }
                if !dd.form.isEmpty { FormCard(f: dd.form).padding(.horizontal, 12) }
            }
        default:
            MiniTable(slug: slug, only: [m.h.id, m.a.id], mark: [m.h.id, m.a.id])
        }
    }
}

private struct BigTeam: View {
    let s: Side; let fav: Bool; let tap: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            Logo(url: s.logo, size: 60)
            Text(s.name).font(rx(15, .bold)).foregroundStyle(C.chalk).multilineTextAlignment(.center).lineLimit(2)
            Button(action: tap) {
                HStack(spacing: 4) {
                    Image(systemName: fav ? "star.fill" : "star").font(.system(size: 13))
                    Text(fav ? L("من فرقي", "Following") : L("تابِع", "Follow")).font(rx(12, .semibold))
                }.foregroundStyle(fav ? C.gold : C.dim).padding(.horizontal, 10).padding(.vertical, 4)
            }.buttonStyle(.plain)
        }.frame(maxWidth: .infinity)
    }
}

private struct EventRow: View {
    let e: Ev
    var body: some View {
        let icon = e.kind == "goal" ? "⚽" : e.kind == "yellow" ? "🟨" : e.kind == "red" ? "🟥" : "🔁"
        HStack(spacing: 0) {
            side(home: true, icon).frame(maxWidth: .infinity)
            Text(e.min).font(rx(13, .bold)).foregroundStyle(C.mute).frame(width: 52)
            side(home: false, icon).frame(maxWidth: .infinity)
        }.padding(.horizontal, 14).padding(.vertical, 12)
    }
    @ViewBuilder private func side(home: Bool, _ icon: String) -> some View {
        if e.home == home {
            HStack(spacing: 8) {
                if home { Text(icon); EvFace(e: e) }
                if !home { Spacer(minLength: 0) }
                VStack(alignment: home ? .leading : .trailing, spacing: 1) {
                    Text(e.who).font(rx(13, e.kind == "goal" ? .bold : .medium)).foregroundStyle(C.chalk).lineLimit(1)
                    if !e.extra.isEmpty { Text(e.extra).font(rx(11)).foregroundStyle(C.dim).lineLimit(1) }
                }
                if home { Spacer(minLength: 0) }
                if !home { EvFace(e: e); Text(icon) }
            }
        } else { Color.clear.frame(height: 1) }
    }
}

private struct StatRow: View {
    let s: Stat
    var body: some View {
        let tot = max(s.hv + s.av, 0.0001)
        VStack(spacing: 6) {
            HStack {
                Text(s.h).font(rx(14, .bold)).foregroundStyle(s.hv >= s.av ? C.chalk : C.mute)
                Spacer(); Text(s.label).font(rx(12, .medium)).foregroundStyle(C.mute); Spacer()
                Text(s.a).font(rx(14, .bold)).foregroundStyle(s.av >= s.hv ? C.chalk : C.mute)
            }
            HStack(spacing: 4) {
                GeometryReader { g in
                    ZStack(alignment: .trailing) {
                        Capsule().fill(C.turf3)
                        Capsule().fill(s.hv >= s.av ? C.brand : C.dim).frame(width: g.size.width * s.hv / tot)
                    }
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(C.turf3)
                        Capsule().fill(s.av >= s.hv ? C.chalk : C.dim).frame(width: g.size.width * s.av / tot)
                    }
                }
            }.frame(height: 6)
        }
    }
}

private struct LineupCard: View {
    let s: Side; let lu: Lineup
    var body: some View {
        let st = lu.players.filter { $0.starter }, bn = lu.players.filter { !$0.starter }
        CardBox {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Logo(url: s.logo, size: 26); Text(s.name).font(rx(15, .bold)).foregroundStyle(C.chalk); Spacer()
                    if !lu.formation.isEmpty { Text(lu.formation).font(anton(16)).foregroundStyle(C.mute) }
                }.padding(.bottom, 10)
                ForEach(st, id: \.self) { PlayerRow(p: $0) }
                if !bn.isEmpty {
                    Text(L("الاحتياط", "Bench")).font(rx(12, .bold)).foregroundStyle(C.dim).padding(.top, 12).padding(.bottom, 4)
                    ForEach(bn, id: \.self) { PlayerRow(p: $0) }
                }
            }.padding(14)
        }
    }
}

private struct PlayerRow: View {
    let p: Player
    var body: some View {
        HStack(spacing: 10) {
            Text(p.num).font(rx(12, .bold)).foregroundStyle(p.starter ? C.chalk : C.dim).frame(width: 28, height: 28).background(Circle().fill(p.starter ? C.turf3 : C.turf))
            Text(p.name).font(rx(13, p.starter ? .semibold : .regular)).foregroundStyle(p.starter ? C.chalk : C.mute).lineLimit(1)
            Spacer()
            Text(p.pos).font(rx(11, .medium)).foregroundStyle(C.dim)
        }.padding(.vertical, 5)
    }
}

struct MiniTable: View {
    let slug: String; let only: Set<String>; let mark: Set<String>
    @State private var g: [TGroup]? = nil
    @State private var err = false
    var body: some View {
        Group {
            if err { EmptyBox(title: L("ما كدرنا نجيب الترتيب", "Couldn't load standings")) }
            else if let g {
                let many = g.count > 1
                VStack(spacing: 10) {
                    ForEach(g.filter { gr in only.isEmpty || !many || gr.rows.contains { only.contains($0.id) } }) { gr in
                        TableCard(name: many ? gr.name : "", rows: gr.rows, mark: mark)
                    }
                }
            } else { Skel(h: 300).padding(.horizontal, 12) }
        }
        .task(id: slug) { g = nil; err = false; do { g = try await fetchTable(slug) } catch { err = true } }
    }
}

struct TableCard: View {
    let name: String; let rows: [Row]; let mark: Set<String>
    var body: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 0) {
                if !name.isEmpty { Text(name).font(rx(13, .bold)).foregroundStyle(C.mute).padding(.horizontal, 14).padding(.vertical, 6) }
                HStack(spacing: 0) {
                    Text("#").frame(width: 26)
                    Text(L("الفريق", "Team")).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 32)
                    ForEach([L("لعب", "P"), L("ف", "W"), L("ت", "D"), L("خ", "L"), "±"], id: \.self) { Text($0).frame(width: 28) }
                    Text(L("نقاط", "Pts")).frame(width: 38)
                }.font(rx(11, .semibold)).foregroundStyle(C.dim).padding(.horizontal, 12).padding(.vertical, 6)
                ForEach(rows) { r in
                    let on = mark.contains(r.id)
                    HStack(spacing: 0) {
                        ZStack(alignment: .leading) {
                            if !r.zone.isEmpty { Rectangle().fill(zone(r.zone)).frame(width: 3, height: 18) }
                            Text(r.rank).font(rx(12, .bold)).foregroundStyle(C.mute).frame(width: 26)
                        }.frame(width: 26)
                        Logo(url: r.logo, size: 22).padding(.trailing, 10)
                        Text(r.name).font(rx(13, on ? .heavy : .semibold)).foregroundStyle(C.chalk).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                        ForEach(Array([r.gp, r.w, r.d, r.l, "\u{200E}" + r.gd].enumerated()), id: \.offset) { Text($0.element).font(rx(12, .medium)).foregroundStyle(C.mute).frame(width: 28) }
                        Text(r.pts).font(rx(13, .heavy)).foregroundStyle(C.chalk).frame(width: 38)
                    }.padding(.horizontal, 12).padding(.vertical, 8).background(on ? C.brand.opacity(0.12) : .clear)
                }
            }.padding(.vertical, 8)
        }.padding(.horizontal, 12)
    }
    private func zone(_ hex: String) -> Color {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard let v = UInt32(h, radix: 16) else { return .clear }
        return Color(hex: v)
    }
}

/* ——— 2.5.2: خلاصة المباراة + المواجهات + آخر خمس ——— */
private func ltr(_ s: String) -> String { "\u{2066}\(s)\u{2069}" }
private let cDraw = Color(hex: 0xD2B45A), cLoss = Color(hex: 0xF0644B)

struct SumCard: View {
    let dd: Detail
    private final class P { let id, n: String; let home: Bool; var g = 0, a = 0; var v: Int { g * 2 + a }; init(_ id: String, _ n: String, _ h: Bool) { self.id = id; self.n = n; home = h } }
    var body: some View {
        let m = dd.m
        if let hs = Int(m.h.score), let aS = Int(m.a.score) {
            let goals = dd.events.filter { $0.kind == "goal" }
            let win: Bool? = hs == aS ? nil : hs > aS
            let star = pickStar(goals, win)
            CardBox {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("خلاصة المباراة", "Match summary")).font(rx(15, .bold)).foregroundStyle(C.chalk)
                    Text(win == nil ? L("تعادل \(m.h.name) و\(m.a.name)  \(ltr("\(hs) - \(aS)"))", "\(m.h.name) and \(m.a.name) drew \(hs)-\(aS)") : L("فاز \(win! ? m.h.name : m.a.name) على \(win! ? m.a.name : m.h.name)  \(ltr("\(max(hs, aS)) - \(min(hs, aS))"))", "\(win! ? m.h.name : m.a.name) beat \(win! ? m.a.name : m.h.name) \(max(hs, aS))-\(min(hs, aS))"))
                        .font(rx(15, .bold)).foregroundStyle(C.chalk).fixedSize(horizontal: false, vertical: true)
                    HStack(alignment: .top, spacing: 10) {
                        ForEach([true, false], id: \.self) { home in
                            HStack(alignment: .top, spacing: 8) {
                                Logo(url: home ? m.h.logo : m.a.logo, size: 22)
                                VStack(alignment: .leading, spacing: 3) {
                                    let S = scorers(goals, home)
                                    if S.isEmpty { Text(L("ما سجّل", "No goals")).font(rx(13)).foregroundStyle(C.dim) }
                                    ForEach(S, id: \.0) { n, ms in Text("\(n)  \(ms.map(ltr).joined(separator: L("، ", ", ")))").font(rx(13, .semibold)).foregroundStyle(C.chalk).fixedSize(horizontal: false, vertical: true) }
                                }
                                Spacer(minLength: 0)
                            }.frame(maxWidth: .infinity)
                        }
                    }
                    if let s = star {
                        let row = HStack(spacing: 12) {
                            if !s.id.isEmpty { PIni(name: s.n, size: 46).overlay(PFace(id: s.id, name: s.n)) }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L("نجم المباراة", "Player of the match")).font(rx(11)).foregroundStyle(C.dim)
                                Text(s.n).font(rx(15, .bold)).foregroundStyle(C.chalk)
                                Text([s.g > 0 ? cnt(s.g, "هدف", "هدفين", "أهداف", "goal") : nil, s.a > 0 ? cnt(s.a, "صناعة", "صناعتين", "صناعات", "assist") : nil].compactMap { $0 }.joined(separator: L(" و", ", "))).font(rx(12)).foregroundStyle(C.mute)
                            }
                            Spacer(minLength: 0)
                        }.padding(10).background(RoundedRectangle(cornerRadius: 12).fill(C.turf3))
                        if s.id.isEmpty { row } else { NavigationLink(value: Route.player(s.id)) { row.contentShape(Rectangle()) }.buttonStyle(.plain) }
                    }
                    let nums = dd.raw.isEmpty ? [] : [("possessionPct", L("استحواذ", "Possession")), ("shotsOnTarget", L("على المرمى", "On target")), ("totalShots", L("تسديدات", "Shots"))].compactMap { k, n -> (String, String, String)? in
                        guard let p = dd.raw[k] else { return nil }; let u = k == "possessionPct" ? "%" : ""
                        return (n, p.0.replacingOccurrences(of: "%", with: "") + u, p.1.replacingOccurrences(of: "%", with: "") + u) }
                    if !nums.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(nums, id: \.0) { n, h, a in
                                VStack(spacing: 2) {
                                    Text(n).font(rx(11)).foregroundStyle(C.dim).lineLimit(1)
                                    HStack { Text(h).font(rx(13, .bold)); Spacer(minLength: 0); Text(a).font(rx(13, .bold)) }.foregroundStyle(C.chalk)
                                }.padding(.vertical, 7).padding(.horizontal, 8).frame(maxWidth: .infinity).background(RoundedRectangle(cornerRadius: 10).fill(C.turf3))
                            }
                        }
                    }
                }.padding(16)
            }
        }
    }
    private func cnt(_ n: Int, _ one: String, _ two: String, _ many: String, _ en: String) -> String {
        if Lang.en { return "\(n) \(en)\(n == 1 ? "" : "s")" }
        return n == 1 ? one : n == 2 ? two : "\(n) \(many)"
    }
    private func scorers(_ goals: [Ev], _ home: Bool) -> [(String, [String])] {
        var order: [String] = []; var S: [String: [String]] = [:]
        for e in goals where e.home == home { if S[e.who] == nil { order.append(e.who) }; S[e.who, default: []].append(e.min.replacingOccurrences(of: " ", with: "") + (e.og ? L(" ع", " (OG)") : e.pen ? L(" ج", " (P)") : "")) }
        return order.map { ($0, S[$0]!) }
    }
    private func pickStar(_ goals: [Ev], _ win: Bool?) -> P? {
        var order: [String] = []; var M: [String: P] = [:]
        func get(_ id: String, _ n: String, _ h: Bool) -> P { let k = id.isEmpty ? n : id; if let x = M[k] { return x }; let x = P(id, n, h); M[k] = x; order.append(k); return x }
        for e in goals where !e.og {
            get(e.ids.first ?? "", e.who, e.home).g += 1
            if !e.assist.isEmpty { get(e.ids.count > 1 ? e.ids[1] : "", e.assist, e.home).a += 1 }
        }
        let PS = order.compactMap { M[$0] }.sorted { $0.v != $1.v ? $0.v > $1.v : (($0.home == win) && !($1.home == win)) }
        guard let f = PS.first else { return nil }
        if PS.count < 2 || f.v > PS[1].v || (f.home == win && PS[1].home != win) { return f }
        return nil
    }
}

struct H2hCard: View {
    let m: Match; let h: H2h
    private static let fmt: DateFormatter = { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy/MM/dd"; return f }()
    var body: some View {
        let n = h.games.count
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) { Text(L("المواجهات المباشرة", "Head to head")).font(rx(15, .bold)).foregroundStyle(C.chalk); Text(L("آخر \(n) \(n > 2 ? "لقاءات" : "لقاء")", "Last \(n) \(n == 1 ? "meeting" : "meetings")")).font(rx(12)).foregroundStyle(C.dim) }
                HStack(alignment: .bottom) {
                    col(Logo(url: m.h.logo, size: 34), "\(h.w)", C.win, L("فوز \(m.h.name)", "\(m.h.name) wins"))
                    col(Color.clear.frame(width: 34, height: 34), "\(h.d)", cDraw, L("تعادل", "Draws"))
                    col(Logo(url: m.a.logo, size: 34), "\(h.l)", cLoss, L("فوز \(m.a.name)", "\(m.a.name) wins"))
                }
                GeometryReader { g in
                    HStack(spacing: 0) {
                        Rectangle().fill(C.win).frame(width: g.size.width * CGFloat(h.w) / CGFloat(max(n, 1)))
                        Rectangle().fill(cDraw).frame(width: g.size.width * CGFloat(h.d) / CGFloat(max(n, 1)))
                        Rectangle().fill(cLoss)
                    }
                }.frame(height: 6).clipShape(Capsule())
                Text(L("الأهداف: \(h.gf) لـ\(m.h.name) و\(h.ga) لـ\(m.a.name)", "Goals: \(m.h.name) \(h.gf), \(m.a.name) \(h.ga)")).font(rx(12)).foregroundStyle(C.mute)
                ForEach(h.games, id: \.self) { g in
                    HStack(spacing: 6) {
                        Text(Self.fmt.string(from: g.date)).font(rx(11)).foregroundStyle(C.dim).frame(width: 74, alignment: .leading)
                        Text(g.hn).font(rx(12, g.hs > g.aS ? .bold : .regular)).foregroundStyle(C.chalk).lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
                        Text(ltr(Lang.en ? "\(g.hs) - \(g.aS)" : "\(g.aS) - \(g.hs)")).font(rx(13, .bold)).foregroundStyle(C.chalk).frame(width: 52)
                        Text(g.an).font(rx(12, g.aS > g.hs ? .bold : .regular)).foregroundStyle(C.chalk).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }.padding(16)
        }
    }
    private func col<V: View>(_ top: V, _ v: String, _ c: Color, _ lb: String) -> some View {
        VStack(spacing: 2) { top; Text(v).font(anton(26)).foregroundStyle(c); Text(lb).font(rx(11)).foregroundStyle(C.mute).multilineTextAlignment(.center).lineLimit(2) }.frame(maxWidth: .infinity)
    }
}

struct FormCard: View {
    let f: [FormT]
    var body: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(f, id: \.self) { tm in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) { Logo(url: tm.logo, size: 22); Text(tm.name).font(rx(14, .bold)).foregroundStyle(C.chalk) }
                        ForEach(Array(tm.games.enumerated()), id: \.offset) { _, g in
                            let (lb, cl): (String, Color) = g.res == "W" ? (L("ف", "W"), C.win) : g.res == "D" ? (L("ت", "D"), cDraw) : g.res == "L" ? (L("خ", "L"), cLoss) : ("-", C.dim)
                            HStack(spacing: 10) {
                                Text(lb).font(rx(12, .heavy)).foregroundStyle(C.turf).frame(width: 24, height: 24).background(RoundedRectangle(cornerRadius: 6).fill(cl))
                                Logo(url: g.logo, size: 20)
                                Text((g.away ? L("خارج ملعبه ضدّ ", "Away vs ") : L("ضدّ ", "vs ")) + g.opp).font(rx(13)).foregroundStyle(C.chalk).lineLimit(1)
                                Spacer(minLength: 0)
                                Text(ltr(g.score)).font(rx(13, .bold)).foregroundStyle(C.mute)
                            }
                        }
                    }
                }
            }.padding(16)
        }
    }
}

/* صورة الهدّاف جنب الهدف — تنخفي إذا ما عنده صورة */
struct EvFace: View {
    let e: Ev
    var body: some View {
        if e.kind == "goal", !e.og, let id = e.ids.first, let u = pimgURL(id, e.who) {
            PIni(name: e.who, size: 28).overlay(AsyncImage(url: u) { ph in if let i = ph.image { i.resizable().scaledToFill().frame(width: 28, height: 28).clipShape(Circle()) } else { Color.clear } })
        }
    }
}

/* مشغّل كليب الهدف */
struct ClipPlayer: View {
    let url: URL
    @State private var p: AVPlayer? = nil
    var body: some View {
        VideoPlayer(player: p).ignoresSafeArea().background(Color.black)
            .onAppear { let x = AVPlayer(url: url); p = x; x.play() }
            .onDisappear { p?.pause() }
    }
}
