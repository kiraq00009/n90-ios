import SwiftUI

/* ——— شاشة التنبيهات: فرقك · مبارياتك الجاية · شنو يوصلك · بطولات كاملة ——— */
struct AlertsView: View {
    @EnvironmentObject var al: Alerts
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @State private var tested = false

    var body: some View {
        let _ = al.rev
        let up = al.plan.filter { !al.done($0.id) }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if !al.allowed {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) { Image(systemName: "bell.slash.fill").foregroundStyle(C.live); Text(L("التنبيهات مطفّية", "Notifications are off")).font(rx(16, .heavy)).foregroundStyle(C.chalk) }
                        Text(L("فعّلها حتى يوصلك تذكير قبل مبارياتك وصفّارة البداية والأهداف.", "Turn them on to get reminders before your matches, kick-off and goals.")).font(rx(13)).foregroundStyle(C.mute)
                        Btn(title: L("فعّل التنبيهات", "Turn on notifications")) {
                            Task {
                                if !(await al.ask()), let u = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(u) }
                            }
                        }
                    }.padding(16).background(RoundedRectangle(cornerRadius: 16).fill(C.live.opacity(0.1))).overlay(RoundedRectangle(cornerRadius: 16).stroke(C.live.opacity(0.35)))
                }

                sec(L("فرقك", "Your teams"), L("اختار فرقك ويوصلك كلّشي عن مبارياتهم", "Pick your teams and get everything about their matches"))
                TeamGrid()

                sec(L("مبارياتك الجاية", "Your upcoming matches"), up.isEmpty ? L("ماكو مباريات لفرقك اليوم أو باچر", "None of your teams play today or tomorrow") : "")
                if !up.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(up.enumerated()), id: \.element.id) { i, p in
                            if i > 0 { Rectangle().fill(C.line).frame(height: 1) }
                            PlanRow(p: p)
                        }
                    }.background(RoundedRectangle(cornerRadius: 16).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))
                }

                sec(L("شنو يوصلك", "What you'll get"), "")
                VStack(spacing: 0) {
                    ForEach(Array(Alerts.KINDS.enumerated()), id: \.element.0) { i, k in
                        if i > 0 { Rectangle().fill(C.line).frame(height: 1).padding(.leading, 14) }
                        Toggle(isOn: Binding(get: { al.on(k.0) }, set: { al.set(k.0, $0) })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(k.1).font(rx(15, .bold)).foregroundStyle(C.chalk)
                                Text(k.2).font(rx(12)).foregroundStyle(C.mute)
                            }
                        }.tint(C.brand).padding(.horizontal, 14).padding(.vertical, 10)
                    }
                }.background(RoundedRectangle(cornerRadius: 16).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))

                sec(L("بطولات كاملة", "Whole competitions"), L("كلّ مباريات البطولة، مو بس فرقك", "Every match in the competition, not just your teams"))
                VStack(spacing: 0) {
                    ForEach(Array(LEAGUES.prefix(12).enumerated()), id: \.element.0) { i, l in
                        if i > 0 { Rectangle().fill(C.line).frame(height: 1).padding(.leading, 14) }
                        Toggle(isOn: Binding(get: { al.leagues.contains(l.0) }, set: { al.setLeague(l.0, $0) })) {
                            HStack(spacing: 10) { Logo(url: LLOGO[l.0] ?? "", size: 22); Text(LNAME[l.0] ?? l.1).font(rx(14, .semibold)).foregroundStyle(C.chalk) }
                        }.tint(C.brand).padding(.horizontal, 14).padding(.vertical, 8)
                    }
                }.background(RoundedRectangle(cornerRadius: 16).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))

                Button { Task { await al.demo(); tested = true } } label: {
                    HStack(spacing: 8) { Image(systemName: "bell.and.waves.left.and.right.fill"); Text(tested ? L("وصلك؟ جرّب مرّة ثانية", "Got it? Try again") : L("جرّب تنبيه هدف", "Send a test goal alert")).font(rx(14, .bold)) }
                        .foregroundStyle(C.chalk).frame(maxWidth: .infinity).frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 14).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
                }.buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 6) {
                    Label(L("شلون تشتغل بالآيفون", "How it works on iPhone"), systemImage: "info.circle").font(rx(13, .bold)).foregroundStyle(C.mute)
                    Text(L("التذكير قبل المباراة وصفّارة البداية يوصلون دايمًا حتى لو التطبيق مسدود. الأهداف والطرد والنتيجة توصل فورًا والتطبيق مفتوح أو بالخلفيّة قريب، والآيفون يصحّي التطبيق بين فترة وفترة حتى يلحگ الباقي.", "Pre-match reminders and kick-off alerts always arrive, even when the app is closed. Goals, red cards and results arrive instantly while the app is open or recently in the background, and iOS wakes the app from time to time to catch up."))
                        .font(rx(12)).foregroundStyle(C.dim).lineSpacing(3)
                }.padding(.top, 4)
            }.padding(16).padding(.bottom, 20)
        }
        .background(C.turf)
        .navigationTitle(L("التنبيهات", "Notifications")).navigationBarTitleDisplayMode(.inline)
        .task(id: phase) { if phase == .active { await al.checkAuth(); await al.replan() } }
    }

    private func sec(_ t: String, _ s: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(rx(18, .heavy)).foregroundStyle(C.chalk)
            if !s.isEmpty { Text(s).font(rx(12)).foregroundStyle(C.mute) }
        }
    }
}

private struct PlanRow: View {
    let p: Alerts.P
    @EnvironmentObject var al: Alerts
    @EnvironmentObject var nav: Nav
    var body: some View {
        let off = al.muted.contains(p.id)
        let started = p.date <= Date()
        HStack(spacing: 10) {
            HStack(spacing: -8) { Logo(url: p.hl, size: 30); Logo(url: p.al, size: 30) }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(p.h) × \(p.a)").font(rx(14, .bold)).foregroundStyle(off ? C.dim : C.chalk).lineLimit(1)
                HStack(spacing: 5) {
                    if started { LiveDot(); Text(L("مباشر هسّه", "Live now")).font(rx(12, .bold)).foregroundStyle(C.live) }
                    else { Text((Calendar.current.isDateInToday(p.date) ? L("اليوم ", "Today ") : L("باچر ", "Tomorrow ")) + hm(p.date)).font(rx(12, .semibold)).foregroundStyle(C.mute) }
                    Text("· " + p.why).font(rx(12)).foregroundStyle(C.dim).lineLimit(1)
                }
            }
            Spacer()
            Button { al.mute(p.id, !off) } label: {
                Image(systemName: off ? "bell.slash" : "bell.fill").foregroundStyle(off ? C.dim : C.gold).frame(width: 38, height: 38)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 10).contentShape(Rectangle())
        .onTapGesture { nav.tab = "m"; var np = NavigationPath(); np.append(Route.match(p.slug, p.id, nil)); nav.path = np }
    }
}
