import SwiftUI
import UIKit
import EventKit
import EventKitUI

/* 2.5: توقّع النتيجة + ترتيب المتوقّعين + صفحة اللاعب + ضغط المباراة + صورة النتيجة + التقويم — نفس الموقع والأندرويد */

/* ——— توقّعاتي محفوظة بالجهاز ——— */
enum Preds {
    private static let K = "n90pred"
    static func get(_ mid: String) -> (Int, Int)? {
        guard let v = (UserDefaults.standard.dictionary(forKey: K) as? [String: String])?[mid] else { return nil }
        let p = v.split(separator: "-"); guard p.count == 2 else { return nil }
        return (Int(p[0]) ?? 0, Int(p[1]) ?? 0)
    }
    static func put(_ mid: String, _ h: Int, _ a: Int) {
        var d = (UserDefaults.standard.dictionary(forKey: K) as? [String: String]) ?? [:]
        d[mid] = "\(h)-\(a)"
        if d.count > 220 { for k in d.keys.prefix(40) { d.removeValue(forKey: k) } }
        UserDefaults.standard.set(d, forKey: K)
    }
}

/* ——— بطاقة التوقّع + شنو توقّع الناس ——— */
struct PredBox: View {
    let m: Match
    @EnvironmentObject var acc: Acc
    @EnvironmentObject var nav: Nav
    @State private var h = 1
    @State private var a = 1
    @State private var saved: String? = nil
    @State private var busy = false
    @State private var crowd: J? = nil
    @State private var msg = ""
    @State private var ready = false

    private var open: Bool { m.state == "pre" && m.date.timeIntervalSinceNow > 30 }

    var body: some View {
        Group {
            if open || saved != nil || ((crowd?["n"] as? NSNumber)?.intValue ?? 0) > 0 {
                CardBox {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(open ? L("توقّع النتيجة", "Predict the score") : L("توقّعات المباراة", "Match predictions")).font(rx(16, .heavy)).foregroundStyle(C.chalk)
                        if open {
                            Text(L("إذا صاب توقّعك بالضبط تربح عملات، والاتّجاه الصحيح يعطيك نقطة بالترتيب.", "Nail the exact score to win coins; the right outcome earns you a point in the rankings.")).font(rx(12)).foregroundStyle(C.dim).padding(.top, 2)
                            HStack(spacing: 4) {
                                stepper(m.h, $h)
                                Text("-").font(anton(30)).foregroundStyle(C.dim)
                                stepper(m.a, $a)
                            }.padding(.vertical, 14)
                            Btn(title: saved == nil ? L("ثبّت توقّعي", "Lock in prediction") : saved == "\(h)-\(a)" ? L("توقّعك مثبّت ✓", "Prediction locked ✓") : L("حدّث توقّعي", "Update prediction"), busy: busy) { save() }
                                .disabled(saved == "\(h)-\(a)").opacity(saved == "\(h)-\(a)" ? 0.6 : 1)
                            if !msg.isEmpty { Text(msg).font(rx(12, .medium)).foregroundStyle(C.mute).padding(.top, 8) }
                        } else if let sv = saved {
                            result(sv).padding(.top, 10)
                        }
                        if let c = crowd, ((c["n"] as? NSNumber)?.intValue ?? 0) > 0 { CrowdBar(m: m, c: c).padding(.top, 14) }
                    }.padding(16)
                }.padding(.horizontal, 12).padding(.top, 10)
            }
        }
        .task(id: m.id) {
            if !ready { if let p = Preds.get(m.id) { h = p.0; a = p.1; saved = "\(p.0)-\(p.1)" }; ready = true }
            crowd = try? await acc.predCrowd(m.id)
        }
    }

    private func stepper(_ s: Side, _ v: Binding<Int>) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) { Logo(url: s.logo, size: 22); Text(s.name).font(rx(13, .bold)).foregroundStyle(C.chalk).lineLimit(1) }
            HStack(spacing: 6) {
                stepBtn("minus", v.wrappedValue > 0) { v.wrappedValue -= 1 }
                Text("\(v.wrappedValue)").font(anton(34)).foregroundStyle(C.chalk).frame(width: 50)
                stepBtn("plus", v.wrappedValue < 15) { v.wrappedValue += 1 }
            }
        }.frame(maxWidth: .infinity)
    }
    private func stepBtn(_ icon: String, _ on: Bool, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) { Image(systemName: icon).font(.system(size: 15, weight: .bold)).foregroundStyle(on ? C.chalk : C.dim).frame(width: 38, height: 38).background(Circle().fill(C.turf3)) }
            .buttonStyle(.plain).disabled(!on)
    }
    private func result(_ sv: String) -> some View {
        let p = sv.split(separator: "-").map { Int($0) ?? 0 }
        let fh = Int(m.h.score), fa = Int(m.a.score)
        var g = -1
        if m.state == "post", let fh, let fa, p.count == 2 {
            g = (p[0] == fh && p[1] == fa) ? 3 : ((p[0] - p[1]).signum() == (fh - fa).signum() ? 1 : 0)
        }
        return HStack {
            Text(L("توقّعك", "Your pick")).font(rx(13, .semibold)).foregroundStyle(C.mute)
            Spacer()
            Text("\u{200E}\(p.first ?? 0) - \(p.last ?? 0)").font(anton(20)).foregroundStyle(C.chalk)
            if g >= 0 { Text(g == 3 ? L("بالضبط! +3", "Exact! +3") : g == 1 ? L("الاتّجاه صح +1", "Right outcome +1") : L("ما صاب", "Missed")).font(rx(13, .bold)).foregroundStyle(g == 3 ? C.gold : g == 1 ? C.win : C.dim) }
        }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(C.turf3))
    }
    private func save() {
        let hh = h, aa = a
        guard acc.logged else {
            Preds.put(m.id, hh, aa); saved = "\(hh)-\(aa)"
            msg = L("حفظنا توقّعك بالجهاز. سجّل دخول حتى يدخل الترتيب وتربح عملات.", "Saved on this device. Sign in to enter the rankings and win coins.")
            nav.wantLogin = true; nav.tab = "me"; return
        }
        busy = true
        Task {
            do { try await acc.pred(m.id, m.slug, hh, aa); Preds.put(m.id, hh, aa); saved = "\(hh)-\(aa)"; msg = L("ثبّتنا توقّعك \(hh) - \(aa)", "Prediction locked: \(hh) - \(aa)"); crowd = try? await acc.predCrowd(m.id) }
            catch { msg = error.localizedDescription }
            busy = false
        }
    }
}

private struct CrowdBar: View {
    let m: Match; let c: J
    var body: some View {
        let n = max(1, (c["n"] as? NSNumber)?.intValue ?? 1)
        let ph = Double((c["h"] as? NSNumber)?.intValue ?? 0) * 100 / Double(n)
        let pd = Double((c["d"] as? NSNumber)?.intValue ?? 0) * 100 / Double(n)
        let pa = max(0, 100 - ph - pd)
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(L("شنو توقّع الناس", "What fans predict")).font(rx(13, .bold)).foregroundStyle(C.chalk); Spacer(); Text(L("\(n) توقّع", "\(n) \(n == 1 ? "prediction" : "predictions")")).font(rx(12, .medium)).foregroundStyle(C.dim) }
            GeometryReader { g in
                HStack(spacing: 2) {
                    if ph > 0 { Rectangle().fill(C.brand).frame(width: max(2, (g.size.width - 4) * ph / 100)) }
                    if pd > 0 { Rectangle().fill(C.dim).frame(width: max(2, (g.size.width - 4) * pd / 100)) }
                    if pa > 0 { Rectangle().fill(C.chalk) }
                }.clipShape(RoundedRectangle(cornerRadius: 5))
            }.frame(height: 10)
            HStack {
                Text(L("فوز \(m.h.name) \u{200E}\(Int(ph.rounded()))%", "\(m.h.name) \(Int(ph.rounded()))%")).lineLimit(1)
                Spacer(); Text(L("تعادل \u{200E}\(Int(pd.rounded()))%", "Draw \(Int(pd.rounded()))%")); Spacer()
                Text(L("فوز \(m.a.name) \u{200E}\(Int(pa.rounded()))%", "\(m.a.name) \(Int(pa.rounded()))%")).lineLimit(1)
            }.font(rx(11, .semibold)).foregroundStyle(C.mute)
            if !c.s("top").isEmpty { Text(L("أكثر نتيجة متوقّعة: \u{200E}\(c.s("top").replacingOccurrences(of: "-", with: " - "))", "Most predicted: \(c.s("top").replacingOccurrences(of: "-", with: " - "))")).font(rx(12, .medium)).foregroundStyle(C.dim) }
        }
    }
}

/* ——— أزرار: شارك الصورة / أضف للتقويم / ترتيب المتوقّعين ——— */
struct MatchActs: View {
    let m: Match
    var evs: [Ev] = []
    @State private var shareItems: [Any]? = nil
    @State private var busy = false
    @State private var cal = false
    var body: some View {
        HStack(spacing: 8) {
            act(busy ? L("لحظة…", "One sec…") : L("شارك الصورة", "Share image")) {
                guard !busy else { return }; busy = true
                Task { let img = await shareImage(m, evs); busy = false
                    if let img { shareItems = [img, URL(string: "\(Net.SITE)/90min/#/m/\(m.slug)/\(m.id)")!] } }
            }
            if m.state == "pre" { act(L("أضف للتقويم", "Add to calendar")) {
                if #available(iOS 17, *) { cal = true }
                else { EKEventStore().requestAccess(to: .event) { _, _ in DispatchQueue.main.async { cal = true } } }
            } }
            NavigationLink(value: Route.rank) { label(L("ترتيب المتوقّعين", "Predictor rankings")) }.buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.top, 10)
        .sheet(isPresented: Binding(get: { shareItems != nil }, set: { if !$0 { shareItems = nil } })) { ActivitySheet(items: shareItems ?? []) }
        .sheet(isPresented: $cal) { CalSheet(m: m).ignoresSafeArea() }
    }
    private func label(_ s: String) -> some View {
        Text(s).font(rx(12, .bold)).foregroundStyle(C.chalk).lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 12).stroke(C.line, lineWidth: 1))
    }
    private func act(_ s: String, _ tap: @escaping () -> Void) -> some View { Button(action: tap) { label(s) }.buttonStyle(.plain) }
}

struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}

/* التقويم: شاشة «حدث جديد» الجاهزة من النظام، المستخدم يحفظ بنفسه */
struct CalSheet: UIViewControllerRepresentable {
    let m: Match
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Co { Co(dismiss) }
    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let st = EKEventStore(), v = EKEventEditViewController()
        v.eventStore = st; v.editViewDelegate = context.coordinator
        let e = EKEvent(eventStore: st)
        e.title = "\(m.h.name) × \(m.a.name)"; e.startDate = m.date; e.endDate = m.date.addingTimeInterval(2 * 3600)
        e.location = m.venue.isEmpty ? nil : m.venue
        e.notes = "\(LNAME[m.slug] ?? "")\n\(Net.SITE)/90min/#/m/\(m.slug)/\(m.id)"
        e.addAlarm(EKAlarm(relativeOffset: -900))
        v.event = e
        return v
    }
    func updateUIViewController(_ c: EKEventEditViewController, context: Context) {}
    final class Co: NSObject, EKEventEditViewDelegate {
        let dismiss: DismissAction
        init(_ d: DismissAction) { dismiss = d }
        func eventEditViewController(_ c: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { dismiss() }
    }
}

/* ——— صورة النتيجة 1080×1350 (نفس تصميم الموقع) ——— */
private func loadUI(_ u: String) async -> UIImage? {
    guard !u.isEmpty, let url = URL(string: u) else { return nil }
    guard let r = try? await URLSession.shared.data(from: url) else { return nil }
    return UIImage(data: r.0)
}
@MainActor func shareImage(_ m: Match, _ evs: [Ev] = []) async -> UIImage? {
    async let lh = loadUI(m.h.logo), la = loadUI(m.a.logo)
    let card = ShareCard(m: m, lh: await lh, la: await la, evs: evs)
    let r = ImageRenderer(content: card); r.scale = 1
    return r.uiImage
}
private struct ShareCard: View {
    let m: Match; let lh: UIImage?; let la: UIImage?; var evs: [Ev] = []
    var body: some View {
        let K = kitCols(m)
        let (cls, txt) = status(m)
        let chip = m.state == "pre" ? dayLong(m.date) : txt
        ZStack(alignment: .topLeading) {
            Lang.en ? K.a : K.h
            Path { p in p.move(to: .zero); p.addLine(to: CGPoint(x: 1080 * 0.42, y: 0)); p.addLine(to: CGPoint(x: 1080 * 0.58, y: 1350)); p.addLine(to: CGPoint(x: 0, y: 1350)); p.closeSubpath() }.fill(Lang.en ? K.h : K.a)
            LinearGradient(stops: [.init(color: Color(hex: 0x0A0B0E, 0.35), location: 0), .init(color: Color(hex: 0x0A0B0E, 0.55), location: 0.55), .init(color: Color(hex: 0x0A0B0E, 0.92), location: 1)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                Text(LNAME[m.slug] ?? "").font(rx(36, .semibold)).foregroundStyle(.white.opacity(0.85)).padding(.top, 84)
                HStack(alignment: .top, spacing: 0) {
                    if Lang.en { team(m.h, lh); team(m.a, la) }     // 2.7.0 بالإنكليزي: المضيف يسار
                    else { team(m.a, la); team(m.h, lh) }            // المضيف يمين
                }.padding(.top, 140)
                Text(m.state == "pre" ? hm(m.date) : (Lang.en ? "\(m.h.score)  -  \(m.a.score)" : "\(m.a.score)  -  \(m.h.score)")).font(anton(m.state == "pre" ? 220 : 300)).foregroundStyle(.white).padding(.top, 20).lineLimit(1)
                Text(chip).font(rx(40, .bold)).foregroundStyle(cls == "live" ? .white : Color(hex: 0x0E1014))
                    .padding(.horizontal, 35).frame(height: 74).background(Capsule().fill(cls == "live" ? C.brand : .white))
                if m.state != "pre" {     // الهدّافين: الضيف يسار والمضيف يمين، سطرين لكلّ فريق
                    let G = evs.filter { $0.kind == "goal" && !$0.who.isEmpty }
                    HStack(alignment: .top) {
                        scorers(G.filter { $0.home == Lang.en }, .leading)
                        Spacer()
                        scorers(G.filter { $0.home != Lang.en }, .trailing)
                    }.padding(.horizontal, 90).padding(.top, 34)
                }
                Spacer()
                HStack {
                    Text("premium.dawwirli.watch/90min").font(rx(30, .semibold)).foregroundStyle(.white.opacity(0.7))
                    Spacer()
                    if Lang.en {
                        Text("90").font(anton(64)).foregroundStyle(C.brand)
                        Text("Minutes").font(rx(46, .heavy)).foregroundStyle(.white)
                    } else {
                        Text("دقيقة").font(rx(46, .heavy)).foregroundStyle(.white)
                        Text("90").font(anton(64)).foregroundStyle(C.brand)
                    }
                }.padding(.horizontal, 70).padding(.bottom, 56)
                C.brand.frame(height: 10)
            }.frame(width: 1080, height: 1350)
        }
        .frame(width: 1080, height: 1350)
        .environment(\.layoutDirection, .leftToRight)
    }
    private func line(_ e: Ev) -> String { "\u{26BD} \(e.who.split(separator: " ").last.map(String.init) ?? e.who) \(e.min.replacingOccurrences(of: "'+", with: "+"))\(e.og ? L(" (ع)", " (OG)") : "")" }
    private func scorers(_ L: [Ev], _ al: HorizontalAlignment) -> some View {
        let n = L.count > 2 ? [line(L[0]), line(L[1]) + "  +\(L.count - 2)"] : L.map { line($0) }
        return VStack(alignment: al, spacing: 6) { ForEach(n, id: \.self) { Text($0).font(rx(28, .semibold)).foregroundStyle(.white.opacity(0.88)).lineLimit(1) } }
    }
    private func team(_ s: Side, _ i: UIImage?) -> some View {
        VStack(spacing: 30) {
            if let i { Image(uiImage: i).resizable().scaledToFit().frame(width: 240, height: 240).shadow(color: .black.opacity(0.45), radius: 20, y: 18) }
            else { Color.clear.frame(width: 240, height: 240) }
            Text(s.name).font(rx(46, .heavy)).foregroundStyle(.white).lineLimit(1).frame(maxWidth: 420)
        }.frame(maxWidth: .infinity)
    }
}

/* ——— ضغط المباراة ——— */
struct MomCard: View {
    let m: Match; let mo: Mom
    var body: some View {
        let K = kitCols(m)
        CardBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack { Text(L("ضغط المباراة", "Momentum")).font(rx(16, .heavy)).foregroundStyle(C.chalk); Spacer(); Text(L("تسديدات وركنيّات كلّ ٥ دقايق", "Shots & corners per 5 min")).font(rx(11, .medium)).foregroundStyle(C.dim) }
                legend(m.h.name, K.h)
                let en = Lang.en      // 2.7.0: بالإنكليزي الوقت يمشي من اليسار لليمين
                Canvas { ctx, size in
                    let nb = mo.nb, bw = size.width / CGFloat(nb), mid = size.height / 2
                    let mx = max(1, mo.h.max() ?? 1, mo.a.max() ?? 1)
                    ctx.fill(Path(CGRect(x: 0, y: mid - 0.5, width: size.width, height: 1)), with: .color(C.line))
                    let htx = CGFloat(45.0 / Double(nb * 5)) * size.width
                    let ht = en ? htx : size.width - htx
                    ctx.fill(Path(CGRect(x: ht, y: 4, width: 1, height: size.height - 8)), with: .color(C.dim.opacity(0.5)))
                    for i in 0..<nb {
                        let x0 = (en ? CGFloat(i) * bw : size.width - CGFloat(i + 1) * bw) + 1.5, w = bw - 3
                        let hh = CGFloat(mo.h[i] / mx) * (mid - 6), ah = CGFloat(mo.a[i] / mx) * (mid - 6)
                        if hh > 0.5 { ctx.fill(Path(roundedRect: CGRect(x: x0, y: mid - hh, width: w, height: hh), cornerRadius: 2), with: .color(vis(K.h))) }
                        if ah > 0.5 { ctx.fill(Path(roundedRect: CGRect(x: x0, y: mid, width: w, height: ah), cornerRadius: 2), with: .color(vis(K.a))) }
                    }
                    for (mn, home) in mo.goals {
                        let gxx = CGFloat(mn / Double(nb * 5)) * size.width
                        let gx = en ? gxx : size.width - gxx, gy: CGFloat = home ? 10 : size.height - 10
                        ctx.fill(Path(ellipseIn: CGRect(x: gx - 6, y: gy - 6, width: 12, height: 12)), with: .color(.white))
                        ctx.fill(Path(ellipseIn: CGRect(x: gx - 2.5, y: gy - 2.5, width: 5, height: 5)), with: .color(Color(hex: 0x111111)))
                    }
                }
                .frame(height: 120).environment(\.layoutDirection, .leftToRight)
                legend(m.a.name, K.a)
                HStack { Text(L("البداية", "KO")); Spacer(); Text(L("الاستراحة", "HT")); Spacer(); Text("\(mo.nb * 5)'") }.font(rx(10, .medium)).foregroundStyle(C.dim)
            }.padding(14)
        }
    }
    private func vis(_ c: Color) -> Color {
        let u = UIColor(c); var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        u.getRed(&r, green: &g, blue: &b, alpha: &a)
        return lum([Double(r * 255), Double(g * 255), Double(b * 255)]) < 0.035 ? Color(hex: 0x787C86) : c
    }
    private func legend(_ n: String, _ c: Color) -> some View { HStack(spacing: 6) { Circle().fill(vis(c)).frame(width: 9, height: 9); Text(n).font(rx(12, .semibold)).foregroundStyle(C.mute) } }
}

/* ——— ترتيب المتوقّعين ——— */
struct RankView: View {
    @EnvironmentObject var acc: Acc
    @EnvironmentObject var nav: Nav
    @State private var w = "w"
    @State private var d: J? = nil
    @State private var err = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("3 نقاط للنتيجة بالضبط، ونقطة للاتّجاه الصحيح (فوز/تعادل).", "3 points for the exact score, 1 point for the right outcome (win/draw).")).font(rx(13)).foregroundStyle(C.mute).padding(.horizontal, 16)
                HStack(spacing: 8) { Chip(text: L("هالأسبوع", "This week"), on: w == "w") { w = "w" }; Chip(text: L("هالشهر", "This month"), on: w == "m") { w = "m" } }.padding(.horizontal, 16)
                if err { EmptyBox(title: L("ما كدرنا نجيب الترتيب", "Couldn't load rankings"), body_: L("تأكّد من النت وارجع جرّب.", "Check your connection and try again.")) }
                else if let j = d {
                    CardBox {
                        Group {
                            if !acc.logged {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(L("سجّل دخول حتى تدخل الترتيب وتربح عملات", "Sign in to join the rankings and win coins")).font(rx(14, .bold)).foregroundStyle(C.chalk)
                                    Btn(title: L("ادخل أو سوّي حساب", "Sign in or create account")) { nav.wantLogin = true; nav.tab = "me" }
                                }
                            } else if let me = j.o("me") {
                                HStack { Text(L("مركزك", "Your rank")).font(rx(13, .semibold)).foregroundStyle(C.mute); Spacer(); Text("#\(me.s("rk"))").font(anton(26)).foregroundStyle(C.gold); Text(L("\(me.s("pts")) نقطة", "\(me.s("pts")) pts")).font(rx(14, .bold)).foregroundStyle(C.chalk).padding(.leading, 12) }
                            } else {
                                Text(L("بعدك ما عندك توقّعات محسومة بهالفترة. توقّع مباراة وارجع.", "No settled predictions in this period yet. Predict a match and check back.")).font(rx(13, .medium)).foregroundStyle(C.mute)
                            }
                        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    }.padding(.horizontal, 12)
                    let top = j.a("top")
                    if top.isEmpty { EmptyBox(title: L("ماكو توقّعات محسومة بعد", "No settled predictions yet"), body_: L("أوّل ما تخلص المباريات يطلع الترتيب.", "Rankings appear as soon as matches finish.")) }
                    else {
                        CardBox {
                            VStack(spacing: 0) {
                                ForEach(Array(top.enumerated()), id: \.offset) { i, r in
                                    if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                                    row(r)
                                }
                            }
                        }.padding(.horizontal, 12)
                    }
                } else { Skel(h: 320).padding(.horizontal, 12) }
            }.padding(.vertical, 12)
        }
        .background(C.turf)
        .navigationTitle(L("ترتيب المتوقّعين", "Predictor rankings")).navigationBarTitleDisplayMode(.inline)
        .task(id: w) { d = nil; err = false; do { d = try await acc.predTop(w) } catch { err = true } }
    }
    private func row(_ r: J) -> some View {
        let rk = Int(r.s("rk")) ?? 0, mine = r.s("id") == acc.me?.id
        let av = r.s("av")
        return HStack(spacing: 10) {
            Text("\(rk)").font(anton(18)).foregroundStyle(rk == 1 ? C.gold : rk == 2 ? Color(hex: 0xC9CED6) : rk == 3 ? Color(hex: 0xCD8A55) : C.mute).frame(width: 26)
            ZStack {
                C.turf3
                if av.hasPrefix("kt_") { ItemImage(id: av) }
                else if av.hasPrefix("av-"), let u = URL(string: "\(Net.SITE)/90min/social/u/\(av)") { AsyncImage(url: u) { ph in if let i = ph.image { i.resizable().scaledToFill() } else { C.turf3 } } }
                else { Text(String(r.s("n").prefix(1))).font(rx(15, .heavy)).foregroundStyle(C.chalk) }
            }.frame(width: 36, height: 36).clipShape(Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(r.s("n")).font(rx(14, .bold)).foregroundStyle(C.chalk).lineLimit(1)
                Text(L("\(r.s("c")) توقّع · \(r.s("ex")) بالضبط", "\(r.s("c")) predictions · \(r.s("ex")) exact")).font(rx(11, .medium)).foregroundStyle(C.dim)
            }
            Spacer()
            Text(r.s("pts")).font(anton(22)).foregroundStyle(C.chalk); Text(L("نقطة", "pts")).font(rx(11, .medium)).foregroundStyle(C.dim)
        }.padding(.horizontal, 14).padding(.vertical, 10).background(mine ? C.brand.opacity(0.12) : .clear)
    }
}

/* ——— صفحة اللاعب ——— */
private let POSN = ["Goalkeeper": "حارس مرمى", "Defender": "مدافع", "Midfielder": "لاعب وسط", "Forward": "مهاجم"]
private let NAT = ["England": "إنكلترا", "Spain": "إسبانيا", "France": "فرنسا", "Germany": "ألمانيا", "Italy": "إيطاليا", "Portugal": "البرتغال",
    "Brazil": "البرازيل", "Argentina": "الأرجنتين", "Netherlands": "هولندا", "Belgium": "بلجيكا", "Croatia": "كرواتيا", "Uruguay": "الأوروغواي",
    "Colombia": "كولومبيا", "Norway": "النرويج", "Denmark": "الدنمارك", "Sweden": "السويد", "Scotland": "اسكتلندا", "Wales": "ويلز",
    "Ireland": "أيرلندا", "Republic of Ireland": "أيرلندا", "Egypt": "مصر", "Morocco": "المغرب", "Algeria": "الجزائر", "Tunisia": "تونس",
    "Saudi Arabia": "السعوديّة", "Jordan": "الأردن", "Qatar": "قطر", "United Arab Emirates": "الإمارات", "Senegal": "السنغال",
    "Nigeria": "نيجيريا", "Ghana": "غانا", "Côte d'Ivoire": "ساحل العاج", "Ivory Coast": "ساحل العاج", "Cameroon": "الكاميرون", "Mali": "مالي",
    "Japan": "اليابان", "South Korea": "كوريا الجنوبيّة", "Korea Republic": "كوريا الجنوبيّة", "USA": "أمريكا", "United States": "أمريكا",
    "Mexico": "المكسيك", "Canada": "كندا", "Switzerland": "سويسرا", "Austria": "النمسا", "Poland": "بولندا", "Turkey": "تركيا", "Türkiye": "تركيا",
    "Serbia": "صربيا", "Ukraine": "أوكرانيا", "Georgia": "جورجيا", "Ecuador": "الإكوادور", "Chile": "تشيلي", "Paraguay": "باراغواي"]

struct PGame: Hashable { var res, opp, oppLogo: String; var away: Bool; var score: String; var g, ast, yc, rc: Int; var role, slug, ev: String }
struct PInfo {
    var name, last, jersey, team, teamLogo: String; var tcol: Color; var tlum: Double
    var facts: [(String, String)]; var totals: [(String, Int)]; var cols: [String]; var splits: [(String, [String])]; var games: [PGame]
}

func loadPlayer(_ id: String) async throws -> PInfo {
    let base = "\(Net.API)/common/v3/sports/soccer/athletes/\(id)"
    guard let a = try await Net.json(base, ttl: 3600).o("athlete") else { throw URLError(.cannotParseResponse) }
    let o = (try? await Net.json(base + "/overview", ttl: 1800)) ?? [:]
    let t = a.o("team") ?? [:]
    let hex = t.s("color").isEmpty ? "3A3F4A" : t.s("color")
    let hv = UInt32(hex, radix: 16) ?? 0x3A3F4A
    let rgb = [Double((hv >> 16) & 255), Double((hv >> 8) & 255), Double(hv & 255)]
    let st = o.o("statistics") ?? [:]; let names = (st["names"] as? [String]) ?? []
    func col(_ k: String) -> Int { names.firstIndex(of: k) ?? -1 }
    func sv(_ s: J, _ i: Int) -> String { let v = (s["stats"] as? [Any]) ?? []; guard i >= 0, i < v.count else { return "0" }; return (v[i] as? String) ?? (v[i] as? NSNumber)?.stringValue ?? "0" }
    func dv(_ v: Any) -> Double { if let n = v as? NSNumber { return n.doubleValue }; return Double((v as? String) ?? "") ?? 0 }
    let splits: [J] = st.a("splits").filter { s in
        let v: [Any] = (s["stats"] as? [Any]) ?? []
        return v.contains { dv($0) > 0 }
    }
    let club = splits.filter { $0.s("teamId") == t.s("id") }
    func sum(_ k: String) -> Int { let i = col(k); return i < 0 ? 0 : club.reduce(0) { $0 + Int(Double(sv($1, i)) ?? 0) } }
    var cm = 0
    let dh = a.s("displayHeight")
    if let r = dh.range(of: #"(\d+)'\s*(\d+)""#, options: .regularExpression) {
        let ns = dh[r].components(separatedBy: CharacterSet.decimalDigits.inverted).filter { !$0.isEmpty }.compactMap { Int($0) }
        if ns.count == 2 { cm = Int((Double(ns[0] * 12 + ns[1]) * 2.54).rounded()) }
    }
    let pos = a.o("position")
    let posRaw = (pos?.s("displayName") ?? "") == "Unknown" ? "" : (pos?.s("displayName") ?? "")
    let posT = Lang.en ? posRaw : (POSN[pos?.s("name") ?? ""] ?? posRaw)
    let nat = Lang.en ? a.s("citizenship") : (NAT[a.s("citizenship")] ?? a.s("citizenship"))
    let age = Int(a.s("age")) ?? 0
    let facts = [(L("المركز", "Position"), posT), (L("العمر", "Age"), age > 0 ? L("\(age) سنة", "\(age)") : ""), (L("الجنسيّة", "Nationality"), nat), (L("الطول", "Height"), cm > 0 ? L("\(cm) سم", "\(cm) cm") : ""), (L("الرقم", "Shirt"), a.s("jersey"))].filter { !$0.1.isEmpty }
    let totals: [(String, Int)] = club.isEmpty ? [] : [(L("أساسي", "Starts"), sum("starts")), (L("الأهداف", "Goals"), sum("totalGoals")), (L("الصناعة", "Assists"), sum("goalAssists")),
        (L("التسديدات", "Shots"), sum("totalShots")), (L("على المرمى", "On target"), sum("shotsOnTarget")), (L("الإنذارات", "Yellows"), sum("yellowCards"))]
    let C0 = [("starts", L("أساسي", "ST")), ("totalGoals", L("أهداف", "G")), ("goalAssists", L("صناعة", "A")), ("totalShots", L("تسديد", "SH")), ("yellowCards", L("إنذار", "YC")), ("redCards", L("طرد", "RC"))].filter { col($0.0) >= 0 }
    let rows = splits.map { s -> (String, [String]) in
        let n = LNAME[s.s("leagueSlug")] ?? s.s("displayName").replacingOccurrences(of: #"^\d{4}(-\d{2})?\s*"#, with: "", options: .regularExpression)
        return (n, C0.map { sv(s, col($0.0)) })
    }
    let gl = o.o("gameLog") ?? [:]; let gs = gl.a("statistics").first ?? [:]
    let gn = (gs["names"] as? [String]) ?? []; let evm = gl.o("events") ?? [:]
    let games: [PGame] = gs.a("events").compactMap { x in
        guard let e = evm[x.s("eventId")] as? J else { return nil }
        func gv(_ k: String) -> Int { guard let i = gn.firstIndex(of: k) else { return 0 }; return Int(Double(sv(x, i)) ?? 0) }
        let op = e.o("opponent") ?? [:]
        var lg = ""
        if let ld = try? JSONSerialization.data(withJSONObject: e["links"] ?? []), let ls = String(data: ld, encoding: .utf8),
           let r = ls.range(of: #"leagueAbbrev=[a-z0-9._]+"#, options: .regularExpression) { lg = String(ls[r].dropFirst("leagueAbbrev=".count)) }
        let role = sv(x, 0) == "Started" ? L("أساسي", "Started") : sv(x, 0) == "Sub" ? L("بديل", "Sub") : ""
        let on = Teams.ar(op)
        return PGame(res: e.s("gameResult"), opp: on.isEmpty ? op.s("displayName") : on, oppLogo: img(op.s("logo")), away: e.s("atVs") == "@", score: e.s("score"),
                     g: gv("totalGoals"), ast: gv("goalAssists"), yc: gv("yellowCards"), rc: gv("redCards"), role: role, slug: lg, ev: x.s("eventId"))
    }
    let tn = Teams.ar(t)
    return PInfo(name: a.s("displayName"), last: a.s("lastName").isEmpty ? a.s("displayName") : a.s("lastName"), jersey: a.s("jersey"),
                 team: tn.isEmpty ? t.s("displayName") : tn, teamLogo: img((t.a("logos").first ?? [:]).s("href")),
                 tcol: Color(hex: hv), tlum: lum(rgb), facts: facts, totals: totals, cols: C0.map { $0.1 }, splits: rows, games: games)
}

/* 2026-11-30 صور اللاعبين من خادمنا (ESPN/ويكيبيديا مخزّنة). فوق الرقم: إذا ما إله صورة يبقى الرقم ظاهر */
func pimgURL(_ id: String, _ name: String) -> URL? {
    guard !id.isEmpty, id.allSatisfy({ $0.isNumber }) else { return nil }
    let n = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
    return URL(string: "\(Net.SITE)/90min/social/pimg/\(id).jpg?n=\(n)")
}
/* دائرة بحروف اسم اللاعب: تبيّن تحت الصورة، وتبقى إذا ما إله صورة */
func pIni(_ n: String) -> String {
    let clean = n.folding(options: .diacriticInsensitive, locale: nil).unicodeScalars.filter { CharacterSet.letters.contains($0) || $0 == " " || $0 == "-" || $0 == "'" }
    let w = String(String.UnicodeScalarView(clean)).split(whereSeparator: { $0 == " " }).map(String.init).filter { !$0.isEmpty }
    if w.isEmpty { return "" }
    if w.count == 1 { return String(w[0].prefix(2)).uppercased() }
    return (String(w[0].prefix(1)) + String(w[w.count - 1].prefix(1))).uppercased()
}
struct PIni: View {
    let name: String; let size: CGFloat
    var body: some View {
        Circle().fill(Color(red: 0.23, green: 0.26, blue: 0.31)).frame(width: size, height: size)
            .overlay(Text(pIni(name)).font(.system(size: max(9, size * 0.38), weight: .bold)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.6))
    }
}
struct PFace: View {
    let id: String; let name: String
    var body: some View {
        if let u = pimgURL(id, name) {
            AsyncImage(url: u) { ph in if let i = ph.image { i.resizable().scaledToFill() } else { Color.clear } }.clipShape(Circle())
        }
    }
}

struct PlayerView: View {
    let id: String
    @State private var p: PInfo? = nil
    @State private var err = false
    var body: some View {
        ScrollView {
            if let q = p { content(q) }
            else if err { EmptyBox(title: L("ما كدرنا نجيب صفحة اللاعب", "Couldn't load player"), body_: L("تأكّد من النت وارجع جرّب.", "Check your connection and try again.")) }
            else { Skel(h: 240).padding(12) }
        }
        .background(C.turf)
        .navigationTitle(p?.name ?? L("اللاعب", "Player")).navigationBarTitleDisplayMode(.inline)
        .task(id: id) { do { p = try await loadPlayer(id) } catch { err = true } }
    }
    @ViewBuilder private func content(_ q: PInfo) -> some View {
        let ink: Color = q.tlum > 0.42 ? Color(hex: 0x0E1014) : .white
        VStack(alignment: .leading, spacing: 12) {
            ZStack(alignment: .top) {
                LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                Text(q.last.uppercased()).font(anton(70)).foregroundStyle(ink.opacity(0.10)).lineLimit(1).padding(.top, 6)
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        Text(q.jersey.isEmpty ? "—" : q.jersey).font(anton(34)).foregroundStyle(ink).frame(width: 74, height: 74)
                            .background(Circle().fill(ink.opacity(0.14))).overlay(PFace(id: id, name: q.name)).overlay(Circle().stroke(ink.opacity(0.5), lineWidth: 2))
                        VStack(alignment: .leading, spacing: 2) {
                            if !q.team.isEmpty { HStack(spacing: 6) { Logo(url: q.teamLogo, size: 18); Text(q.team).font(rx(13, .semibold)).foregroundStyle(ink.opacity(0.85)) } }
                            Text(q.name).font(rx(22, .heavy)).foregroundStyle(ink).lineLimit(2)
                            if let f = q.facts.first { Text(f.1).font(rx(13, .medium)).foregroundStyle(ink.opacity(0.8)) }
                        }
                        Spacer(minLength: 0)
                    }
                    if !q.totals.isEmpty {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                            ForEach(q.totals, id: \.0) { k, v in
                                VStack(spacing: 0) { Text("\(v)").font(anton(22)).foregroundStyle(.white); Text(k).font(rx(11, .medium)).foregroundStyle(.white.opacity(0.75)) }
                                    .frame(maxWidth: .infinity).padding(.vertical, 8).background(RoundedRectangle(cornerRadius: 10).fill(.black.opacity(0.25)))
                            }
                        }
                    }
                }.padding(18)
            }
            .background(q.tcol).clipShape(RoundedRectangle(cornerRadius: 18)).padding(.horizontal, 12).padding(.top, 8)
            if q.facts.count > 1 {
                CardBox {
                    VStack(spacing: 0) {
                        ForEach(Array(q.facts.dropFirst().enumerated()), id: \.offset) { i, f in
                            if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                            HStack { Text(f.0).font(rx(13, .medium)).foregroundStyle(C.mute); Spacer(); Text(f.1).font(rx(13, .bold)).foregroundStyle(C.chalk) }.padding(.horizontal, 14).padding(.vertical, 12)
                        }
                    }
                }.padding(.horizontal, 12)
            }
            if !q.splits.isEmpty {
                CardBox {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(L("هالموسم حسب البطولة", "This season by competition")).font(rx(15, .heavy)).foregroundStyle(C.chalk).padding(.horizontal, 14).padding(.vertical, 10)
                        HStack(spacing: 0) {
                            Text(L("البطولة", "Competition")).frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(q.cols, id: \.self) { Text($0).frame(width: 40) }
                        }.font(rx(11, .semibold)).foregroundStyle(C.dim).padding(.horizontal, 14).padding(.bottom, 6)
                        ForEach(Array(q.splits.enumerated()), id: \.offset) { _, s in
                            Rectangle().fill(C.line).frame(height: 1)
                            HStack(spacing: 0) {
                                Text(s.0).font(rx(12, .semibold)).foregroundStyle(C.chalk).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                                ForEach(Array(s.1.enumerated()), id: \.offset) { _, v in Text(v).font(anton(14)).foregroundStyle(C.chalk).frame(width: 40) }
                            }.padding(.horizontal, 14).padding(.vertical, 9)
                        }
                    }.padding(.bottom, 4)
                }.padding(.horizontal, 12)
            }
            if !q.games.isEmpty {
                Text(L("آخر مبارياته", "Recent matches")).font(rx(15, .heavy)).foregroundStyle(C.chalk).padding(.horizontal, 16).padding(.top, 4)
                CardBox {
                    VStack(spacing: 0) {
                        ForEach(Array(q.games.enumerated()), id: \.offset) { i, g in
                            if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                            if g.slug.isEmpty { gameRow(g) }
                            else { NavigationLink(value: Route.match(g.slug, g.ev, nil)) { gameRow(g) }.buttonStyle(.plain) }
                        }
                    }
                }.padding(.horizontal, 12)
            }
            if q.splits.isEmpty && q.games.isEmpty { EmptyBox(title: L("ما كو أرقام لهاللاعب هسّه", "No stats for this player yet")) }
        }.padding(.bottom, 28)
    }
    private func gameRow(_ g: PGame) -> some View {
        let (rc, rt): (Color, String) = g.res == "W" ? (C.win, L("فوز", "W")) : g.res == "L" ? (Color(hex: 0xF0644B), L("خسارة", "L")) : (Color(hex: 0xD2B45A), L("تعادل", "D"))
        var tags: [String] = []
        if g.g > 0 { tags.append("⚽" + (g.g > 1 ? "×\(g.g)" : "")) }
        if g.ast > 0 { tags.append(L("صناعة", "Assist") + (g.ast > 1 ? " ×\(g.ast)" : "")) }
        if g.yc > 0 { tags.append("🟨") }; if g.rc > 0 { tags.append("🟥") }; if !g.role.isEmpty { tags.append(g.role) }
        return HStack(spacing: 10) {
            Text(rt).font(rx(11, .bold)).foregroundStyle(Color(hex: 0x0E1014)).frame(width: 48).padding(.vertical, 3).background(RoundedRectangle(cornerRadius: 6).fill(rc))
            Logo(url: g.oppLogo, size: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text((g.away ? L("خارج ضدّ ", "Away vs ") : L("ضدّ ", "vs ")) + g.opp).font(rx(13, .semibold)).foregroundStyle(C.chalk).lineLimit(1)
                if !tags.isEmpty { Text(tags.joined(separator: " · ")).font(rx(11, .medium)).foregroundStyle(C.dim) }
            }
            Spacer()
            Text("\u{200E}" + g.score).font(anton(15)).foregroundStyle(C.mute)
        }.padding(.horizontal, 12).padding(.vertical, 10).contentShape(Rectangle())
    }
}
