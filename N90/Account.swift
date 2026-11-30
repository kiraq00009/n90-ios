import SwiftUI

/* ——— شكل الحساب: نفس ألوان الموقع للإطارات وألوان الاسم والبطاقات ——— */
private func hx(_ a: UInt32...) -> [Color] { a.map { Color(hex: $0) } }
let FRAMES: [String: [Color]] = [
    "fr_club": hx(0xFF5A6A, 0xB0001F, 0xFF5A6A), "fr_scarf": hx(0x1E3A8A, 0xFACC15, 0xF8FAFC, 0x1E3A8A),
    "fr_turf": hx(0x15803D, 0x22C55E, 0x15803D), "fr_ice": hx(0xE0F7FF, 0x7DD3FC, 0xF5FCFF, 0x38BDF8, 0xE0F7FF),
    "fr_neon": hx(0xFDF0FF, 0xF0ABFC, 0xC026D3, 0xFDF0FF), "fr_fire": hx(0xFF2D2D, 0xFF8A00, 0xFFE259, 0xFF8A00, 0xFF2D2D),
    "fr_holo": hx(0xA5F3FC, 0xF0ABFC, 0xFDE68A, 0x86EFAC, 0xA5F3FC), "fr_laurel": hx(0x8A6200, 0xFFE9A3, 0xF5C542, 0xFFF8DC, 0x8A6200),
]
let NAMES: [String: [Color]] = [
    "nx_home": hx(0xFF4D5E, 0xFF4D5E), "nx_away": hx(0x5CC8FF, 0x5CC8FF), "nx_turf": hx(0xBEF264, 0x22C55E, 0x10B981),
    "nx_sunset": hx(0xF472B6, 0xFB923C, 0xFACC15), "nx_ice": hx(0x7DD3FC, 0xFFFFFF, 0x38BDF8), "nx_neon": hx(0xF0ABFC, 0xFCE7FF, 0xE879F9),
    "nx_fire": hx(0xE4002B, 0xFF6A00, 0xFFD23F), "nx_glitch": hx(0xFF2D55, 0xF1F5F9, 0x22D3EE), "nx_holo": hx(0xFF9AE5, 0x9AF1FF, 0xC3FF9A, 0xFFE59A),
    "nx_gold": hx(0x9A6E08, 0xF5C542, 0xFFF6CF, 0xB8860B),
]
let CARDS: [String: [Color]] = [
    "pc_bronze": hx(0x3E1E0B, 0x8E5228, 0xB5743F, 0x2E1507), "pc_silver": hx(0x7E8893, 0xC9D0D8, 0xF2F4F7, 0x6E7783),
    "pc_gold": hx(0x9A6E08, 0xD9A92E, 0xFFE9A3, 0x8A6200), "pc_derby": hx(0x1C060B, 0x7A0A1C, 0xE4002B, 0x0A0204),
    "pc_holo": hx(0xC7F9FF, 0xF5C2FF, 0xFFF1B8, 0xC2FFD9), "pc_icon": hx(0xFFFFFF, 0xF8F1DE, 0xECDDB2, 0xD9C07A),
]
let TIERC: [String: Color] = ["com": Color(hex: 0x8B95A5), "rar": Color(hex: 0x4FC3FF), "epi": Color(hex: 0xB07CFF), "leg": Color(hex: 0xF5C542)]
var SLOTS: [(String, String)] { [("av", L("الأطقم", "Kits")), ("frame", L("الإطارات", "Frames")), ("badge", L("الشارات", "Badges")), ("clr", L("لون الاسم", "Name colour")), ("deco", L("الألقاب", "Titles")), ("cv", L("الأغلفة", "Covers")), ("card", L("البطاقات", "Cards"))] }

/* رسومات المتجر محوّلة لصور داخل التطبيق */
struct ItemImage: View {
    let id: String; var fill = false
    var body: some View {
        if let u = UIImage(named: id) {
            if fill { Image(uiImage: u).resizable().scaledToFill() } else { Image(uiImage: u).resizable().scaledToFit() }
        } else { Color.clear }
    }
}

struct Coin: View {
    var size: CGFloat = 16
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [Color(hex: 0xFFE9A3), Color(hex: 0xF5C542), Color(hex: 0xB8860B)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().stroke(Color(hex: 0x8A6200).opacity(0.6), lineWidth: size * 0.08).padding(size * 0.14)
            Text("90").font(anton(size * 0.42)).foregroundStyle(Color(hex: 0x6B4A00))
        }.frame(width: size, height: size)
    }
}

struct NameText: View {
    let text: String; let clr: String?; var size: CGFloat = 20
    var body: some View {
        if let c = clr.flatMap({ NAMES[$0] }) {
            Text(text).font(rx(size, .heavy)).foregroundStyle(LinearGradient(colors: c, startPoint: .leading, endPoint: .trailing)).lineLimit(1)
        } else { Text(text).font(rx(size, .heavy)).foregroundStyle(C.chalk).lineLimit(1) }
    }
}

/* الصورة الشخصيّة: الطقم المختار، أو صورة مرفوعة، أو أوّل حرف — مع الإطار والشارة */
struct Avatar: View {
    let me: Me?; var size: CGFloat = 76
    var body: some View {
        let av = me?.eq["av"] ?? ""
        let fr = me?.eq["frame"].flatMap { FRAMES[$0] }
        ZStack {
            Group {
                if av.hasPrefix("kt_") { ItemImage(id: av) }
                else if av == "up", let a = me?.av, a.hasPrefix("av-"), let u = URL(string: "\(Net.SITE)/90min/social/u/\(a)") {
                    AsyncImage(url: u) { ph in if let i = ph.image { i.resizable().scaledToFill() } else { C.turf3 } }
                } else {
                    ZStack { C.turf3; Text(String((me?.name ?? "؟").trimmingCharacters(in: .whitespaces).prefix(1))).font(rx(size * 0.42, .heavy)).foregroundStyle(C.chalk) }
                }
            }
            .frame(width: size, height: size).clipShape(Circle())
            .padding(fr == nil ? 0 : size * 0.06)
            .background(Circle().fill(fr.map { AngularGradient(colors: $0, center: .center) } ?? AngularGradient(colors: [C.line, C.line], center: .center)))
            if let b = me?.eq["badge"], !b.isEmpty {
                ItemImage(id: b).frame(width: size * 0.38, height: size * 0.38).offset(x: size * 0.4, y: size * 0.4)
            }
        }
    }
}

/* ——— تبويب «حسابي» ——— */
struct AccountView: View {
    @EnvironmentObject var acc: Acc
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var store: Store
    @EnvironmentObject var al: Alerts
    @State private var login = false
    @State private var bye = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack { Text(L("حسابي", "Profile")).font(rx(26, .heavy)).foregroundStyle(C.chalk); Spacer() }.padding(.horizontal, 16).padding(.top, 10)
                if acc.logged { profile } else { guest }

                group {
                    NavigationLink(value: Route.shop) { RowItem(icon: "tshirt.fill", tint: C.gold, title: L("الخزانة والمتجر", "Locker & shop"), sub: L("أطقم، إطارات، شارات، ألوان الاسم", "Kits, frames, badges, name colours")) }
                    NavigationLink(value: Route.rank) { RowItem(icon: "trophy.fill", tint: C.gold, title: L("ترتيب المتوقّعين", "Predictor rankings"), sub: L("مين أكثر واحد يصيب بالتوقّعات هالأسبوع", "Who's predicting best this week")) }
                    NavigationLink(value: Route.alerts) {
                        RowItem(icon: "bell.badge.fill", tint: C.brand, title: L("التنبيهات", "Notifications"), sub: al.allowed ? L("\(store.favs.count) فرق · \(al.plan.filter { !al.done($0.id) }.count) مباريات جاية", "\(store.favs.count) teams · \(al.plan.filter { !al.done($0.id) }.count) upcoming matches") : L("مطفّية — دوس حتى تفعّلها", "Off — tap to turn on"))
                    }
                    NavigationLink(value: Route.site("#/live")) { RowItem(icon: "play.tv.fill", tint: C.live, title: L("البثّ المباشر", "Live TV"), sub: L("القنوات الرياضيّة", "Sports channels")) }
                }
                group {
                    Button { switchLang(!Lang.en) } label: {
                        RowItem(icon: "globe", tint: C.chalk, title: "English / العربيّة", sub: L("اللغة: العربيّة", "Language: English"))
                    }
                }
                group {
                    NavigationLink(value: Route.site("#/me")) { RowItem(icon: "safari.fill", tint: C.mute, title: L("صفحتي بالموقع", "My page on the website"), sub: L("التوقّعات والترتيب والملفّ الكامل", "Predictions, rankings and full profile")) }
                    Button { if let u = URL(string: Net.SITE + "/90min/#/apps") { UIApplication.shared.open(u) } } label: {
                        RowItem(icon: "square.and.arrow.down.fill", tint: C.mute, title: L("حمّل آخر نسخة", "Get the latest version"), sub: L("إصدارك \(APPV)", "Your version \(APPV)"))
                    }
                }
                if acc.logged {
                    Button { bye = true } label: {
                        Text(L("تسجيل الخروج", "Sign out")).font(rx(15, .bold)).foregroundStyle(C.live).frame(maxWidth: .infinity).frame(height: 50)
                            .background(RoundedRectangle(cornerRadius: 14).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line))
                    }.buttonStyle(.plain).padding(.horizontal, 16)
                }
                Text(L("90 دقيقة \(APPV)", "90 Minutes \(APPV)")).font(rx(12)).foregroundStyle(C.dim).padding(.top, 6)
            }.padding(.bottom, 30)
        }
        .background(C.turf)
        .refreshable { _ = try? await acc.refresh() }
        .task { await acc.loadCat(); if acc.logged && acc.me == nil { _ = try? await acc.refresh() } }
        .sheet(isPresented: $login) { LoginSheet().environmentObject(acc) }
        .onAppear { if nav.wantLogin { nav.wantLogin = false; login = true } }
        .onChange(of: nav.wantLogin) { v in if v { nav.wantLogin = false; login = true } }
        .confirmationDialog(L("تطلع من حسابك؟", "Sign out of your account?"), isPresented: $bye, titleVisibility: .visible) {
            Button(L("اطلع", "Sign out"), role: .destructive) { acc.logout() }
            Button(L("لا", "Cancel"), role: .cancel) {}
        }
    }

    private var guest: some View {
        VStack(spacing: 12) {
            Image(systemName: "person.crop.circle.fill").font(.system(size: 56)).foregroundStyle(C.turf3)
            Text(L("حسابك بـ90 دقيقة", "Your 90 Minutes account")).font(rx(22, .heavy)).foregroundStyle(C.chalk)
            Text(L("ادخل حتى يفتحلك البثّ المباشر، وتوقّع وتربح عملات، وتلبس من الخزانة.", "Sign in to unlock Live TV, predict to win coins, and gear up from the locker.")).font(rx(14)).foregroundStyle(C.mute).multilineTextAlignment(.center)
            Btn(title: L("ادخل أو سوّي حساب", "Sign in or create account")) { login = true }.padding(.top, 4)
            HStack(spacing: 6) { Coin(size: 16); Text(L("حساب جديد ياخذ \(acc.rewards["WELCOME"] ?? 100) عملة هديّة", "New accounts get \(acc.rewards["WELCOME"] ?? 100) free coins")).font(rx(12, .semibold)).foregroundStyle(C.gold) }
        }
        .padding(20).frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 20).stroke(C.line))
        .padding(.horizontal, 16)
    }

    private var profile: some View {
        let me = acc.me
        let cv = me?.eq["cv"] ?? ""
        return VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                Group {
                    if cv.hasPrefix("cv_") { ItemImage(id: cv, fill: true) }
                    else { LinearGradient(colors: [C.brand.opacity(0.55), C.turf2], startPoint: .topTrailing, endPoint: .bottomLeading) }
                }.frame(height: 120).frame(maxWidth: .infinity).clipped()
                HStack {
                    Spacer()
                    HStack(spacing: 6) { Coin(size: 18); Text("\(me?.coins ?? 0)").font(anton(18)).foregroundStyle(C.gold) }
                        .padding(.horizontal, 12).padding(.vertical, 6).background(Capsule().fill(.black.opacity(0.55)))
                }.padding(12).frame(maxHeight: .infinity, alignment: .top)
            }.frame(height: 120)
            HStack(alignment: .bottom, spacing: 12) {
                Avatar(me: me, size: 76).offset(y: -30).padding(.bottom, -30)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        NameText(text: me?.name ?? "…", clr: me?.eq["clr"], size: 20)
                        if let d = me?.eq["deco"], let it = acc.cat.first(where: { $0.id == d }) {
                            let tc = TIERC[tier(it.p).0] ?? C.mute
                            Text(it.v.isEmpty ? it.n : it.v).font(rx(11, .bold)).foregroundStyle(tc).padding(.horizontal, 8).padding(.vertical, 3).overlay(Capsule().stroke(tc.opacity(0.6)))
                        }
                    }
                    if let me { Text("@" + (me.acc.isEmpty ? me.name : me.acc)).font(rx(12)).foregroundStyle(C.dim).environment(\.layoutDirection, .leftToRight) }
                }
                Spacer()
            }.padding(.horizontal, 16).padding(.top, 10)
            HStack(spacing: 0) {
                stat("\(me?.preds ?? 0)", L("توقّعات", "Predictions"))
                stat("\(me?.hit ?? 0)", L("صابت", "Correct"))
                stat("\(me?.exact ?? 0)", L("بالضبط", "Exact"))
                stat("\(me?.earned ?? 0)", L("ربحت", "Earned"))
            }.padding(.vertical, 14)
        }
        .background(C.turf2).clipShape(RoundedRectangle(cornerRadius: 20)).overlay(RoundedRectangle(cornerRadius: 20).stroke(C.line))
        .padding(.horizontal, 16)
    }

    private func stat(_ v: String, _ l: String) -> some View {
        VStack(spacing: 2) { Text(v).font(anton(22)).foregroundStyle(C.chalk); Text(l).font(rx(11)).foregroundStyle(C.mute) }.frame(maxWidth: .infinity)
    }

    @ViewBuilder private func group<V: View>(@ViewBuilder _ c: () -> V) -> some View {
        VStack(spacing: 0) { c() }.buttonStyle(.plain)
            .background(RoundedRectangle(cornerRadius: 16).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line))
            .padding(.horizontal, 16)
    }
}

struct RowItem: View {
    let icon: String; let tint: Color; let title: String; let sub: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(tint)
                .frame(width: 36, height: 36).background(RoundedRectangle(cornerRadius: 10).fill(tint.opacity(0.14)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(rx(15, .bold)).foregroundStyle(C.chalk)
                Text(sub).font(rx(12)).foregroundStyle(C.mute).lineLimit(1)
            }
            Spacer()
            Image(systemName: Lang.en ? "chevron.right" : "chevron.left").font(.system(size: 13, weight: .semibold)).foregroundStyle(C.dim)
        }.padding(.horizontal, 14).padding(.vertical, 11).contentShape(Rectangle())
    }
}

/* ——— الدخول / حساب جديد / نسيت كلمة المرور ——— */
struct LoginSheet: View {
    @EnvironmentObject var acc: Acc
    @Environment(\.dismiss) private var dismiss
    @State private var mode = "in"        // in · up · reset
    @State private var step = "form"      // form · code
    @State private var user = ""
    @State private var email = ""
    @State private var pw = ""
    @State private var code = ""
    @State private var busy = false
    @State private var err: String? = nil
    @State private var mailOn = true
    @State private var wait = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 6) { Text("90").font(anton(34)).foregroundStyle(C.brand); Text(L("دقيقة", "Minutes")).font(rx(24, .heavy)).foregroundStyle(C.chalk) }.padding(.top, 8)
                    Text(mode == "in" ? L("ادخل لحسابك", "Sign in") : mode == "up" ? L("حساب جديد", "Create account") : L("استعادة كلمة المرور", "Reset password")).font(rx(20, .heavy)).foregroundStyle(C.chalk)
                    if mode != "reset" && step == "form" {
                        Picker("", selection: $mode) { Text(L("دخول", "Sign in")).tag("in"); Text(L("حساب جديد", "Sign up")).tag("up") }.pickerStyle(.segmented)
                    }
                    if step == "form" { form } else { codeForm }
                    if let err { Text(err).font(rx(13, .semibold)).foregroundStyle(C.live).multilineTextAlignment(.center).frame(maxWidth: .infinity) }
                }.padding(20)
            }
            .background(C.turf.ignoresSafeArea())
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L("سدّ", "Close")) { dismiss() }.foregroundStyle(C.mute) } }
            .onChange(of: mode) { _ in err = nil; step = "form" }
            .task { mailOn = await acc.emailOn() }
        }
        .environment(\.layoutDirection, Lang.dir)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var form: some View {
        if mode == "in" {
            Field(title: L("الاسم أو الإيميل", "Username or email"), text: $user, kind: .username)
            Field(title: L("كلمة المرور", "Password"), text: $pw, kind: .password)
            Btn(title: L("ادخل", "Sign in"), busy: busy) { go { try await acc.login(user.trimmingCharacters(in: .whitespaces), pw); dismiss() } }
            Button(L("نسيت كلمة المرور؟", "Forgot password?")) { mode = "reset" }.font(rx(13, .semibold)).foregroundStyle(C.mute)
        } else if mode == "up" {
            if !mailOn { Text(L("التسجيل الجديد متوقّف هسّه، جرّب بعدين.", "Sign-ups are paused right now. Try again later.")).font(rx(13)).foregroundStyle(C.mute) }
            Field(title: L("اسمك (يطلع للناس)", "Display name (public)"), text: $user, kind: .username)
            Field(title: L("الإيميل", "Email"), text: $email, kind: .email)
            Field(title: L("كلمة المرور (6 أحرف أو أكثر)", "Password (6+ characters)"), text: $pw, kind: .newPassword)
            Btn(title: L("أرسل رمز التأكيد", "Send verification code"), busy: busy) { send("signup") }
            Text(L("نرسلك رمز على الإيميل حتى نتأكّد إنّه إلك. وإذا نسيت كلمة المرور، تستعيدها بيه.", "We'll email you a code to confirm it's yours. If you forget your password, you can reset it with this email.")).font(rx(12)).foregroundStyle(C.dim).multilineTextAlignment(.center)
        } else {
            Field(title: L("إيميل حسابك", "Your account email"), text: $email, kind: .email)
            Field(title: L("كلمة مرور جديدة", "New password"), text: $pw, kind: .newPassword)
            Btn(title: L("أرسل رمز الاستعادة", "Send reset code"), busy: busy) { send("reset") }
            Button(L("رجوع للدخول", "Back to sign in")) { mode = "in" }.font(rx(13, .semibold)).foregroundStyle(C.mute)
        }
    }

    @ViewBuilder private var codeForm: some View {
        Text(L("دزّينا رمز على \(email). اكتبه هنا (شوف الـSpam إذا ما لكيته).", "We sent a code to \(email). Enter it here (check Spam if you can't find it).")).font(rx(14)).foregroundStyle(C.mute).multilineTextAlignment(.center)
        Field(title: L("الرمز", "Code"), text: $code, kind: .code)
        Btn(title: mode == "up" ? L("أكّد وسوّي الحساب", "Confirm & create account") : L("أكّد وغيّر كلمة المرور", "Confirm & change password"), busy: busy) {
            go {
                if mode == "up" { try await acc.signup(user.trimmingCharacters(in: .whitespaces), email.trimmingCharacters(in: .whitespaces), pw, code.trimmingCharacters(in: .whitespaces)) }
                else { try await acc.reset(email.trimmingCharacters(in: .whitespaces), code.trimmingCharacters(in: .whitespaces), pw) }
                dismiss()
            }
        }
        Button(wait > 0 ? L("اطلب رمز جديد بعد \(wait)ث", "Resend code in \(wait)s") : L("اطلب رمز جديد", "Resend code")) { send(mode == "up" ? "signup" : "reset") }
            .font(rx(13, .semibold)).foregroundStyle(wait > 0 ? C.dim : C.mute).disabled(wait > 0)
        Button(L("غيّر الإيميل", "Change email")) { step = "form" }.font(rx(13)).foregroundStyle(C.dim)
    }

    private func send(_ purpose: String) {
        go {
            try await acc.sendCode(email.trimmingCharacters(in: .whitespaces), user.trimmingCharacters(in: .whitespaces), pw, purpose)
            step = "code"; code = ""; wait = 60
            Task { while wait > 0 { try? await Task.sleep(nanoseconds: 1_000_000_000); wait -= 1 } }
        }
    }

    private func go(_ f: @escaping () async throws -> Void) {
        guard !busy else { return }
        busy = true; err = nil
        Task {
            do { try await f() } catch { err = error.localizedDescription }
            busy = false
        }
    }
}

struct Field: View {
    enum Kind { case username, email, password, newPassword, code }
    let title: String; @Binding var text: String; let kind: Kind
    @State private var show = false
    private var kbd: UIKeyboardType {
        switch kind { case .email: return .emailAddress; case .code: return .numberPad; default: return .default }
    }
    private var ctype: UITextContentType {
        switch kind {
        case .email: return .emailAddress
        case .username: return .username
        case .password: return .password
        case .newPassword: return .newPassword
        case .code: return .oneTimeCode
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(rx(13, .semibold)).foregroundStyle(C.mute)
            HStack {
                Group {
                    if (kind == .password || kind == .newPassword) && !show { SecureField("", text: $text) } else { TextField("", text: $text) }
                }
                .font(rx(16)).foregroundStyle(C.chalk)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .keyboardType(kbd)
                .textContentType(ctype)
                if kind == .password || kind == .newPassword {
                    Button { show.toggle() } label: { Image(systemName: show ? "eye.slash" : "eye").foregroundStyle(C.dim) }.buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14).frame(height: 50)
            .background(RoundedRectangle(cornerRadius: 12).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 12).stroke(C.line))
        }
    }
}

/* ——— الخزانة والمتجر ——— */
struct ShopView: View {
    @EnvironmentObject var acc: Acc
    @State private var slot = "av"
    @State private var pick: Item? = nil
    @State private var login = false

    var body: some View {
        let me = acc.me
        let list = acc.cat.filter { $0.slot == slot }.sorted { $0.p < $1.p }
        ScrollView {
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    Avatar(me: me, size: 58)
                    VStack(alignment: .leading, spacing: 4) {
                        NameText(text: me?.name ?? L("اسمك", "Your name"), clr: me?.eq["clr"], size: 18)
                        HStack(spacing: 6) { Coin(size: 16); Text("\(me?.coins ?? 0)").font(anton(17)).foregroundStyle(C.gold) }
                    }
                    Spacer()
                }.padding(16).background(RoundedRectangle(cornerRadius: 18).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 18).stroke(C.line)).padding(.horizontal, 16)

                if !acc.logged {
                    VStack(spacing: 8) {
                        Text(L("ادخل حتى تشتري وتلبس", "Sign in to buy and wear items")).font(rx(15, .bold)).foregroundStyle(C.chalk)
                        Text(L("كلّ حساب جديد ياخذ \(acc.rewards["WELCOME"] ?? 100) عملة هديّة.", "Every new account gets \(acc.rewards["WELCOME"] ?? 100) free coins.")).font(rx(13)).foregroundStyle(C.mute)
                        Btn(title: L("ادخل أو سوّي حساب", "Sign in or create account")) { login = true }
                    }.padding(16).background(RoundedRectangle(cornerRadius: 16).fill(C.brand.opacity(0.1))).padding(.horizontal, 16)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(SLOTS, id: \.0) { k, n in Chip(text: n, on: k == slot) { slot = k } } }.padding(.horizontal, 16)
                }

                if acc.cat.isEmpty {
                    ForEach(0..<3, id: \.self) { _ in Skel(h: 160).padding(.horizontal, 16) }
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(list) { it in
                            Button { pick = it } label: { ItemCard(it: it, me: me) }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal, 16)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text(L("شلون تربح عملات", "How to earn coins")).font(rx(18, .heavy)).foregroundStyle(C.chalk)
                    earn(L("توقّعت الفائز", "Predicted the winner"), acc.rewards["HIT"] ?? 10)
                    earn(L("توقّعت النتيجة بالضبط", "Predicted the exact score"), acc.rewards["EXACT"] ?? 30)
                    earn(L("حساب جديد", "New account"), acc.rewards["WELCOME"] ?? 100)
                    Text(L("التوقّع من صفحة أيّ مباراة بالموقع قبل ما تبدي.", "Predict from any match page before kick-off.")).font(rx(12)).foregroundStyle(C.dim)
                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(C.turf2)).overlay(RoundedRectangle(cornerRadius: 16).stroke(C.line)).padding(.horizontal, 16)
            }.padding(.vertical, 12)
        }
        .background(C.turf)
        .navigationTitle(L("الخزانة", "Locker")).navigationBarTitleDisplayMode(.inline)
        .task { await acc.loadCat(); if acc.logged { _ = try? await acc.refresh() } }
        .sheet(item: $pick) { it in ItemSheet(it: it, login: { pick = nil; login = true }).environmentObject(acc).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $login) { LoginSheet().environmentObject(acc) }
    }

    private func earn(_ a: String, _ b: Int) -> some View {
        HStack { Text(a).font(rx(14)).foregroundStyle(C.chalk); Spacer(); Text("+\(b)").font(anton(16)).foregroundStyle(C.gold); Coin(size: 15) }
    }
}

struct ItemPreview: View {
    let it: Item; let me: Me?; var big = false
    var body: some View {
        let tc = TIERC[tier(it.p).0] ?? C.mute
        ZStack {
            RadialGradient(colors: [tc.opacity(0.22), C.turf3], center: .center, startRadius: 4, endRadius: big ? 200 : 110)
            switch it.slot {
            case "av": ItemImage(id: it.id).padding(big ? 10 : 4)
            case "badge": ItemImage(id: it.id).padding(big ? 50 : 26)
            case "cv": ItemImage(id: it.id, fill: true)
            case "frame":
                Avatar(me: framed(me, it.id), size: big ? 110 : 64)
            case "clr": NameText(text: me?.name ?? L("اسمك", "Your name"), clr: it.id, size: big ? 30 : 20).padding(8)
            case "deco":
                Text(it.v.isEmpty ? it.n : it.v).font(rx(big ? 18 : 14, .bold)).foregroundStyle(tc)
                    .padding(.horizontal, 12).padding(.vertical, 6).overlay(Capsule().stroke(tc.opacity(0.6)))
            case "card":
                RoundedRectangle(cornerRadius: 12).fill(LinearGradient(colors: CARDS[it.id] ?? [C.turf3, C.turf2], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Text("90").font(anton(big ? 40 : 26)).foregroundStyle(.black.opacity(0.45)))
                    .aspectRatio(0.72, contentMode: .fit).padding(big ? 20 : 12)
            default: Text(it.n).font(rx(13, .bold)).foregroundStyle(C.chalk)
            }
        }.clipped()
    }
}

private func framed(_ me: Me?, _ id: String) -> Me {
    var m = me ?? Me(id: "", name: "؟", acc: "", coins: 0, owned: [], eq: [:], av: "", preds: 0, hit: 0, exact: 0, earned: 0)
    m.eq["frame"] = id
    return m
}

struct ItemCard: View {
    let it: Item; let me: Me?
    var body: some View {
        let own = me?.owned.contains(it.id) == true, on = me?.eq[it.slot] == it.id
        let (tk, _) = tier(it.p)
        VStack(spacing: 8) {
            ItemPreview(it: it, me: me).frame(height: it.slot == "cv" ? 90 : 130).clipShape(RoundedRectangle(cornerRadius: 12))
            Text(it.n).font(rx(14, .bold)).foregroundStyle(C.chalk).lineLimit(1)
            HStack(spacing: 4) {
                if on { Text(L("لابسه", "Equipped")).font(rx(12, .bold)).foregroundStyle(C.brand) }
                else if own { Text(L("عندك", "Owned")).font(rx(12, .bold)).foregroundStyle(C.win) }
                else { Coin(size: 13); Text("\(it.p)").font(rx(13, .bold)).foregroundStyle(C.gold) }
            }
        }
        .padding(8).padding(.bottom, 4)
        .background(RoundedRectangle(cornerRadius: 16).fill(C.turf2))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(on ? C.brand : (TIERC[tk] ?? C.line).opacity(0.35), lineWidth: on ? 1.5 : 1))
    }
}

struct ItemSheet: View {
    let it: Item; let login: () -> Void
    @EnvironmentObject var acc: Acc
    @Environment(\.dismiss) private var dismiss
    @State private var busy = false
    @State private var msg: String? = nil
    var body: some View {
        let me = acc.me
        let own = me?.owned.contains(it.id) == true, on = me?.eq[it.slot] == it.id
        let (tk, tn) = tier(it.p)
        VStack(spacing: 14) {
            ItemPreview(it: it, me: me, big: true).frame(height: it.slot == "cv" ? 150 : 210).clipShape(RoundedRectangle(cornerRadius: 18))
            HStack {
                Text(it.n).font(rx(20, .heavy)).foregroundStyle(C.chalk)
                Spacer()
                Text(tn).font(rx(12, .bold)).foregroundStyle(TIERC[tk] ?? C.mute).padding(.horizontal, 10).padding(.vertical, 4).overlay(Capsule().stroke((TIERC[tk] ?? C.mute).opacity(0.6)))
            }
            Text(SLOTS.first { $0.0 == it.slot }?.1 ?? "").font(rx(13)).foregroundStyle(C.mute).frame(maxWidth: .infinity, alignment: .leading)
            if let msg { Text(msg).font(rx(13, .semibold)).foregroundStyle(C.live) }
            if !acc.logged { Btn(title: L("ادخل حتى تشتريه", "Sign in to buy"), tap: login) }
            else if on { Btn(title: L("شيله", "Unequip"), primary: false, busy: busy) { run { try await acc.equip(it.slot, "") } } }
            else if own { Btn(title: L("لبّسه", "Equip"), busy: busy) { run { try await acc.equip(it.slot, it.id) } } }
            else if (me?.coins ?? 0) < it.p { Btn(title: L("تحتاج \(it.p - (me?.coins ?? 0)) عملة بعد", "You need \(it.p - (me?.coins ?? 0)) more coins"), primary: false) {} }
            else { Btn(title: L("اشتريه بـ\(it.p) عملة", "Buy for \(it.p) coins"), busy: busy) { run { try await acc.buy(it.id) } } }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(C.turf.ignoresSafeArea())
        .environment(\.layoutDirection, Lang.dir)
        .preferredColorScheme(.dark)
    }
    private func run(_ f: @escaping () async throws -> Void) {
        busy = true; msg = nil
        Task {
            do { try await f(); UINotificationFeedbackGenerator().notificationOccurred(.success); dismiss() } catch { msg = error.localizedDescription }
            busy = false
        }
    }
}
