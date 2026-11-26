import SwiftUI
import WebKit
import UserNotifications

enum Route: Hashable {
    case match(String, String, Match?)
    case article(News)
}

/* إشعار التذكير لمّا ينداس يفتح المباراة */
final class Nav: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = Nav()
    @Published var tab = UserDefaults.standard.string(forKey: "tab") ?? "m"   // -tab n لصور الاختبار
    @Published var path = NavigationPath()
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification, withCompletionHandler done: @escaping (UNNotificationPresentationOptions) -> Void) { done([.banner, .sound]) }
    func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse, withCompletionHandler done: @escaping () -> Void) {
        let i = r.notification.request.content.userInfo
        if let id = i["match"] as? String, let slug = i["slug"] as? String {
            DispatchQueue.main.async {
                self.tab = "m"; var p = NavigationPath(); p.append(Route.match(slug, id, nil)); self.path = p
                Store.shared.reminds.remove(id); UserDefaults.standard.set(Array(Store.shared.reminds), forKey: "rem")
            }
        }
        done()
    }
}

@main
struct N90App: App {
    @StateObject private var store = Store.shared
    @StateObject private var nav = Nav.shared
    @State private var ready = false
    init() {
        UNUserNotificationCenter.current().delegate = Nav.shared
        let tb = UITabBarAppearance(); tb.configureWithOpaqueBackground(); tb.backgroundColor = UIColor(C.turf)
        tb.shadowColor = UIColor(C.line)
        UITabBar.appearance().standardAppearance = tb; UITabBar.appearance().scrollEdgeAppearance = tb
        let nb = UINavigationBarAppearance(); nb.configureWithOpaqueBackground(); nb.backgroundColor = UIColor(C.turf); nb.shadowColor = .clear
        UINavigationBar.appearance().standardAppearance = nb; UINavigationBar.appearance().scrollEdgeAppearance = nb
        UINavigationBar.appearance().tintColor = UIColor(C.chalk)
    }
    var body: some Scene {
        WindowGroup {
            Group {
                if ready { Root() } else { C.turf.ignoresSafeArea() }
            }
            .environmentObject(store).environmentObject(nav)
            .environment(\.layoutDirection, .rightToLeft)
            .environment(\.locale, AR)
            .preferredColorScheme(.dark)
            .task {
                // أسماء الأندية بالعربيّ: ننتظرها 4 ثواني كحدّ أقصى حتى ما تعلگ الشاشة
                Task { await Teams.load(); ready = true }
                try? await Task.sleep(nanoseconds: 4_000_000_000); ready = true
            }
        }
    }
}

struct Root: View {
    @EnvironmentObject var nav: Nav
    @State private var mePath = "#/me"
    var body: some View {
        TabView(selection: $nav.tab) {
            NavigationStack(path: $nav.path) {
                MatchesView().background(C.turf).toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Route.self) { dest($0) }
            }.tabItem { Label("المباريات", systemImage: "calendar") }.tag("m")
            NavigationStack { TablesView().toolbar(.hidden, for: .navigationBar) }
                .tabItem { Label("الترتيب", systemImage: "list.number") }.tag("t")
            NavigationStack {
                NewsView().toolbar(.hidden, for: .navigationBar).navigationDestination(for: Route.self) { dest($0) }
            }.tabItem { Label("الأخبار", systemImage: "newspaper") }.tag("n")
            SiteView(start: "#/live").background(C.turf)
                .tabItem { Label("البثّ", systemImage: "play.fill") }.tag("live")
            SiteView(start: "#/me").background(C.turf)
                .tabItem { Label("حسابي", systemImage: "person.crop.circle") }.tag("me")
        }
        .tint(C.brand)
    }
    @ViewBuilder func dest(_ r: Route) -> some View {
        switch r {
        case let .match(slug, id, m): DetailView(slug: slug, id: id, preview: m) { nav.path = NavigationPath(); nav.tab = "live" }
        case let .article(n): ArticleView(n: n)
        }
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
        let js = """
        try{localStorage.setItem('kora_welcomed','1')}catch(e){}
        document.addEventListener('DOMContentLoaded',function(){var s=document.createElement('style');s.textContent='.bnav,.wl{display:none!important}body{padding-bottom:0!important}';document.head.appendChild(s)});
        """
        c.userContentController.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let w = WKWebView(frame: .zero, configuration: c)
        w.customUserAgent = nil
        w.evaluateJavaScript("navigator.userAgent") { r, _ in if let ua = r as? String { w.customUserAgent = ua + " N90App/2.0" } ; w.load(URLRequest(url: URL(string: Net.SITE + "/90min/" + start)!)) }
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
