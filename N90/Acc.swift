import Foundation
import SwiftUI

/* ——— الحساب + الخزانة: نفس حساب الموقع (/api/acc) ونفس العملات والمتجر (/90min/social).
   التوكن محفوظ بالجهاز، وينزرع بصفحة البثّ حتى تعرفك بلا دخول ثاني. ——— */
struct Item: Identifiable, Hashable { var id, slot, n: String; var p: Int; var v: String }
struct Me: Equatable {
    var id, name, acc: String; var coins: Int; var owned: [String]; var eq: [String: String]; var av: String
    var preds, hit, exact, earned: Int
}
struct AccErr: LocalizedError { let msg: String; var code = 0; var errorDescription: String? { msg } }

@MainActor
final class Acc: ObservableObject {
    static let shared = Acc()
    private let ud = UserDefaults.standard
    @Published private(set) var token: String = UserDefaults.standard.string(forKey: "acc_tok") ?? ""
    @Published var me: Me? = nil
    @Published private(set) var cat: [Item] = []
    @Published private(set) var rewards: [String: Int] = [:]

    var logged: Bool { !token.isEmpty }
    var welcomed: Bool { get { ud.bool(forKey: "welcomed") } set { ud.set(newValue, forKey: "welcomed") } }
    /* بعد الخروج: صفحة البثّ تمسح جلستها مرّة وحدة */
    var clearWeb: Bool { get { ud.bool(forKey: "acc_out") } set { ud.set(newValue, forKey: "acc_out") } }
    private var device: String {
        if let d = ud.string(forKey: "acc_dev") { return d }
        let d = UUID().uuidString; ud.set(d, forKey: "acc_dev"); return d
    }

    func adopt(_ t: String) {
        guard !t.isEmpty, t != token else { return }
        token = t; ud.set(t, forKey: "acc_tok"); me = nil; clearWeb = false
    }
    private func drop() { token = ""; me = nil; ud.removeObject(forKey: "acc_tok") }

    private static var ERR: [String: String] { Lang.en ? ERR_EN : ERR_AR }
    private static let ERR_EN: [String: String] = [
        "bad_email": "Enter a valid email.", "short_name": "Name must be at least 3 characters.", "taken": "That name is taken, try another.",
        "email_taken": "This email already has an account. Sign in, or reset your password if you forgot it.", "too_many": "Too many attempts. Try again in 15 minutes.",
        "wait": "Wait a minute before requesting a new code.", "mail_off": "Email isn't available right now.", "no_email": "No account uses this email. Check it, or create a new account.",
        "mail_fail": "Couldn't send the email right now. Try again in a minute.", "bad_code": "Wrong code, check it and try again.", "expired": "The code expired. Request a new one.",
        "device_limit": "Too many accounts created from this device.", "bad_login": "Wrong username or password.", "banned": "This account is suspended.",
        "weak_pw": "Password must be at least 6 characters.",
    ]
    private static let ERR_AR: [String: String] = [
        "bad_email": "اكتب إيميل صحيح.", "short_name": "الاسم لازم يكون 3 أحرف أو أكثر.", "taken": "هذا الاسم مأخوذ، جرّب غيره.",
        "email_taken": "هذا الإيميل عنده حساب. ادخل بيه، وإذا ناسي كلمة المرور استعدها.", "too_many": "محاولات هواية. جرّب بعد ربع ساعة.",
        "wait": "استنّى دقيقة قبل ما تطلب رمز جديد.", "mail_off": "الإيميل مو مفعّل هسّه.", "no_email": "هذا الإيميل ما عنده حساب عدنا. تأكّد منه، أو سوّي حساب جديد.",
        "mail_fail": "ما كدرنا نرسل الإيميل هسّه. جرّب بعد دقيقة.", "bad_code": "الرمز غلط، تأكّد منه.", "expired": "الرمز انتهى. اطلب رمز جديد.",
        "device_limit": "سوّيت حسابات هواية من هذا الجهاز.", "bad_login": "الاسم أو كلمة المرور غلط.", "banned": "هذا الحساب موقوف.",
        "weak_pw": "كلمة المرور لازم تكون 6 أحرف أو أكثر.",
    ]

    private func call(_ path: String, _ body: [String: Any]? = nil, auth: Bool = false) async throws -> J {
        guard let url = URL(string: Net.SITE + path) else { throw AccErr(msg: L("صار خطأ.", "Something went wrong.")) }
        var r = URLRequest(url: url, timeoutInterval: 20)
        r.setValue("N90-iOS/" + APPV, forHTTPHeaderField: "User-Agent")
        if auth { r.setValue(token, forHTTPHeaderField: "x-dw-t") }
        if let body {
            r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: r) } catch { throw AccErr(msg: L("ما كو اتّصال. تأكّد من النت وجرّب مرّة ثانية.", "No connection. Check your internet and try again.")) }
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        let j = (try? JSONSerialization.jsonObject(with: data)) as? J ?? [:]
        if code == 401 && auth { drop(); throw AccErr(msg: L("انتهت جلستك، ادخل مرّة ثانية.", "Your session expired. Please sign in again."), code: 401) }
        let okFalse = (j["ok"] as? Bool) == false
        if !(200...299).contains(code) || j["error"] != nil || okFalse {
            let e = j.s("error")
            throw AccErr(msg: Acc.ERR[e] ?? (j.s("e").isEmpty ? L("صار خطأ. جرّب مرّة ثانية.", "Something went wrong. Try again.") : j.s("e")), code: code)
        }
        return j
    }

    /* ——— الدخول ——— */
    @discardableResult func login(_ user: String, _ pw: String) async throws -> String {
        let j = try await call("/api/acc/pw/login", ["user": user, "password": pw, "device": device])
        adopt(j.s("token")); _ = try? await refresh(); return j.s("user")
    }
    func emailOn() async -> Bool { ((try? await call("/api/acc/email/status"))?.b("on")) ?? false }
    func sendCode(_ email: String, _ user: String, _ pw: String, _ purpose: String) async throws {
        _ = try await call("/api/acc/email/send", ["email": email, "user": user, "password": pw, "purpose": purpose])
    }
    @discardableResult func signup(_ user: String, _ email: String, _ pw: String, _ code: String) async throws -> String {
        let j = try await call("/api/acc/email/signup", ["user": user, "email": email, "password": pw, "ecode": code, "device": device])
        adopt(j.s("token")); _ = try? await refresh(); return j.s("user").isEmpty ? user : j.s("user")
    }
    @discardableResult func reset(_ email: String, _ code: String, _ pw: String) async throws -> String {
        let j = try await call("/api/acc/pw/reset", ["email": email, "ecode": code, "password": pw, "device": device])
        adopt(j.s("token")); _ = try? await refresh(); return j.s("user")
    }
    func logout() {
        let t = token; drop(); clearWeb = true
        guard !t.isEmpty, let u = URL(string: Net.SITE + "/api/acc/logout") else { return }
        var r = URLRequest(url: u); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? JSONSerialization.data(withJSONObject: ["token": t])
        URLSession.shared.dataTask(with: r).resume()
    }

    /* ——— العملات والخزانة ——— */
    private func parseMe(_ j: J) -> Me {
        let st = j.o("st") ?? [:]
        var eq: [String: String] = [:]
        for (k, v) in j.o("eq") ?? [:] { if let s = v as? String { eq[k] = s } }
        return Me(id: j.s("id"), name: j.s("name"), acc: j.s("acc"), coins: Int(j.s("coins")) ?? 0,
                  owned: (j["owned"] as? [String]) ?? [], eq: eq, av: j.s("av"),
                  preds: Int(st.s("n")) ?? 0, hit: Int(st.s("hit")) ?? 0, exact: Int(st.s("exact")) ?? 0, earned: Int(st.s("earned")) ?? 0)
    }
    @discardableResult func refresh() async throws -> Me? {
        guard logged else { me = nil; return nil }
        let j = try await call("/90min/social/me", auth: true)
        let m = parseMe(j.o("me") ?? [:]); me = m; return m
    }
    func loadCat() async {
        if !cat.isEmpty { return }
        guard let j = try? await Net.json(Net.SITE + "/90min/social/cat", ttl: 600) else { return }
        cat = j.a("cat").map { Item(id: $0.s("id"), slot: $0.s("slot"), n: $0.s("n"), p: Int($0.s("p")) ?? 0, v: $0.s("v")) }
        var r: [String: Int] = [:]; for (k, v) in j.o("r") ?? [:] { r[k] = (v as? NSNumber)?.intValue ?? 0 }; rewards = r
    }
    /* ——— التوقّعات (2.5) ——— */
    func pred(_ mid: String, _ slug: String, _ h: Int, _ a: Int) async throws {
        let j = try await call("/90min/social/pred", ["mid": mid, "slug": slug, "h": h, "a": a], auth: true)
        if let m = j.o("me") { me = parseMe(m) }
    }
    func predTop(_ w: String) async throws -> J { try await call("/90min/social/pred/top?w=\(w)&me=\(me?.id ?? "")") }
    func predCrowd(_ mid: String) async throws -> J { try await call("/90min/social/pred/m?mid=\(mid)") }
    func buy(_ id: String) async throws { me = parseMe(try await call("/90min/social/buy", ["id": id], auth: true).o("me") ?? [:]) }
    func equip(_ slot: String, _ id: String) async throws { me = parseMe(try await call("/90min/social/equip", ["slot": slot, "id": id], auth: true).o("me") ?? [:]) }
}

let APPV = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.2.0"

/* الرتبة حسب السعر — نفس الموقع */
func tier(_ p: Int) -> (String, String) {
    p >= 450 ? ("leg", L("أسطوري", "Legendary")) : p >= 250 ? ("epi", L("ملحمي", "Epic")) : p >= 120 ? ("rar", L("نادر", "Rare")) : ("com", L("عادي", "Common"))
}
