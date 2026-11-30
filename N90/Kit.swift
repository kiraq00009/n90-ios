import SwiftUI

/* ——— ألوان الطقم (نفس kitCols بالموقع) ——— */
private func rgb(_ h: String) -> [Double]? {
    let x = h.hasPrefix("#") ? String(h.dropFirst()) : h
    guard x.count == 6, let v = UInt32(x, radix: 16) else { return nil }
    return [Double((v >> 16) & 255), Double((v >> 8) & 255), Double(v & 255)]
}
func lum(_ c: [Double]) -> Double {
    func f(_ v: Double) -> Double { let d = v / 255; return d <= 0.03928 ? d / 12.92 : pow((d + 0.055) / 1.055, 2.4) }
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
}
private func col(_ c: [Double]) -> Color { Color(.sRGB, red: c[0] / 255, green: c[1] / 255, blue: c[2] / 255, opacity: 1) }
struct Kit { var h, hInk, a, aInk: Color }
func kitCols(_ m: Match) -> Kit {
    let h = rgb(m.h.color) ?? rgb(m.h.alt) ?? [214, 211, 196]
    var a = rgb(m.a.color) ?? rgb(m.a.alt) ?? [60, 60, 56]
    func dist(_ x: [Double], _ y: [Double]) -> Double { sqrt(pow(x[0] - y[0], 2) + pow(x[1] - y[1], 2) + pow(x[2] - y[2], 2)) }
    if dist(h, a) < 90 { if let a2 = rgb(m.a.alt), dist(h, a2) >= 90 { a = a2 } else { a = lum(h) > 0.4 ? [30, 30, 28] : [236, 234, 224] } }
    let ink = { (c: [Double]) -> Color in lum(c) > 0.42 ? Color(hex: 0x111111) : .white }
    return Kit(h: col(h), hInk: ink(h), a: col(a), aInk: ink(a))
}
func heroCol(_ hex: String, _ alt: String, _ def: Color) -> Color {
    guard let c = rgb(hex) ?? rgb(alt) else { return def }
    return lum(c) < 0.012 ? Color(hex: 0x15171C) : col(c)
}
func heroKey(_ hex: String, _ alt: String) -> String { rgb(hex) != nil ? hex.lowercased() : alt.lowercased() }

/* ——— التشكيلة على الملعب (نفس lineupLines بالموقع) ——— */
private func rxm(_ p: String, _ s: String) -> Bool { s.range(of: p, options: .regularExpression) != nil }
private func depth(_ p: String) -> Int {
    let b = p.uppercased().replacingOccurrences(of: "-[LR]$", with: "", options: .regularExpression)
    if rxm("^(G|GK)$", b) { return 0 }
    if rxm("^(CD|CB|LB|RB|D|LWB|RWB|SW|WB)$", b) { return 1 }
    if rxm("^(DM|CDM)$", b) { return 2 }
    if rxm("^(AM|CAM)$", b) { return 4 }
    if rxm("^(F|FW|LF|RF|CF|ST|S|LW|RW)$", b) { return 5 }
    return 3
}
private func lat(_ p0: String) -> Int {
    let p = p0.uppercased()
    if p.hasSuffix("-L") { return -1 }; if p.hasSuffix("-R") { return 1 }
    if rxm("^L(B|WB|M|W|F|CB)$", p) { return -2 }; if rxm("^R(B|WB|M|W|F|CB)$", p) { return 2 }
    return 0
}
func lineupLines(_ lu: Lineup?) -> [[Player]]? {
    guard let lu else { return nil }
    let st = lu.players.filter { $0.starter }
    if st.count < 11 { return nil }
    let gk = st.filter { depth($0.pos) == 0 }; if gk.count != 1 { return nil }
    let out = st.filter { $0 != gk[0] }.sorted { (depth($0.pos), $0.place) < (depth($1.pos), $1.place) }
    var rows = lu.formation.split(separator: "-").compactMap { Int($0) }.filter { $0 > 0 }
    if rows.reduce(0, +) != out.count {
        let g = Dictionary(grouping: out, by: { depth($0.pos) })
        rows = g.keys.sorted().map { g[$0]!.count }
    }
    var lines = [gk]; var i = 0
    for n in rows { let e = min(i + n, out.count); if i < e { lines.append(Array(out[i..<e]).sorted { (lat($0.pos), $0.place) < (lat($1.pos), $1.place) }) }; i += n }
    return lines
}
func badgesOf(_ evs: [Ev]) -> [String: [(String, String)]] {
    var m: [String: [(String, String)]] = [:]
    func add(_ id: String?, _ k: String, _ min: String) { if let id, !id.isEmpty { m[id, default: []].append((k, min)) } }
    for e in evs {
        switch e.kind {
        case "goal": if !e.og { add(e.ids.first, "g", e.min) }
        case "yellow", "red": add(e.ids.first, e.kind, e.min)
        case "sub": add(e.ids.first, "in", e.min); add(e.ids.count > 1 ? e.ids[1] : nil, "out", e.min)
        default: break
        }
    }
    return m
}

struct PitchCard: View {
    let m: Match; let d: Detail
    var body: some View {
        let K = kitCols(m)
        let lh = lineupLines(d.home), la = lineupLines(d.away)
        let bad = badgesOf(d.events)
        VStack(spacing: 12) {
            CardBox {
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Logo(url: m.h.logo, size: 24)
                        Text(m.h.name).font(rx(14, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(d.home?.formation ?? "").font(anton(16)).foregroundStyle(C.mute)
                        Text(d.away?.formation ?? "").font(anton(16)).foregroundStyle(C.mute).padding(.leading, 10)
                        Spacer(minLength: 4)
                        Text(m.a.name).font(rx(14, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                        Logo(url: m.a.logo, size: 24)
                    }.padding(.horizontal, 14).padding(.vertical, 12)
                    if let lh, let la {
                        GeometryReader { g in
                            let W = g.size.width, H = g.size.height
                            ZStack(alignment: .topLeading) {
                                PitchLines()
                                ForEach(Array([(lh, true), (la, false)].enumerated()), id: \.offset) { _, side in
                                    let (lines, home) = side
                                    let n = lines.count
                                    ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                                        ForEach(Array(line.enumerated()), id: \.offset) { j, pl in
                                            let f = n > 1 ? Double(i) / Double(n - 1) : 0
                                            let u = Double(j + 1) / Double(line.count + 1)
                                            let vy = home ? 0.07 + f * 0.37 : 0.93 - f * 0.37
                                            let vx = home ? 0.08 + (1 - u) * 0.84 : 0.08 + u * 0.84
                                            NavigationLink(value: Route.player(pl.id)) {
                                                PitchPlayer(p: pl, bg: home ? K.h : K.a, ink: home ? K.hInk : K.aInk, b: bad[pl.id] ?? [])
                                            }.buttonStyle(.plain).disabled(pl.id.isEmpty)
                                                .frame(width: 76).position(x: W * vx, y: H * vy + 8)
                                        }
                                    }
                                }
                            }
                        }
                        .environment(\.layoutDirection, .leftToRight)
                        .aspectRatio(0.66, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 12)).padding(.horizontal, 10)
                        HStack(spacing: 14) {
                            key(L("هدف", "Goal")) { Ball() }; key(L("إنذار", "Yellow")) { CardDot(c: C.gold) }; key(L("طرد", "Red")) { CardDot(c: C.live) }
                            key(L("طلع بدقيقة", "Subbed off")) { Text("60↓").font(rx(10, .bold)).foregroundStyle(C.mute) }
                            Spacer()
                        }.padding(.horizontal, 14).padding(.vertical, 10)
                    } else {
                        HStack(alignment: .top) {
                            ForEach([d.home, d.away].indices, id: \.self) { k in
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach((k == 0 ? d.home : d.away)?.players.filter { $0.starter } ?? [], id: \.self) { p in
                                        HStack { Text(p.num).font(anton(13)).foregroundStyle(C.mute).frame(width: 24); Text(p.name).font(rx(12, .semibold)).foregroundStyle(C.chalk).lineLimit(1) }
                                    }
                                }.frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }.padding(12)
                    }
                }
            }
            CardBox {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("البدلاء", "Substitutes")).font(rx(16, .heavy)).foregroundStyle(C.chalk).padding(.horizontal, 14).padding(.vertical, 10)
                    ForEach([(m.h, d.home), (m.a, d.away)].indices, id: \.self) { k in
                        let s = k == 0 ? m.h : m.a
                        let sb = ((k == 0 ? d.home : d.away)?.players.filter { !$0.starter } ?? []).sorted { $0.subIn && !$1.subIn }
                        if !sb.isEmpty {
                            HStack(spacing: 8) { Logo(url: s.logo, size: 20); Text(s.name).font(rx(14, .bold)).foregroundStyle(C.chalk) }.padding(.horizontal, 14).padding(.vertical, 6)
                            ForEach(sb, id: \.self) { p in
                                let inn = bad[p.id]?.first { $0.0 == "in" }
                                HStack(spacing: 6) {
                                    Text(p.num).font(anton(14)).foregroundStyle(p.subIn ? C.chalk : C.dim).frame(width: 28, alignment: .leading)
                                    PIni(name: p.name, size: 26).overlay(PFace(id: p.id, name: p.name))
                                    Text(p.name).font(rx(13, p.subIn ? .semibold : .regular)).foregroundStyle(p.subIn ? C.chalk : C.dim).lineLimit(1)
                                    Spacer()
                                    ForEach(Array((bad[p.id] ?? []).filter { $0.0 != "in" && $0.0 != "out" }.enumerated()), id: \.offset) { _, b in pitchBadge(b.0, b.1) }
                                    if let inn { Text("↑ \(inn.1)").font(rx(12, .bold)).foregroundStyle(C.win) }
                                }.padding(.horizontal, 14).padding(.vertical, 5).contentShape(Rectangle())
                                .overlay { if !p.id.isEmpty { NavigationLink(value: Route.player(p.id)) { Color.clear }.buttonStyle(.plain) } }
                            }
                            Rectangle().fill(C.line).frame(height: 1).padding(.top, 4)
                        }
                    }
                }.padding(.bottom, 6)
            }
        }
    }
    private func key<V: View>(_ l: String, @ViewBuilder _ i: () -> V) -> some View { HStack(spacing: 4) { i(); Text(l).font(rx(11, .medium)).foregroundStyle(C.dim) } }
}

@ViewBuilder func pitchBadge(_ k: String, _ min: String) -> some View {
    switch k {
    case "g": Ball()
    case "yellow": CardDot(c: C.gold)
    case "red": CardDot(c: C.live)
    case "out": Text((min.components(separatedBy: "'").first ?? min) + "↓").font(rx(8, .bold)).foregroundStyle(.white).padding(.horizontal, 2).background(RoundedRectangle(cornerRadius: 3).fill(C.brand))
    default: EmptyView()
    }
}
struct Ball: View { var body: some View { Circle().fill(.white).frame(width: 11, height: 11).overlay(Circle().stroke(Color(hex: 0x111111), lineWidth: 1)).overlay(Circle().fill(Color(hex: 0x111111)).frame(width: 4, height: 4)) } }
struct CardDot: View { let c: Color; var body: some View { RoundedRectangle(cornerRadius: 1.5).fill(c).frame(width: 8, height: 11) } }

private struct PitchPlayer: View {
    let p: Player; let bg: Color; let ink: Color; let b: [(String, String)]
    var body: some View {
        VStack(spacing: 2) {
            Circle().fill(bg).frame(width: 32, height: 32)
                .overlay(Circle().stroke(.white.opacity(0.55), lineWidth: 1.5))
                .overlay(Text(p.num).font(anton(14)).foregroundStyle(ink))
                .overlay(PFace(id: p.id, name: p.name))
                .overlay(alignment: .topTrailing) {
                    HStack(spacing: 1) { ForEach(Array(b.filter { $0.0 != "in" }.prefix(3).enumerated()), id: \.offset) { _, x in pitchBadge(x.0, x.1) } }.offset(x: 10, y: -4)
                }
            Text(p.short.isEmpty ? p.name : p.short).font(rx(10, .semibold)).foregroundStyle(.white).lineLimit(1)
                .padding(.horizontal, 4).background(RoundedRectangle(cornerRadius: 4).fill(.black.opacity(0.35)))
        }
    }
}

private struct PitchLines: View {
    var body: some View {
        Canvas { ctx, size in
            let n = 10, sh = size.height / CGFloat(n)
            for i in 0..<n { ctx.fill(Path(CGRect(x: 0, y: CGFloat(i) * sh, width: size.width, height: sh)), with: .color(i % 2 == 0 ? Color(hex: 0x0E2A1C) : Color(hex: 0x0B2317))) }
            let ln = GraphicsContext.Shading.color(.white.opacity(0.22)); let sw: CGFloat = 1.6
            let p: CGFloat = 8, w = size.width - 2 * p, h = size.height - 2 * p
            ctx.stroke(Path(CGRect(x: p, y: p, width: w, height: h)), with: ln, lineWidth: sw)
            var mid = Path(); mid.move(to: CGPoint(x: p, y: p + h / 2)); mid.addLine(to: CGPoint(x: p + w, y: p + h / 2)); ctx.stroke(mid, with: ln, lineWidth: sw)
            let r = w * 0.14
            ctx.stroke(Path(ellipseIn: CGRect(x: p + w / 2 - r, y: p + h / 2 - r, width: 2 * r, height: 2 * r)), with: ln, lineWidth: sw)
            ctx.fill(Path(ellipseIn: CGRect(x: p + w / 2 - 3, y: p + h / 2 - 3, width: 6, height: 6)), with: ln)
            let bw = w * 0.56, bh = h * 0.13, s6 = w * 0.26, h6 = h * 0.05
            for y in [p, p + h - bh] { ctx.stroke(Path(CGRect(x: p + (w - bw) / 2, y: y, width: bw, height: bh)), with: ln, lineWidth: sw) }
            for y in [p, p + h - h6] { ctx.stroke(Path(CGRect(x: p + (w - s6) / 2, y: y, width: s6, height: h6)), with: ln, lineWidth: sw) }
        }
    }
}
