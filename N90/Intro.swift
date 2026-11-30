import SwiftUI

/* ——— الافتتاحيّة: العدّاد يركض من 00 إلى 90 ويوقف ——— */
struct SplashView: View {
    let done: () -> Void
    @State private var n = 0
    @State private var glow = false
    var body: some View {
        ZStack {
            C.turf.ignoresSafeArea()
            Circle().fill(C.brand.opacity(0.22)).frame(width: 320, height: 320).blur(radius: 70).scaleEffect(glow ? 1.15 : 0.7)
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Text(String(format: "%02d", n)).font(anton(76)).foregroundStyle(C.brand).monospacedDigit()
                        .frame(width: 96).environment(\.layoutDirection, .leftToRight)
                    Text(L("دقيقة", "Minutes")).font(rx(38, .heavy)).foregroundStyle(C.chalk)
                }
                Capsule().fill(C.line).frame(width: 150, height: 4)
                    .overlay(alignment: .leading) { Capsule().fill(C.brand).frame(width: 150 * CGFloat(n) / 90, height: 4) }
                    .environment(\.layoutDirection, .leftToRight)
            }
        }
        .task {
            withAnimation(.easeOut(duration: 1.1)) { glow = true }
            for i in stride(from: 0, through: 90, by: 3) {
                n = i
                try? await Task.sleep(nanoseconds: UInt64(14_000_000 + i * 120_000))
            }
            try? await Task.sleep(nanoseconds: 350_000_000)
            done()
        }
    }
}

/* ——— الترحيب أوّل مرّة: ثلاث صفحات + اختيار الفرق والتنبيهات ——— */
struct IntroView: View {
    let finish: (Bool) -> Void
    @EnvironmentObject var store: Store
    @State private var pg = 0
    private var slides: [(String, String)] { [
        (L("كلّ مباراة، لحظة بلحظة", "Every match, every moment"), L("النتائج المباشرة لأكبر البطولات، الأهداف والبطاقات والتشكيلات، وتنبيه قبل ما تبدي مباراتك.", "Live scores from the biggest competitions, goals, cards and lineups, plus an alert before your match kicks off.")),
        (L("البثّ المباشر بجيبك", "Live TV in your pocket"), L("شوف القنوات الرياضيّة من التطبيق، بجودة عالية أو خفيفة تمشي على النت الضعيف.", "Watch sports channels in the app, in HD or a light mode that works on slow connections.")),
        (L("توقّع، اربح، وتكشّخ", "Predict, win, show off"), L("توقّع النتيجة واربح عملات، وبدّل طقمك وإطارك وشارتك من الخزانة.", "Predict scores to win coins, then switch up your kit, frame and badge in the locker.")),
    ] }
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Brand()
                Spacer()
                Button { switchLang(!Lang.en) } label: {
                    Text(Lang.en ? "العربيّة" : "English").font(rx(13, .semibold)).foregroundStyle(C.chalk)
                        .padding(.horizontal, 12).padding(.vertical, 6).overlay(Capsule().stroke(C.line, lineWidth: 1))
                }.buttonStyle(.plain)
                if pg < 3 { Button(L("تخطَّ", "Skip")) { withAnimation { pg = 3 } }.font(rx(14, .semibold)).foregroundStyle(C.mute) }
            }.padding(.horizontal, 20).padding(.top, 10)

            TabView(selection: $pg) {
                ForEach(0..<3, id: \.self) { i in
                    VStack(spacing: 22) {
                        Spacer(minLength: 10)
                        art(i).frame(height: 260)
                        VStack(spacing: 10) {
                            Text(slides[i].0).font(rx(26, .heavy)).foregroundStyle(C.chalk).multilineTextAlignment(.center)
                            Text(slides[i].1).font(rx(15)).foregroundStyle(C.mute).multilineTextAlignment(.center).lineSpacing(4)
                        }.padding(.horizontal, 28)
                        Spacer()
                    }.tag(i)
                }
                TeamsPick().tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in Capsule().fill(i == pg ? C.brand : C.line).frame(width: i == pg ? 22 : 7, height: 7) }
            }.animation(.spring(response: 0.3), value: pg).padding(.bottom, 16)

            VStack(spacing: 10) {
                if pg < 3 {
                    Btn(title: L("التالي", "Next")) { withAnimation { pg += 1 } }
                } else {
                    Btn(title: L("سوّي حساب أو ادخل", "Create account or sign in")) { finish(true) }
                    Btn(title: store.favs.isEmpty ? L("كمّل بدون حساب", "Continue without account") : L("يلّا نبدي", "Let's go"), primary: false) { finish(false) }
                }
            }.padding(.horizontal, 20).padding(.bottom, 12)
        }
        .background(C.turf.ignoresSafeArea())
    }

    @ViewBuilder private func art(_ i: Int) -> some View {
        switch i {
        case 0: LiveMock()
        case 1: StreamMock()
        default: CoinsMock()
        }
    }
}

struct Btn: View {
    let title: String; var primary = true; var busy = false; let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            ZStack {
                if busy { ProgressView().tint(primary ? .white : C.chalk) }
                else { Text(title).font(rx(16, .bold)).foregroundStyle(primary ? .white : C.chalk) }
            }
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 14).fill(primary ? C.brand : C.turf2))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(primary ? C.brand : C.line, lineWidth: 1))
        }.buttonStyle(.plain).disabled(busy)
    }
}

/* مباراة حيّة تتحرّك: الدقيقة تمشي والهدف يطلع */
private struct LiveMock: View {
    @State private var min = 61
    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) { LiveDot(); Text(L("مباشر  \(min)'", "LIVE  \(min)'")).font(rx(13, .bold)).foregroundStyle(C.live) }
            HStack {
                VStack(spacing: 6) { Circle().fill(Color(hex: 0xE4002B)).frame(width: 46, height: 46); Text(L("الأحمر", "Reds")).font(rx(13, .bold)) }.frame(maxWidth: .infinity)
                Text("1 - 2").font(anton(46)).environment(\.layoutDirection, .leftToRight)
                VStack(spacing: 6) { Circle().fill(Color(hex: 0x2F6BFF)).frame(width: 46, height: 46); Text(L("الأزرق", "Blues")).font(rx(13, .bold)) }.frame(maxWidth: .infinity)
            }.foregroundStyle(C.chalk)
            HStack(spacing: 6) {
                ForEach([L("هدف 23'", "Goal 23'"), L("هدف 58'", "Goal 58'"), L("إنذار 71'", "Yellow 71'")], id: \.self) { Text($0).font(rx(12, .semibold)).foregroundStyle(C.mute).padding(.horizontal, 10).padding(.vertical, 5).background(Capsule().fill(C.turf3)) }
            }
            HStack(spacing: 8) {
                Image(systemName: "bell.badge.fill").foregroundStyle(C.gold)
                Text(L("⚽ هدف! الأحمر · 2 - 1", "⚽ Goal! Reds · 2 - 1")).font(rx(13, .bold)).foregroundStyle(C.chalk)
            }.padding(.horizontal, 14).padding(.vertical, 10).background(RoundedRectangle(cornerRadius: 12).fill(C.turf3))
        }
        .padding(20).background(RoundedRectangle(cornerRadius: 22).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 22).stroke(C.line))
        .padding(.horizontal, 30)
        .task { while !Task.isCancelled { try? await Task.sleep(nanoseconds: 1_400_000_000); min = min >= 90 ? 61 : min + 1 } }
    }
}

private struct StreamMock: View {
    @State private var on = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22).fill(LinearGradient(colors: [Color(hex: 0x0E3B1F), Color(hex: 0x14532D), Color(hex: 0x0A2614)], startPoint: .top, endPoint: .bottom))
            VStack(spacing: 0) { ForEach(0..<6, id: \.self) { i in Rectangle().fill(.white.opacity(i % 2 == 0 ? 0.04 : 0)).frame(height: 30) } }.clipShape(RoundedRectangle(cornerRadius: 22))
            Circle().stroke(.white.opacity(0.25), lineWidth: 2).frame(width: 80)
            Rectangle().fill(.white.opacity(0.25)).frame(width: 2)
            Circle().fill(.white).frame(width: 12).offset(x: on ? 60 : -50, y: on ? -30 : 40)
            Image(systemName: "play.circle.fill").font(.system(size: 58)).foregroundStyle(.white.opacity(0.92)).shadow(radius: 10)
            VStack { HStack {
                HStack(spacing: 4) { LiveDot(color: .white); Text(L("مباشر", "LIVE")).font(rx(11, .heavy)).foregroundStyle(.white) }.padding(.horizontal, 8).padding(.vertical, 4).background(Capsule().fill(C.brand))
                Spacer()
                Text("HD").font(rx(11, .heavy)).foregroundStyle(C.chalk).padding(.horizontal, 8).padding(.vertical, 3).background(RoundedRectangle(cornerRadius: 6).fill(.black.opacity(0.5)))
            }; Spacer() }.padding(12)
        }
        .frame(height: 200).padding(.horizontal, 30)
        .onAppear { withAnimation(.easeInOut(duration: 2.2).repeatForever()) { on = true } }
    }
}

private struct CoinsMock: View {
    @State private var up = false
    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 14) {
                ForEach(["kt_stripes", "kt_final", "kt_retro"], id: \.self) { k in
                    ItemImage(id: k).frame(width: 84, height: 84).background(RoundedRectangle(cornerRadius: 16).fill(C.turf2))
                        .offset(y: up && k == "kt_final" ? -10 : 0)
                }
            }
            HStack(spacing: 6) { Coin(size: 18); Text(L("+30 توقّع صاب بالضبط", "+30 exact score predicted")).font(rx(13, .bold)).foregroundStyle(C.gold) }
                .padding(.horizontal, 14).padding(.vertical, 8).background(Capsule().fill(C.gold.opacity(0.12)))
        }
        .onAppear { withAnimation(.easeInOut(duration: 1.2).repeatForever()) { up = true } }
    }
}

/* الصفحة الأخيرة: اختار فرقك وفعّل التنبيهات */
struct TeamsPick: View {
    @EnvironmentObject var store: Store
    @EnvironmentObject var al: Alerts
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 6) {
                    Text(L("اختار فرقك", "Pick your teams")).font(rx(26, .heavy)).foregroundStyle(C.chalk)
                    Text(L("يوصلك تنبيه قبل مبارياتهم، وبكلّ هدف وطرد ونتيجة.", "Get alerts before their matches, plus every goal, red card and result.")).font(rx(14)).foregroundStyle(C.mute).multilineTextAlignment(.center)
                }.padding(.top, 14)
                TeamGrid()
                if !al.allowed {
                    Button { Task { await al.ask() } } label: {
                        HStack(spacing: 8) { Image(systemName: "bell.fill"); Text(L("فعّل التنبيهات", "Turn on notifications")).font(rx(14, .bold)) }
                            .foregroundStyle(C.turf).padding(.horizontal, 18).padding(.vertical, 10).background(Capsule().fill(C.gold))
                    }.buttonStyle(.plain)
                } else {
                    Label(L("التنبيهات مفعّلة", "Notifications on"), systemImage: "checkmark.circle.fill").font(rx(13, .semibold)).foregroundStyle(C.win)
                }
            }.padding(.horizontal, 16).padding(.bottom, 10)
        }
        .task { await al.checkAuth() }
    }
}

/* الأندية الأشهر (أرقام ESPN) */
private let POP_AR: [(String, String)] = [
    ("86", "ريال مدريد"), ("83", "برشلونة"), ("382", "مانشستر سيتي"), ("364", "ليفربول"), ("359", "آرسنال"), ("360", "مانشستر يونايتد"),
    ("363", "تشيلسي"), ("367", "توتنهام"), ("132", "بايرن ميونخ"), ("124", "دورتموند"), ("160", "باريس سان جيرمان"), ("1068", "أتلتيكو مدريد"),
    ("110", "إنتر ميلان"), ("103", "ميلان"), ("111", "يوفنتوس"), ("114", "نابولي"), ("929", "الهلال"), ("817", "النصر"), ("2276", "الاتّحاد"), ("8346", "الأهلي"),
]
private let POP_EN: [(String, String)] = [
    ("86", "Real Madrid"), ("83", "Barcelona"), ("382", "Man City"), ("364", "Liverpool"), ("359", "Arsenal"), ("360", "Man United"),
    ("363", "Chelsea"), ("367", "Tottenham"), ("132", "Bayern"), ("124", "Dortmund"), ("160", "PSG"), ("1068", "Atlético"),
    ("110", "Inter"), ("103", "AC Milan"), ("111", "Juventus"), ("114", "Napoli"), ("929", "Al Hilal"), ("817", "Al Nassr"), ("2276", "Al Ittihad"), ("8346", "Al Ahli"),
]
var POP: [(String, String)] { Lang.en ? POP_EN : POP_AR }
func teamLogo(_ id: String) -> String { img("https://a.espncdn.com/i/teamlogos/soccer/500/\(id).png", 96) }

struct TeamGrid: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let extra = store.favs.filter { id in !POP.contains { $0.0 == id } }.sorted().map { ($0, store.favNames[$0] ?? L("فريق", "Team")) }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
            ForEach(extra + POP, id: \.0) { id, name in
                let on = store.favs.contains(id)
                Button { withAnimation(.spring(response: 0.25)) { store.toggleFav(id, name: name) } } label: {
                    VStack(spacing: 6) {
                        Logo(url: teamLogo(id), size: 40)
                        Text(name).font(rx(11, .semibold)).foregroundStyle(on ? C.chalk : C.mute).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(on ? C.brand.opacity(0.16) : C.turf2))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? C.brand : C.line, lineWidth: on ? 1.5 : 1))
                    .overlay(alignment: .topTrailing) {
                        if on { Image(systemName: "checkmark.circle.fill").font(.system(size: 15)).foregroundStyle(C.brand).padding(5) }
                    }
                    .scaleEffect(on ? 1.0 : 0.97)
                }.buttonStyle(.plain)
            }
        }
    }
}
