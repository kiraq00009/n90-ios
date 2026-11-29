import SwiftUI

struct DetailView: View {
    let slug: String; let id: String; let preview: Match?
    var watch: () -> Void
    @EnvironmentObject var store: Store
    @State private var d: Detail? = nil
    @State private var err = false
    @State private var tab = "ev"

    var body: some View {
        let m = d?.m ?? preview
        ScrollView {
            VStack(spacing: 0) {
                if let m { head(m) } else if err { EmptyBox(title: "ما كدرنا نجيب المباراة", body_: "تأكّد من النت وارجع جرّب.") } else { Skel(h: 180).padding(16) }
                if let m {
                    PredBox(m: m)
                    MatchActs(m: m)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Chip(text: "الأحداث", on: tab == "ev") { tab = "ev" }
                            Chip(text: "الإحصائيات", on: tab == "st") { tab = "st" }
                            Chip(text: "التشكيلة", on: tab == "ln") { tab = "ln" }
                            if TABLES.contains(slug) { Chip(text: "الترتيب", on: tab == "tb") { tab = "tb" } }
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
                        HStack(spacing: 8) { LiveDot(color: .white); Text("شوف البثّ المباشر").font(rx(14, .bold)).foregroundStyle(.white) }
                            .padding(.horizontal, 22).padding(.vertical, 10).background(Capsule().fill(C.brand))
                    }.buttonStyle(.plain).padding(.top, 14)
                }
            }.padding(.vertical, 18).padding(.horizontal, 8)
        }.padding(.horizontal, 12).padding(.top, 8)
    }

    @ViewBuilder private func content(_ dd: Detail, _ m: Match) -> some View {
        switch tab {
        case "ev":
            if let mo = dd.mom { MomCard(m: dd.m, mo: mo).padding(.horizontal, 12).padding(.bottom, 10) }
            if dd.events.isEmpty { EmptyBox(title: m.state == "pre" ? "المباراة بعد ما بدت" : "ماكو أحداث مسجّلة", body_: m.state == "pre" ? "الأهداف والبطاقات تطلع هنا أوّل بأوّل." : "") }
            else {
                CardBox { VStack(spacing: 0) { ForEach(Array(dd.events.reversed().enumerated()), id: \.offset) { i, e in
                    if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                    if let pid = e.ids.first, !pid.isEmpty {
                        NavigationLink(value: Route.player(pid)) { EventRow(e: e).contentShape(Rectangle()) }.buttonStyle(.plain)
                    } else { EventRow(e: e) }
                } } }.padding(.horizontal, 12)
            }
        case "st":
            if dd.stats.isEmpty { EmptyBox(title: "الإحصائيات ما توفّرت بعد") }
            else { CardBox { VStack(spacing: 16) { ForEach(dd.stats, id: \.label) { StatRow(s: $0) } }.padding(16) }.padding(.horizontal, 12) }
        case "ln":
            if dd.home == nil && dd.away == nil { EmptyBox(title: "التشكيلة تنعلن قبل المباراة بساعة تقريبًا") }
            else {
                PitchCard(m: dd.m.h.color.isEmpty && preview != nil ? { var x = dd.m; x.h.color = preview!.h.color; x.h.alt = preview!.h.alt; x.a.color = preview!.a.color; x.a.alt = preview!.a.alt; return x }() : dd.m, d: dd)
                    .padding(.horizontal, 12)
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
                    Text(fav ? "من فرقي" : "تابِع").font(rx(12, .semibold))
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
                if home { Text(icon) }
                if !home { Spacer(minLength: 0) }
                VStack(alignment: home ? .leading : .trailing, spacing: 1) {
                    Text(e.who).font(rx(13, e.kind == "goal" ? .bold : .medium)).foregroundStyle(C.chalk).lineLimit(1)
                    if !e.extra.isEmpty { Text(e.extra).font(rx(11)).foregroundStyle(C.dim).lineLimit(1) }
                }
                if home { Spacer(minLength: 0) }
                if !home { Text(icon) }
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
                    Text("الاحتياط").font(rx(12, .bold)).foregroundStyle(C.dim).padding(.top, 12).padding(.bottom, 4)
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
            if err { EmptyBox(title: "ما كدرنا نجيب الترتيب") }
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
                    Text("الفريق").frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 32)
                    ForEach(["لعب", "ف", "ت", "خ", "±"], id: \.self) { Text($0).frame(width: 28) }
                    Text("نقاط").frame(width: 38)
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
