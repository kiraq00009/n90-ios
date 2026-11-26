import SwiftUI

struct Brand: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("90").font(anton(28)).foregroundStyle(C.brand)
            Text("دقيقة").font(rx(20, .heavy)).foregroundStyle(C.chalk)
        }
    }
}

struct MatchesView: View {
    @EnvironmentObject var store: Store
    @State private var off = 0
    @State private var filter = "all"
    @State private var list: [Match]? = nil
    @State private var err = false
    @State private var tick = 0
    @State private var toast: String? = nil

    var body: some View {
        let all = list ?? []
        let mine = all.filter { store.favs.contains($0.h.id) || store.favs.contains($0.a.id) }
        let shown = filter == "live" ? all.filter { $0.state == "in" } : filter == "mine" ? mine : all
        let groups = Dictionary(grouping: shown, by: { $0.slug }).sorted { (LPRIO[$0.key] ?? 99) < (LPRIO[$1.key] ?? 99) }

        ScrollView {
            LazyVStack(spacing: 0) {
                HStack {
                    Brand(); Spacer()
                    NavigationLink(value: Route.alerts) { Image(systemName: "bell.badge").foregroundStyle(C.chalk).padding(8) }
                    Button { tick += 1 } label: { Image(systemName: "arrow.clockwise").foregroundStyle(C.mute).padding(8) }
                }.padding(.horizontal, 16).padding(.vertical, 10)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(-3...7, id: \.self) { d in
                            let on = d == off
                            Button { off = d } label: {
                                VStack(spacing: 2) {
                                    Text(dayLabel(d)).font(rx(13, .bold)).foregroundStyle(on ? .white : C.chalk)
                                    Text(fmtDM(dayStart(d))).font(rx(11, .medium)).foregroundStyle(on ? .white.opacity(0.8) : C.dim)
                                }.padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 12).fill(on ? C.brand : C.turf2))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(on ? C.brand : C.line, lineWidth: 1))
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 12)
                }

                HStack(spacing: 8) {
                    Chip(text: "الكلّ", on: filter == "all", count: all.count) { filter = "all" }
                    Chip(text: "مباشر", on: filter == "live", count: all.filter { $0.state == "in" }.count) { filter = "live" }
                    Chip(text: "فرقي", on: filter == "mine", count: mine.count) { filter = "mine" }
                    Spacer()
                }.padding(.horizontal, 16).padding(.vertical, 12)

                if list == nil && !err {
                    ForEach(0..<5, id: \.self) { _ in Skel(h: 120).padding(.horizontal, 16).padding(.vertical, 6) }
                } else if err {
                    EmptyBox(title: "ما كدرنا نجيب المباريات", body_: "تأكّد من النت وجرّب مرّة ثانية.", action: "جرّب مرّة ثانية") { tick += 1 }
                } else if groups.isEmpty {
                    EmptyBox(title: filter == "live" ? "ماكو مباريات مباشرة هسّه" : filter == "mine" ? "فرقك ما عدها مباريات هاليوم" : "ماكو مباريات بهاليوم",
                             body_: filter == "mine" && store.favs.isEmpty ? "افتح أيّ مباراة ودوس «تابِع» جنب الفريق حتى يصير من فرقك." : "")
                } else {
                    ForEach(groups, id: \.key) { slug, ms in
                        HStack(spacing: 8) {
                            Logo(url: LLOGO[slug] ?? "", size: 22)
                            Text(LNAME[slug] ?? slug).font(rx(14, .bold)).foregroundStyle(C.chalk)
                            Spacer()
                            Text("\(ms.count)").font(rx(12, .medium)).foregroundStyle(C.dim)
                        }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
                        CardBox {
                            VStack(spacing: 0) {
                                ForEach(Array(ms.enumerated()), id: \.element.id) { i, m in
                                    if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                                    NavigationLink(value: Route.match(m.slug, m.id, m)) {
                                        MatchRow(m: m, bell: store.reminds.contains(m.id)) {
                                            let on = store.toggleRemind(m)
                                            show(on ? "تابعناها: راح يوصلك تنبيه قبل البداية وبكلّ هدف" : "ألغينا متابعة المباراة")
                                        }
                                    }.buttonStyle(.plain)
                                }
                            }
                        }.padding(.horizontal, 12)
                    }
                }
            }.padding(.bottom, 24)
        }
        .refreshable { tick += 1 }
        .overlay(alignment: .bottom) {
            if let toast { Text(toast).font(rx(13, .semibold)).foregroundStyle(C.turf).padding(.horizontal, 16).padding(.vertical, 10).background(Capsule().fill(C.chalk)).padding(.bottom, 16).transition(.opacity) }
        }
        .task(id: "\(off)-\(tick)") {
            err = false
            if tick == 0 { list = nil }
            while !Task.isCancelled {
                do { list = try await fetchDay(off); err = false } catch { if list == nil { err = true } }
                if off != 0 { break }
                let live = list?.contains { $0.state == "in" } ?? false
                try? await Task.sleep(nanoseconds: (live ? 30 : 120) * 1_000_000_000)
            }
        }
    }

    private func show(_ s: String) {
        withAnimation { toast = s }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { withAnimation { toast = nil } }
    }
}

func fmtDM(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d/M"; return f.string(from: d) }

struct MatchRow: View {
    let m: Match; let bell: Bool; let onBell: () -> Void
    var body: some View {
        let (cls, txt) = status(m)
        HStack(spacing: 0) {
            TeamCell(s: m.h, lost: cls == "ft" && m.a.win)
            VStack(spacing: 2) {
                if cls == "pre" || cls == "off" {
                    Text(txt).font(rx(15, .bold)).foregroundStyle(cls == "off" ? C.dim : C.chalk).multilineTextAlignment(.center)
                } else {
                    Score(h: m.h.score, a: m.a.score, size: 24)
                    HStack(spacing: 4) {
                        if cls == "live" { LiveDot() }
                        Text(txt).font(rx(11, .semibold)).foregroundStyle(cls == "live" ? C.live : C.dim).lineLimit(1)
                    }
                }
            }.frame(width: 92)
            TeamCell(s: m.a, lost: cls == "ft" && m.h.win)
            if m.state != "post" {
                Button(action: onBell) {
                    Image(systemName: bell ? "bell.fill" : "bell").foregroundStyle(bell ? C.gold : C.dim).frame(width: 34, height: 34)
                }.buttonStyle(.plain)
            } else { Color.clear.frame(width: 34, height: 34) }
        }.padding(.horizontal, 12).padding(.vertical, 12).contentShape(Rectangle())
    }
}

private struct TeamCell: View {
    let s: Side; let lost: Bool
    var body: some View {
        VStack(spacing: 6) {
            Logo(url: s.logo, size: 34)
            Text(s.name).font(rx(13, lost ? .medium : .bold)).foregroundStyle(lost ? C.mute : C.chalk).lineLimit(2).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity)
    }
}

/* النتيجة: صاحب الأرض يمين (HStack بالاتّجاه العربيّ) */
struct Score: View {
    let h: String; let a: String; let size: CGFloat
    var body: some View {
        HStack(spacing: size * 0.25) { Text(h); Text("-"); Text(a) }.font(anton(size)).foregroundStyle(C.chalk)
    }
}
