import SwiftUI

/* 2.4.0: الرئيسيّة بنفس ترتيب الموقع — عنوان + أيّام + فلتر + بطولات + شريط مباشر + الأبرز + مربّعات + صفوف */

private let BIG: Set<String> = ["Real Madrid", "Barcelona", "Atlético Madrid", "Atletico Madrid", "Manchester City", "Manchester United", "Liverpool", "Arsenal", "Chelsea", "Tottenham Hotspur",
    "Bayern Munich", "Borussia Dortmund", "Paris Saint-Germain", "Juventus", "Internazionale", "Inter Milan", "AC Milan", "Napoli", "Al Hilal", "Al Nassr", "Al Ittihad", "Al Ahli"]
private func featScore(_ m: Match, _ favs: Set<String>) -> Double {
    var s = 0.0
    if favs.contains(m.h.id) || favs.contains(m.a.id) { s += 1000 }
    if m.state == "in" { s += 300 } else if m.state == "pre" && m.date.timeIntervalSinceNow < 3 * 3600 { s += 120 } else if m.state == "post" { s -= 50 }
    s += (BIG.contains(m.h.en) ? 90 : 0) + (BIG.contains(m.a.en) ? 90 : 0)
    s += 40 - 2.0 * Double(LPRIO[m.slug] ?? 20)
    return s
}
func pickFeatured(_ evs: [Match], favs: Set<String>) -> Match? { evs.max { featScore($0, favs) < featScore($1, favs) } }

private let WD_AR = ["الأحد", "الإثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
private let WD_EN = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
private var WD: [String] { Lang.en ? WD_EN : WD_AR }
private func ago(_ t: Date?) -> String {
    guard let t else { return "" }
    let s = Int(Date().timeIntervalSince(t))
    if Lang.en { return s < 45 ? "just now" : s < 3600 ? "\(s / 60)m ago" : "\(s / 3600)h ago" }
    return s < 45 ? "قبل لحظات" : s < 3600 ? "قبل \(s / 60) د" : "قبل \(s / 3600) س"
}
func hm24(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "HH:mm"; return f.string(from: d) }

struct MatchesView: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var acc: Acc
    @ObservedObject private var al = Alerts.shared
    @State private var off = 0
    @State private var filter = "all"
    @State private var lf = "all"
    @State private var list: [Match]? = nil
    @State private var err = false
    @State private var tick = 0
    @State private var okAt: Date? = nil
    @State private var toast: String? = nil

    private func isMine(_ m: Match) -> Bool {
        store.favs.contains(m.h.id) || store.favs.contains(m.a.id) || store.reminds.contains(m.id) || al.leagues.contains(m.slug)
    }

    var body: some View {
        let all = list ?? []
        let live = all.filter { $0.state == "in" }
        let mineN = all.filter(isMine).count
        let base = filter == "live" ? live : filter == "mine" ? all.filter(isMine) : all
        let shown = lf == "all" ? base : base.filter { $0.slug == lf }
        let groups = Dictionary(grouping: shown, by: { $0.slug }).sorted { (LPRIO[$0.key] ?? 99) < (LPRIO[$1.key] ?? 99) }
        let lgCount: [(String, Int)] = Dictionary(grouping: all, by: { $0.slug }).map { ($0.key, $0.value.count) }.sorted { (LPRIO[$0.0] ?? 99) < (LPRIO[$1.0] ?? 99) }
        let feat = pickFeatured(all, favs: store.favs)

        ScrollView {
            LazyVStack(spacing: 0) {
                topBar
                titleBlock
                dayStrip
                segment(all: all.count, live: live.count, mine: mineN)
                if lgCount.count > 1 { leagueChips(lgCount) }
                if !live.isEmpty { Ticker(live: live).padding(.horizontal, 12).padding(.bottom, 12) }

                if list == nil && !err {
                    ForEach(0..<5, id: \.self) { i in Skel(h: i == 0 ? 260 : 64).padding(.horizontal, 16).padding(.vertical, 6) }
                } else if err {
                    EmptyBox(title: L("ما كدرنا نجيب المباريات", "Couldn't load matches"), body_: L("تأكّد من النت وجرّب مرّة ثانية.", "Check your connection and try again."), action: L("جرّب مرّة ثانية", "Try again")) { tick += 1 }
                } else {
                    if filter == "all" && lf == "all", let feat {
                        Spotlight(m: feat, off: off) { nav.tab = "live" }.padding(.horizontal, 12).padding(.vertical, 6)
                        Bento(evs: all, off: off, mine: mineN) { filter = $0 }.padding(.horizontal, 12).padding(.vertical, 6)
                    }
                    if groups.isEmpty {
                        let et: String = filter == "live" ? L("ماكو مباريات مباشرة هسّه", "No live matches right now") : filter == "mine" ? L("ما عندك متابعات هاليوم", "Nothing you follow on this day") : L("ماكو مباريات بهاليوم", "No matches on this day")
                        let eb: String = filter == "mine" && store.favs.isEmpty ? L("افتح أيّ مباراة ودوس «تابِع» جنب الفريق حتى يصير من فرقك.", "Open any match and tap “Follow” next to a team to add it to your teams.") : ""
                        EmptyBox(title: et, body_: eb)
                    }
                    ForEach(groups, id: \.key) { slug, ms in group(slug, ms) }
                }
            }.padding(.bottom, 24)
        }
        .refreshable { tick += 1 }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast).font(rx(13, .semibold)).foregroundStyle(C.turf).padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Capsule().fill(C.chalk)).padding(.bottom, 16).transition(.opacity)
            }
        }
        .task(id: "\(off)-\(tick)") {
            err = false
            if tick == 0 { list = nil }
            while !Task.isCancelled {
                do { list = try await fetchDay(off); err = false; okAt = Date() } catch { if list == nil { err = true } }
                if off != 0 { break }
                let lv = list?.contains { $0.state == "in" } ?? false
                try? await Task.sleep(nanoseconds: (lv ? 25 : 90) * 1_000_000_000)
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Brand(); Spacer()
                NavigationLink(value: Route.alerts) {
                    Image(systemName: "bell").font(.system(size: 16, weight: .semibold)).foregroundStyle(C.chalk)
                        .frame(width: 38, height: 38).overlay(Circle().stroke(C.line, lineWidth: 1))
                }
                Button { nav.tab = "me" } label: {
                    if let me = acc.me {
                        HStack(spacing: 6) { Coin(size: 16); Text("\(me.coins)").font(anton(16)).foregroundStyle(C.gold) }
                            .padding(.horizontal, 12).padding(.vertical, 7).background(Capsule().fill(C.turf2)).overlay(Capsule().stroke(C.line, lineWidth: 1))
                    } else {
                        Text(L("ادخل", "Sign in")).font(rx(13, .bold)).foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8).background(Capsule().fill(C.brand))
                    }
                }.buttonStyle(.plain)
            }.padding(.horizontal, 16).padding(.vertical, 10)
            Rectangle().fill(C.line).frame(height: 1)
        }
    }

    private var titleBlock: some View {
        let d = dayStart(off)
        let title: String = off == 0 ? L("مباريات اليوم", "Today's matches") : off == 1 ? L("مباريات باچر", "Tomorrow's matches") : off == -1 ? L("مباريات أمس", "Yesterday's matches") : L("مباريات \(dayLong(d))", "Matches · \(dayLong(d))")
        return VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(rx(28, .heavy)).foregroundStyle(C.chalk)
            Text(L("\(dayLong(d))، بتوقيت جهازك", "\(dayLong(d)) · your local time")).font(rx(13)).foregroundStyle(C.mute)
            HStack {
                TimelineView(.periodic(from: .now, by: 20)) { _ in
                    Text(okAt == nil ? L("يحدّث…", "Updating…") : L("المصدر ESPN، حُدِّث \(ago(okAt))", "Source: ESPN · updated \(ago(okAt))")).font(rx(12)).foregroundStyle(C.dim)
                }
                Spacer()
                Button { tick += 1 } label: { Image(systemName: "arrow.clockwise").font(.system(size: 13)).foregroundStyle(C.dim).padding(6) }.buttonStyle(.plain)
            }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 6)
    }

    private var dayStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(-3...7, id: \.self) { d in
                    let on = d == off
                    let date = dayStart(d)
                    Button { off = d; lf = "all" } label: {
                        VStack(spacing: 0) {
                            Text(d == 0 || d == -1 || d == 1 ? dayLabel(d) : WD[Calendar.current.component(.weekday, from: date) - 1])
                                .font(rx(12, .semibold)).foregroundStyle(on ? C.turf : C.mute).lineLimit(1)
                            Text("\(Calendar.current.component(.day, from: date))").font(anton(24)).foregroundStyle(on ? C.turf : C.chalk)
                        }.frame(width: 66).padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 14).fill(on ? C.chalk : Color.clear))
                    }.buttonStyle(.plain)
                }
            }.padding(.horizontal, 12)
        }
    }

    private func segment(all: Int, live: Int, mine: Int) -> some View {
        HStack(spacing: 0) {
            ForEach([("all", L("الكلّ", "All"), all), ("live", L("مباشر", "Live"), live), ("mine", L("متابعاتي", "Following"), mine)], id: \.0) { item in
                let on = filter == item.0
                Button { filter = item.0 } label: {
                    HStack(spacing: 6) {
                        if item.0 == "live" && live > 0 { LiveDot() }
                        Text(item.1).font(rx(14, .bold)).foregroundStyle(on ? C.turf : C.chalk)
                        Text("\(item.2)").font(rx(12, .semibold)).foregroundStyle(on ? C.turf.opacity(0.55) : C.dim)
                    }.padding(.horizontal, 14).padding(.vertical, 8).background(Capsule().fill(on ? C.chalk : Color.clear))
                }.buttonStyle(.plain)
            }
        }.padding(4).background(Capsule().fill(C.turf2)).overlay(Capsule().stroke(C.line, lineWidth: 1))
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.vertical, 12)
    }

    private func leagueChips(_ lgCount: [(String, Int)]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                LgChip(name: L("كلّ البطولات", "All competitions"), logo: "", n: nil, on: lf == "all") { lf = "all" }
                ForEach(lgCount, id: \.0) { item in
                    LgChip(name: LNAME[item.0] ?? item.0, logo: LLOGO[item.0] ?? "", n: item.1, on: lf == item.0) { lf = lf == item.0 ? "all" : item.0 }
                }
            }.padding(.horizontal, 16)
        }.padding(.bottom, 12)
    }

    @ViewBuilder private func group(_ slug: String, _ ms: [Match]) -> some View {
        HStack(spacing: 8) {
            Rectangle().fill(C.brand).frame(width: 3, height: 18)
            Logo(url: LLOGO[slug] ?? "", size: 22)
            Text(LNAME[slug] ?? slug).font(rx(16, .heavy)).foregroundStyle(C.chalk)
            Spacer()
            Text("\(ms.count)").font(rx(12, .semibold)).foregroundStyle(C.dim)
        }.padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 8)
        CardBox {
            VStack(spacing: 0) {
                ForEach(Array(ms.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                    NavigationLink(value: Route.match(m.slug, m.id, m)) {
                        MatchRow(m: m, bell: store.reminds.contains(m.id), mine: store.favs.contains(m.h.id) || store.favs.contains(m.a.id)) {
                            let on = store.toggleRemind(m)
                            show(on ? L("تابعناها: راح يوصلك تنبيه قبل البداية وبكلّ هدف", "Following: you'll get alerts before kick-off and for every goal") : L("ألغينا متابعة المباراة", "Match unfollowed"))
                        }
                    }.buttonStyle(.plain)
                }
            }
        }.padding(.horizontal, 12)
    }

    private func show(_ s: String) {
        withAnimation { toast = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { withAnimation { toast = nil } }
    }
}

private struct LgChip: View {
    let name: String; let logo: String; let n: Int?; let on: Bool; let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 6) {
                if !logo.isEmpty { Logo(url: logo, size: 18) }
                Text(name).font(rx(13, .semibold)).foregroundStyle(on ? C.turf : C.chalk).lineLimit(1)
                if let n { Text("\(n)").font(rx(12, .medium)).foregroundStyle(on ? C.turf.opacity(0.55) : C.dim) }
            }.padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(on ? C.chalk : C.turf2)).overlay(Capsule().stroke(on ? C.chalk : C.line, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

struct ScoreBox: View {
    let s: String; var big = false
    var body: some View {
        Text(s.isEmpty ? "0" : s).font(anton(big ? 20 : 14)).foregroundStyle(C.turf).padding(.horizontal, big ? 8 : 5)
            .background(RoundedRectangle(cornerRadius: big ? 8 : 5).fill(C.chalk))
    }
}

/* شريط المباشر: يمشي لحاله مثل شريط LED بالموقع */
private struct Ticker: View {
    let live: [Match]
    @State private var w: CGFloat = 0
    @State private var go = false
    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) { LiveDot(color: .white); Text(L("مباشر", "LIVE")).font(rx(13, .heavy)).foregroundStyle(.white) }
                .padding(.horizontal, 12).frame(maxHeight: .infinity).background(C.brand)
            GeometryReader { g in
                HStack(spacing: 0) { items; items }
                    .fixedSize()
                    .background(GeometryReader { x in Color.clear.onAppear { w = x.size.width / 2 } })
                    .offset(x: go ? (Lang.en ? -w : w) : 0)
                    .frame(width: g.size.width, alignment: Lang.en ? .leading : .trailing)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            withAnimation(.linear(duration: Double(max(w, 200)) / 34).repeatForever(autoreverses: false)) { go = true }
                        }
                    }
            }.clipped()
        }.frame(height: 42)
            .background(RoundedRectangle(cornerRadius: 12).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 12).stroke(C.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    private var items: some View {
        HStack(spacing: 0) {
            ForEach(live) { m in
                NavigationLink(value: Route.match(m.slug, m.id, m)) {
                    HStack(spacing: 6) {
                        Text(status(m).1).font(rx(12, .bold)).foregroundStyle(C.live)
                        Text(m.h.name).font(rx(13, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                        ScoreBox(s: m.h.score); Text("-").font(rx(12)).foregroundStyle(C.dim); ScoreBox(s: m.a.score)
                        Text(m.a.name).font(rx(13, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                    }.padding(.horizontal, 12)
                }.buttonStyle(.plain)
                Circle().fill(C.line).frame(width: 4, height: 4)
            }
        }
    }
}

/* «الأبرز اليوم»: لون الفريقين + أسماء عملاقة خلفهم */
private struct Spotlight: View {
    let m: Match; let off: Int; let watch: () -> Void
    var body: some View {
        let hc = heroCol(m.h.color, m.h.alt, Color(hex: 0x2A2F3A))
        let same = heroKey(m.h.color, m.h.alt) == heroKey(m.a.color, m.a.alt)
        let ac = same ? heroCol(m.a.alt, "", Color(hex: 0x1B1E25)) : heroCol(m.a.color, m.a.alt, Color(hex: 0x3A2F2F))
        let st = status(m)
        let soon = m.state == "pre" && m.date.timeIntervalSinceNow < 1800
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text(off < 0 ? L("كانت الأبرز", "Match of the day") : off > 0 ? L("الأبرز بهذا اليوم", "Top match") : L("الأبرز اليوم", "Today's top match")).font(rx(12, .heavy)).foregroundStyle(C.brand)
                    .padding(.horizontal, 12).padding(.vertical, 5).background(Capsule().fill(Color.white))
                Spacer()
                Logo(url: LLOGO[m.slug] ?? "", size: 18)
                Text(LNAME[m.slug] ?? "").font(rx(12, .semibold)).foregroundStyle(Color.white.opacity(0.85)).lineLimit(1)
            }
            HStack(alignment: .center, spacing: 0) {
                team(m.h)
                mid(st.0, st.1).frame(width: 132)
                team(m.a)
            }.padding(.top, 16)
            NavigationLink(value: Route.match(m.slug, m.id, m)) {
                HStack(spacing: 12) {
                    Text(L("تفاصيل المباراة", "Match details")).font(rx(15, .heavy)).foregroundStyle(C.turf)
                    Image(systemName: Lang.en ? "chevron.right" : "chevron.left").font(.system(size: 13, weight: .bold)).foregroundStyle(Color.white)
                        .frame(width: 30, height: 30).background(Circle().fill(C.brand))
                }.padding(.leading, 22).padding(.trailing, 6).padding(.vertical, 6).background(Capsule().fill(Color.white))
            }.buttonStyle(.plain).padding(.top, 18)
            if m.state == "in" || soon {
                Button(action: watch) {
                    HStack(spacing: 6) { Image(systemName: "play.fill").font(.system(size: 13)); Text(L("شاهد البثّ", "Watch live")).font(rx(14, .bold)) }
                        .foregroundStyle(Color.white).padding(.horizontal, 22).padding(.vertical, 9)
                        .overlay(Capsule().stroke(Color.white.opacity(0.7), lineWidth: 1.5))
                }.buttonStyle(.plain).padding(.top, 10)
            }
        }
        .padding(16)
        .background(
            ZStack {
                LinearGradient(stops: [.init(color: hc, location: 0), .init(color: hc, location: 0.5), .init(color: ac, location: 0.5), .init(color: ac, location: 1)],
                               startPoint: UnitPoint(x: Lang.en ? 0 : 1, y: 0), endPoint: UnitPoint(x: Lang.en ? 1 : 0, y: 1))
                Color.black.opacity(0.38)
                VStack(alignment: .leading, spacing: -14) {
                    Text(m.a.en.uppercased()).font(anton(64)).foregroundStyle(Color.white.opacity(0.07)).lineLimit(1).fixedSize()
                    Text(m.h.en.uppercased()).font(anton(64)).foregroundStyle(Color.white.opacity(0.07)).lineLimit(1).fixedSize()
                }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(.top, 40)
            }.environment(\.layoutDirection, .leftToRight)
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.08), lineWidth: 1))
    }
    @ViewBuilder private func mid(_ cls: String, _ txt: String) -> some View {
        VStack(spacing: 4) {
            if cls == "pre" || cls == "off" {
                Text(cls == "off" ? txt : hm(m.date)).font(anton(34)).foregroundStyle(Color.white).minimumScaleFactor(0.6).lineLimit(1)
                if cls == "pre" {
                    TimelineView(.periodic(from: .now, by: 30)) { _ in
                        Text(countdown(m.date)).font(rx(11, .semibold)).foregroundStyle(Color.white.opacity(0.75)).multilineTextAlignment(.center)
                    }
                }
            } else {
                HStack(spacing: 6) { Text(m.h.score); Text("-").foregroundStyle(Color.white.opacity(0.7)); Text(m.a.score) }
                    .font(anton(56)).foregroundStyle(Color.white)
                HStack(spacing: 4) {
                    if cls == "live" { LiveDot(color: .white) }
                    Text(txt).font(rx(11, .bold)).foregroundStyle(Color.white)
                }.padding(.horizontal, 8).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 6).fill(cls == "live" ? C.brand : Color.black.opacity(0.4)))
            }
        }
    }
    private func team(_ s: Side) -> some View {
        VStack(spacing: 8) {
            Logo(url: s.logo, size: 58).frame(width: 78, height: 78).background(Circle().fill(Color.white.opacity(0.1)))
            Text(s.name).font(rx(16, .heavy)).foregroundStyle(Color.white).lineLimit(2).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity)
    }
    private func countdown(_ d: Date) -> String {
        let ms = d.timeIntervalSinceNow
        if ms <= 0 { return L("تبدأ هسّه", "Starting now") }
        if ms > 86400 { return dayLong(d) }
        let h = Int(ms) / 3600, mi = Int(ms) % 3600 / 60
        return h > 0 ? L("تبدأ بعد \(h) س و\(mi) د", "Starts in \(h)h \(mi)m") : L("تبدأ بعد \(mi) دقيقة", "Starts in \(mi) min")
    }
}

/* مربّعات الأرقام */
private struct Bento: View {
    let evs: [Match]; let off: Int; let mine: Int; let setFilter: (String) -> Void
    var body: some View {
        let live = evs.filter { $0.state == "in" }.count
        let goals = evs.filter { $0.state != "pre" }.reduce(0) { $0 + (Int($1.h.score) ?? 0) + (Int($1.a.score) ?? 0) }
        let day = off == 0 ? "اليوم" : off == -1 ? "أمس" : off == 1 ? "باچر" : "هذا اليوم"
        let dayEn = off == 0 ? "today" : off == -1 ? "yesterday" : off == 1 ? "tomorrow" : "on this day"
        let liveTxt: String = live > 0 ? L("\(live) \(live == 1 ? "مباراة تنلعب" : "مباريات تنلعب") هسّه", "\(live) \(live == 1 ? "match" : "matches") live now") : L("ماكو مباراة تنلعب هسّه", "No matches live now")
        let nx = evs.filter { $0.state == "pre" && $0.date > Date() }.min { $0.date < $1.date }
        return VStack(spacing: 8) {
            Button { setFilter("all") } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("مباريات \(day)", "Matches \(dayEn)")).font(rx(15, .heavy)).foregroundStyle(C.chalk)
                        HStack(spacing: 5) {
                            if live > 0 { LiveDot() }
                            Text(liveTxt).font(rx(12, .medium)).foregroundStyle(C.mute)
                        }
                    }
                    Spacer()
                    Text("\(evs.count)").font(anton(56)).foregroundStyle(C.chalk)
                }.modifier(TileBg())
            }.buttonStyle(.plain)
            HStack(spacing: 8) {
                Button { setFilter("all") } label: {
                    VStack(alignment: .leading) {
                        Text(L("أهداف \(day)", "Goals \(dayEn)")).font(rx(13, .bold)).foregroundStyle(C.mute)
                        Text("\(goals)").font(anton(40)).foregroundStyle(C.chalk)
                    }.modifier(TileBg())
                }.buttonStyle(.plain)
                Button { setFilter("mine") } label: {
                    VStack(alignment: .leading) {
                        Text(L("فرقك ومتابعاتك", "Your teams & follows")).font(rx(13, .bold)).foregroundStyle(C.mute)
                        Text("\(mine)").font(anton(40)).foregroundStyle(C.chalk)
                        if mine == 0 { Text(L("ضيف فريقك", "Add your team")).font(rx(11, .medium)).foregroundStyle(C.dim) }
                    }.modifier(TileBg())
                }.buttonStyle(.plain)
            }
            if let nx {
                NavigationLink(value: Route.match(nx.slug, nx.id, nx)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(L("المباراة الجاية", "Next match")).font(rx(13, .bold)).foregroundStyle(C.mute)
                        HStack(spacing: 8) {
                            Logo(url: nx.h.logo, size: 26)
                            Text(nx.h.name).font(rx(14, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(hm24(nx.date)).font(anton(18)).foregroundStyle(C.brand)
                            Spacer(minLength: 4)
                            Text(nx.a.name).font(rx(14, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                            Logo(url: nx.a.logo, size: 26)
                        }
                    }.modifier(TileBg())
                }.buttonStyle(.plain)
            }
        }
    }
}

private struct TileBg: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(C.turf2))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line, lineWidth: 1))
    }
}

/* صفّ المباراة: عمود الحالة بالبداية مثل الموقع */
struct MatchRow: View {
    let m: Match; let bell: Bool; var mine = false; let onBell: () -> Void
    var body: some View {
        let st = status(m)
        let cls = st.0, txt = st.1
        return HStack(spacing: 0) {
            Rectangle().fill(mine ? C.brand : Color.clear).frame(width: 3)
            VStack(alignment: .leading, spacing: 1) {
                if cls == "pre" {
                    Text(hm24(m.date)).font(anton(17)).foregroundStyle(C.chalk)
                    Text(L("لم تبدأ", "Upcoming")).font(rx(10, .medium)).foregroundStyle(C.dim)
                } else if cls == "live" {
                    Text(txt).font(rx(13, .heavy)).foregroundStyle(C.live).lineLimit(1)
                    if !m.sname.contains("HALFTIME") { Text(L("مباشرة", "Live")).font(rx(10, .semibold)).foregroundStyle(C.live) }
                } else if cls == "off" {
                    Text(txt).font(rx(12, .semibold)).foregroundStyle(C.dim)
                } else {
                    Text(isAET(m) ? L("انتهت\nبعد الإضافيّ", "AET") : L("انتهت", "FT")).font(rx(11, .semibold)).foregroundStyle(C.dim)
                }
            }.frame(width: 58, alignment: .leading).padding(.leading, 8)
            HStack(spacing: 6) {
                Text(m.h.name).font(rx(13, cls == "ft" && m.a.win ? .medium : .bold)).foregroundStyle(cls == "ft" && m.a.win ? C.mute : C.chalk)
                    .lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
                Logo(url: m.h.logo, size: 24)
                HStack(spacing: 3) {
                    if cls == "pre" || cls == "off" { Text("-").font(rx(14)).foregroundStyle(C.dim) }
                    else { ScoreBox(s: m.h.score); Text("-").font(rx(12)).foregroundStyle(C.dim); ScoreBox(s: m.a.score) }
                }.frame(width: 60)
                Logo(url: m.a.logo, size: 24)
                Text(m.a.name).font(rx(13, cls == "ft" && m.h.win ? .medium : .bold)).foregroundStyle(cls == "ft" && m.h.win ? C.mute : C.chalk)
                    .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.vertical, 14)
            if m.state != "post" {
                Button(action: onBell) {
                    Image(systemName: bell ? "bell.fill" : "bell").foregroundStyle(bell ? C.gold : C.dim).frame(width: 38, height: 38)
                }.buttonStyle(.plain)
            } else { Color.clear.frame(width: 38, height: 38) }
        }.fixedSize(horizontal: false, vertical: true).contentShape(Rectangle())
    }
}
