import SwiftUI
import WebKit
import UserNotifications

enum Route: Hashable {
    case match(String, String, Match?)
    case article(News)
    case alerts, shop
    case site(String)
    case player(String), rank
}

/* إشعار التذكير لمّا ينداس يفتح المباراة */
private let SITEBASE = Net.SITE
final class Nav: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = Nav()
    @Published var tab = UserDefaults.standard.string(forKey: "tab") ?? (UserDefaults.standard.string(forKey: "n90mode") == "full" ? "m" : "live") {   // -tab n لصور الاختبار
        // 2.3.0: البثّ يوقف لمّا تطلع من تبويبه (قبل كان يضلّ يفكّ الفيديو بالخلفيّة ويثقّل ويسخّن)
        didSet { if oldValue != tab { if oldValue == "live" { LiveWeb.pause() }; if tab == "live" { LiveWeb.resume() } } }
    }
    @Published var path = NavigationPath()
    /* 2.9.0 وضع «مشاهدة بس» (نفس مفتاح الموقع /90min/social/mode، المالك يقلبه من لوحة 90 دقيقة) */
    @Published var watch = UserDefaults.standard.string(forKey: "n90mode") != "full"
    @MainActor func refreshMode() async {
        guard let u = URL(string: SITEBASE + "/90min/social/mode"),
              let res = try? await URLSession.shared.data(from: u), (res.1 as? HTTPURLResponse)?.statusCode == 200,
              let j = (try? JSONSerialization.jsonObject(with: res.0)) as? [String: Any] else { return }
        let w = (j["mode"] as? String) != "full"
        UserDefaults.standard.set(w ? "watch" : "full", forKey: "n90mode")
        watch = w; if w && (tab == "m" || tab == "t") { tab = "live" }
    }
    @Published var wantLogin = false
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([.banner, .sound, .list]) }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let i = r.notification.request.content.userInfo
        if let id = i["match"] as? String, let slug = i["slug"] as? String {
            if r.actionIdentifier == "mute" {
                Task { @MainActor in Alerts.shared.mute(id) }
            } else {
                DispatchQueue.main.async {
                    self.tab = self.watch ? "live" : "m"; if self.watch { return }; var p = NavigationPath(); p.append(Route.match(slug, id, nil)); self.path = p
                }
            }
        }
        done()
    }
}

@main
struct N90App: App {
    @StateObject private var store = Store.shared
    @StateObject private var nav = Nav.shared
    @StateObject private var acc = Acc.shared
    @StateObject private var al = Alerts.shared
    @Environment(\.scenePhase) private var phase
    @State private var ready = false
    @State private var splash = true
    @AppStorage("n90_lang") private var lang = ""     // 2.7.0: تغيير اللغة يعيد بناء الواجهة كلّها (.id)
    init() {
        UNUserNotificationCenter.current().delegate = Nav.shared
        Alerts.categories()
        Alerts.register()
        let tb = UITabBarAppearance(); tb.configureWithOpaqueBackground(); tb.backgroundColor = UIColor(C.turf)
        tb.shadowColor = UIColor(C.line)
        UITabBar.appearance().standardAppearance = tb; UITabBar.appearance().scrollEdgeAppearance = tb
        let nb = UINavigationBarAppearance(); nb.configureWithOpaqueBackground(); nb.backgroundColor = UIColor(C.turf); nb.shadowColor = .clear
        nb.titleTextAttributes = [.foregroundColor: UIColor(C.chalk)]
        UINavigationBar.appearance().standardAppearance = nb; UINavigationBar.appearance().scrollEdgeAppearance = nb
        UINavigationBar.appearance().tintColor = UIColor(C.chalk)
    }
    var body: some Scene {
        WindowGroup {
            ZStack {
                if ready && !splash {
                    if acc.welcomed { Root().transition(.opacity) }
                    else {
                        IntroView { login in
                            withAnimation { acc.welcomed = true }
                            if login { nav.tab = "me"; nav.wantLogin = true }
                        }.transition(.opacity)
                    }
                } else { SplashView { withAnimation(.easeOut(duration: 0.35)) { splash = false } } }
            }
            .id(lang)
            .environmentObject(store).environmentObject(nav).environmentObject(acc).environmentObject(al)
            .environment(\.layoutDirection, Lang.dir)
            .environment(\.locale, Lang.locale)
            .preferredColorScheme(.dark)
            .task {
                // أسماء الأندية بالعربيّ: ننتظرها 4 ثواني كحدّ أقصى حتى ما تعلگ الشاشة
                Task { await Teams.load(); ready = true }
                try? await Task.sleep(nanoseconds: 4_000_000_000); ready = true
            }
            .task(id: phase) {
                if phase == .background { Alerts.scheduleBG() }
                guard phase == .active else { return }
                await nav.refreshMode()
                await al.checkAuth()
                if acc.logged { _ = try? await acc.refresh() }
                await al.replan()
                // والتطبيق مفتوح: نتابع مبارياتك لحظة بلحظة
                var n = 0
                while !Task.isCancelled {
                    let live = await al.tick()
                    n += 1
                    if n % 40 == 0 { await al.replan() }
                    try? await Task.sleep(nanoseconds: (live ? 25 : 60) * 1_000_000_000)
                }
            }
        }
    }
}

struct Root: View {
    @EnvironmentObject var nav: Nav
    @EnvironmentObject var acc: Acc
    @State private var mePath = "#/me"
    var body: some View {
        TabView(selection: $nav.tab) {
            if !nav.watch {
            NavigationStack(path: $nav.path) {
                MatchesView().background(C.turf).toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Route.self) { dest($0) }
            }.tabItem { Label(L("المباريات", "Matches"), systemImage: "calendar") }.tag("m")
            }
            NavigationStack {
                ReelsView().toolbar(.hidden, for: .navigationBar).navigationDestination(for: Route.self) { dest($0) }
            }.tabItem { Label(L("أهداف", "Goals"), systemImage: "star.fill") }.tag("g")
            if !nav.watch {
            NavigationStack { TablesView().toolbar(.hidden, for: .navigationBar) }
                .tabItem { Label(L("الترتيب", "Standings"), systemImage: "list.number") }.tag("t")
            }
            SiteView(start: "#/live").id("live" + acc.token).background(C.turf)
                .tabItem { Label(L("البثّ", "Live TV"), systemImage: "play.fill") }.tag("live")
            NavigationStack {
                NewsView().toolbar(.hidden, for: .navigationBar).navigationDestination(for: Route.self) { dest($0) }
            }.tabItem { Label(L("الأخبار", "News"), systemImage: "newspaper") }.tag("n")
            NavigationStack {
                AccountView().toolbar(.hidden, for: .navigationBar).navigationDestination(for: Route.self) { dest($0) }
            }.tabItem { Label(L("ملفّي", "Profile"), systemImage: "person.crop.circle") }.tag("me")
        }
        .tint(C.brand)
        // روابط الودجت ونشاط شاشة القفل: n90://m/slug/id
        .onOpenURL { u in
            guard u.scheme == "n90", u.host == "m" else { return }
            let p = u.pathComponents.filter { $0 != "/" }
            guard p.count >= 2, !nav.watch else { nav.tab = "live"; return }
            nav.tab = "m"; var np = NavigationPath(); np.append(Route.match(p[0], p[1], nil)); nav.path = np
        }
    }
    @ViewBuilder func dest(_ r: Route) -> some View {
        switch r {
        case let .match(slug, id, m): DetailView(slug: slug, id: id, preview: m) { nav.path = NavigationPath(); nav.tab = "live" }
        case let .article(n): ArticleView(n: n)
        case .alerts: AlertsView()
        case .shop: ShopView()
        case let .player(id): PlayerView(id: id)
        case .rank: RankView()
        case let .site(p): SiteView(start: p).id(p + acc.token).background(C.turf).navigationBarTitleDisplayMode(.inline)
        }
    }
}

/* 2.7.0: تبديل اللغة — نحفظها (الـ@AppStorage بالـApp يعيد بناء الواجهة) ونحدّث اللي محفوظ خارج الواجهة */
func switchLang(_ en: Bool) {
    UserDefaults.standard.set(en ? "en" : "ar", forKey: Lang.key)
    Alerts.categories()
    Task { @MainActor in await Alerts.shared.replan() }
}

/* صفحة البثّ: نوقف الفيديو لمّا تطلع من التبويب، ولمّا ترجع يكمّل (وإذا تأخّر كلش يقفز للّحظة الحيّة) */
enum LiveWeb {
    static weak var w: WKWebView?
    static func pause() {
        w?.evaluateJavaScript("document.querySelectorAll('video').forEach(function(v){if(!v.paused){v.__n90p=1;v.pause()}})", completionHandler: nil)
    }
    static func resume() {
        w?.evaluateJavaScript("document.querySelectorAll('video').forEach(function(v){if(v.__n90p){v.__n90p=0;try{var q=v.seekable;if(q.length){var e=q.end(q.length-1);if(e-v.currentTime>40)v.currentTime=Math.max(q.start(0),e-24)}}catch(x){}v.play().catch(function(){})}})", completionHandler: nil)
    }
}

/* صفحات الحساب (البثّ، المتجر، ملفّي…) من الموقع نفسه حتى يبقى تسجيل الدخول ونظام البثّ نفس الموقع بالضبط */
private let POOL = WKProcessPool()
struct SiteView: UIViewRepresentable {
    let start: String
    func makeCoordinator() -> Co { Co() }
    func makeUIView(context: Context) -> WKWebView {
        let c = WKWebViewConfiguration()
        c.processPool = POOL
        c.websiteDataStore = .default()
        c.allowsInlineMediaPlayback = true
        c.mediaTypesRequiringUserActionForPlayback = []
        if #available(iOS 16.4, *) { c.preferences.isElementFullscreenEnabled = true }
        let tok = Acc.shared.token, clear = tok.isEmpty && Acc.shared.clearWeb
        if clear { Acc.shared.clearWeb = false }
        let tj = (try? JSONSerialization.data(withJSONObject: [tok])).flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
        let js = """
        try{localStorage.setItem('kora_welcomed','1');var t=\(tj)[0],o=localStorage.getItem('dw_me_v1')||'';
        if(t&&o!==t){localStorage.setItem('dw_me_v1',t);document.cookie='dw_ut='+encodeURIComponent(t)+';max-age=31536000;path=/;samesite=lax;secure'}
        else if(\(clear ? "true" : "false")&&o){localStorage.removeItem('dw_me_v1');document.cookie='dw_ut=;max-age=0;path=/;samesite=lax;secure'}}catch(e){}
        document.addEventListener('DOMContentLoaded',function(){var s=document.createElement('style');s.textContent='.bnav,.wl{display:none!important}body{padding-bottom:0!important}';document.head.appendChild(s)});
        """
        c.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let w = WKWebView(frame: .zero, configuration: c)
        if start == "#/live" { LiveWeb.w = w }
        w.customUserAgent = nil
        w.evaluateJavaScript("navigator.userAgent") { r, _ in if let ua = r as? String { w.customUserAgent = ua + " N90App/" + APPV } ; w.load(URLRequest(url: URL(string: Net.SITE + "/90min/" + start)!)) }
        w.isOpaque = false; w.backgroundColor = UIColor(C.turf); w.scrollView.backgroundColor = UIColor(C.turf)
        w.allowsBackForwardNavigationGestures = true
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        let rc = UIRefreshControl(); rc.tintColor = UIColor(C.mute)
        rc.addAction(UIAction { _ in w.reload(); rc.endRefreshing() }, for: .valueChanged)
        w.scrollView.refreshControl = rc
        return w
    }
    func updateUIView(_ w: WKWebView, context: Context) {}

    final class Co: NSObject, WKNavigationDelegate, WKUIDelegate {
        /* إذا دخل من صفحة الموقع نفسها، التطبيق ياخذ نفس الحساب */
        func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
            w.evaluateJavaScript("localStorage.getItem('dw_me_v1')||''") { r, _ in
                guard let t = r as? String, !t.isEmpty else { return }
                Task { @MainActor in
                    if !Acc.shared.logged && !Acc.shared.clearWeb { Acc.shared.adopt(t); _ = try? await Acc.shared.refresh() }
                }
            }
        }
        func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let u = a.request.url, let h = u.host else { decisionHandler(.allow); return }
            if u.scheme == "https", h == "dawwirli.watch" || h.hasSuffix(".dawwirli.watch") { decisionHandler(.allow); return }
            if a.targetFrame?.isMainFrame == false { decisionHandler(.allow); return }
            UIApplication.shared.open(u); decisionHandler(.cancel)
        }
        func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
            if let u = a.request.url { UIApplication.shared.open(u) }
            return nil
        }
    }
}
