import SwiftUI
import AVFoundation

/* «أهداف»: فيديوهات الأهداف والمهارات بشكل ريلز (نفس قسم #/goals بالموقع، من /90min/social/reels) */
struct Reel: Identifiable, Hashable {
    let id, src, poster, kind, title, who, min: String
    let forHome: Bool
    let hN, hLogo, hS, aN, aLogo, aS, lg, mid: String
}

@MainActor
final class ReelStore: ObservableObject {
    static let shared = ReelStore()
    @Published var items: [Reel]? = nil
    @Published var failed = false
    private var at = Date.distantPast
    private var en = Lang.en          // 2.7.0: أسماء الفرق بلغة التحميل؛ إذا تبدّلت اللغة نعيد التحميل
    private func tn(_ t: J?) -> String {
        let n = t?.s("n") ?? ""
        if Lang.en { return n }
        return Teams.map[n] ?? Teams.map[t?.s("sn") ?? ""] ?? n
    }
    func load() async {
        if items != nil && en == Lang.en && Date().timeIntervalSince(at) < 900 { return }
        do {
            let j = try await Net.json(Net.SITE + "/90min/social/reels", ttl: 600)
            let arr = (j["items"] as? [J]) ?? []
            var out: [Reel] = []
            for x in arr {
                let src = x.s("src")
                guard src.hasPrefix("https://") else { continue }
                let sc = x["sc"] as? J
                let h = x["h"] as? J
                let a = x["a"] as? J
                let minute = (sc?.s("min") ?? "").replacingOccurrences(of: "'+", with: "+").replacingOccurrences(of: "'", with: "")
                let kind = x.s("kind").isEmpty ? "goal" : x.s("kind")
                let r = Reel(id: x.s("id"), src: src, poster: x.s("poster"), kind: kind, title: x.s("t"),
                             who: sc?.s("n") ?? "", min: minute, forHome: (sc?["h"] as? Bool) ?? false,
                             hN: tn(h), hLogo: img(h?.s("logo")), hS: h?.s("s") ?? "",
                             aN: tn(a), aLogo: img(a?.s("logo")), aS: a?.s("s") ?? "",
                             lg: x.s("lg"), mid: x.s("mid"))
                out.append(r)
            }
            items = out; at = Date(); failed = false; en = Lang.en
        } catch {
            if items == nil { failed = true }
        }
    }
}

/* مشغّل واحد للفيديو الظاهر بس (يلفّ لحاله) */
@MainActor
final class ReelPlayer: ObservableObject {
    let q = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var obs: Any?
    @Published var ready = false
    @Published var progress: Double = 0
    @Published var paused = false
    @Published var sound = false
    private var cur = ""
    init() {
        q.isMuted = true
        obs = q.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.2, preferredTimescale: 600), queue: .main) { [weak self] t in
            Task { @MainActor in
                guard let self, let it = self.q.currentItem else { return }
                let d = it.duration.seconds
                if d.isFinite && d > 0 { self.progress = t.seconds / d }
                if t.seconds > 0.05 { self.ready = true }
            }
        }
    }
    func play(_ r: Reel) {
        guard r.id != cur, let u = URL(string: r.src) else { return }
        cur = r.id; ready = false; progress = 0; paused = false
        q.pause(); looper?.disableLooping(); looper = nil; q.removeAllItems()
        looper = AVPlayerLooper(player: q, templateItem: AVPlayerItem(url: u))
        q.isMuted = !sound
        q.play()
    }
    func toggle() { if paused { q.play(); paused = false } else { q.pause(); paused = true } }
    func stop() { q.pause() }
    func resume() { if !paused && !cur.isEmpty { q.play() } }
    func setSound(_ on: Bool) {
        sound = on; q.isMuted = !on
        if on { try? AVAudioSession.sharedInstance().setCategory(.playback); try? AVAudioSession.sharedInstance().setActive(true) }
    }
}

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    final class V: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var pl: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context: Context) -> V { let v = V(); v.pl.player = player; v.pl.videoGravity = .resizeAspect; v.backgroundColor = .black; return v }
    func updateUIView(_ v: V, context: Context) { if v.pl.player !== player { v.pl.player = player } }
}

private var KIND: [String: String] { Lang.en ? ["goal": "Goal", "skill": "Skill", "save": "Save", "moment": "Moment"] : ["goal": "هدف", "skill": "مهارة", "save": "تصدّي", "moment": "لقطة"] }

struct ReelsView: View {
    @StateObject private var store = ReelStore.shared
    @StateObject private var pl = ReelPlayer()
    @Environment(\.scenePhase) private var phase
    @State private var f = "all"
    @State private var list: [Reel] = []
    @State private var sel = 0

    private func rebuild() {
        let all = store.items ?? []
        let p = all.filter { r in f == "all" || (f == "goal" ? r.kind == "goal" : r.kind != "goal") }
        list = p.shuffled(); sel = 0
        if let r = list.first { pl.play(r) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.ignoresSafeArea()
            if store.failed {
                msg(L("ما كدرنا نجيب الفيديوهات، تأكّد من النت وارجع جرّب.", "Couldn't load videos. Check your connection and try again."))
            } else if store.items == nil {
                msg(L("نجيب الأهداف…", "Loading goals…"))
            } else if list.isEmpty {
                msg((store.items ?? []).isEmpty ? L("الفيديوهات تتجمّع بعد كلّ مباراة، ارجع بعد شويّة.", "Videos are added after every match. Check back soon.") : L("ما كو فيديوهات من هالنوع هسّه.", "No videos of this type right now."))
            } else {
                pager
            }
            chips.padding(.top, 10)
        }
        .task { await store.load(); if list.isEmpty { rebuild() } }
        .onChange(of: f) { _ in rebuild() }
        .onChange(of: sel) { i in if list.indices.contains(i) { pl.play(list[i]) } }
        .onChange(of: phase) { p in if p == .active { pl.resume() } else { pl.stop() } }
        .onAppear { pl.resume() }
        .onDisappear { pl.stop() }
    }

    private func msg(_ s: String) -> some View {
        Text(s).font(rx(15, .medium)).foregroundColor(C.mute).multilineTextAlignment(.center).padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var chips: some View {
        HStack(spacing: 8) {
            ForEach([("all", L("الكلّ", "All")), ("goal", L("أهداف", "Goals")), ("skill", L("مهارات ولقطات", "Skills & moments"))], id: \.0) { k, l in
                let on = f == k
                Button { f = k } label: {
                    Text(l).font(rx(13, on ? .bold : .medium)).foregroundColor(on ? .black : C.chalk)
                        .padding(.horizontal, 14).padding(.vertical, 7)
                        .background(Capsule().fill(on ? C.chalk : Color.black.opacity(0.45)))
                }
            }
        }
    }

    /* صفحات عموديّة: TabView مدوَّر (iOS 16 ما بيه تمرير صفحات عموديّ جاهز) */
    private var pager: some View {
        GeometryReader { g in
            TabView(selection: $sel) {
                ForEach(Array(list.enumerated()), id: \.element.id) { i, r in
                    ReelSlide(r: r, active: i == sel, pl: pl)
                        .environment(\.layoutDirection, Lang.dir)
                        .frame(width: g.size.width, height: g.size.height)
                        .rotationEffect(.degrees(-90))
                        .frame(width: g.size.height, height: g.size.width)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(width: g.size.height, height: g.size.width)
            .rotationEffect(.degrees(90), anchor: .topLeading)
            .offset(x: g.size.width)
            .environment(\.layoutDirection, .leftToRight)
        }
        .ignoresSafeArea(edges: .top)
    }
}

struct ReelSlide: View {
    let r: Reel
    let active: Bool
    @ObservedObject var pl: ReelPlayer

    var body: some View {
        ZStack {
            Color.black
            if active { PlayerLayerView(player: pl.q).onTapGesture { pl.toggle() } }
            if !active || !pl.ready {
                AsyncImage(url: URL(string: r.poster)) { ph in
                    if let i = ph.image { i.resizable().scaledToFit() } else { Color.black }
                }.allowsHitTesting(false)
            }
            if active && pl.paused {
                Image(systemName: "play.fill").font(.system(size: 38)).foregroundColor(C.chalk)
                    .frame(width: 72, height: 72).background(Circle().fill(Color.black.opacity(0.5))).allowsHitTesting(false)
            }
            VStack(spacing: 0) {
                Spacer()
                HStack(alignment: .bottom, spacing: 0) {
                    info
                    Spacer(minLength: 8)
                    side
                }
                .padding(.horizontal, 14).padding(.bottom, 14)
                ProgressBar(v: active ? pl.progress : 0)
            }
        }
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(KIND[r.kind] ?? L("لقطة", "Moment")).font(rx(12, .bold)).foregroundColor(.black)
                .padding(.horizontal, 10).padding(.vertical, 2)
                .background(Capsule().fill(r.kind == "goal" ? C.gold : C.chalk))
            if !r.who.isEmpty {
                Text(r.who).font(rx(20, .heavy)).foregroundColor(C.chalk).lineLimit(1)
                Text(sub).font(rx(13, .medium)).foregroundColor(C.mute)
            } else {
                Text(r.title).font(rx(15, .semibold)).foregroundColor(C.chalk).lineLimit(2)
            }
            NavigationLink(value: Route.match(r.lg, r.mid, nil)) {
                HStack(spacing: 6) {
                    Logo(url: r.hLogo, size: 20)
                    Text(r.hN).font(rx(13, .semibold)).lineLimit(1)
                    Text(r.hS).font(anton(16))
                    Text("-").font(anton(16)).foregroundColor(C.mute)
                    Text(r.aS).font(anton(16))
                    Text(r.aN).font(rx(13, .semibold)).lineLimit(1)
                    Logo(url: r.aLogo, size: 20)
                }
                .foregroundColor(C.chalk)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.12)))
            }
            Text(LNAME[r.lg] ?? "").font(rx(12)).foregroundColor(C.dim)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.55)))
    }

    private var sub: String {
        let k = KIND[r.kind] ?? L("لقطة", "Moment")
        let m = r.min.isEmpty ? "" : L(" · الدقيقة \u{2066}\(r.min)\u{2069}", " · \(r.min)'")
        return k + m + " · " + (r.forHome ? r.hN : r.aN)
    }

    private var shareURL: URL { URL(string: Net.SITE + "/90min/#/goals/" + r.id)! }
    private var shareText: String { r.who.isEmpty ? r.title : "\(r.who) — \(r.hN) \(r.hS)-\(r.aS) \(r.aN)" }

    private var side: some View {
        VStack(spacing: 18) {
            Button { pl.setSound(!pl.sound) } label: {
                sideIcon(pl.sound ? "speaker.wave.2.fill" : "speaker.slash.fill", pl.sound ? L("صوت", "Sound") : L("صامت", "Muted"))
            }
            ShareLink(item: shareURL, message: Text(shareText + L(" · 90 دقيقة", " · 90 Minutes"))) { sideIcon("square.and.arrow.up", L("شارك", "Share")) }
            NavigationLink(value: Route.match(r.lg, r.mid, nil)) { sideIcon("sportscourt", L("المباراة", "Match")) }
        }
        .padding(.bottom, 8)
    }

    private func sideIcon(_ s: String, _ l: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: s).font(.system(size: 20, weight: .semibold)).foregroundColor(C.chalk)
                .frame(width: 46, height: 46).background(Circle().fill(Color.black.opacity(0.5)))
            Text(l).font(rx(11, .semibold)).foregroundColor(C.chalk)
        }
    }
}

private struct ProgressBar: View {
    let v: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.white.opacity(0.2))
                Rectangle().fill(C.brand).frame(width: g.size.width * min(max(v, 0), 1))
            }
        }
        .frame(height: 3)
        .environment(\.layoutDirection, .leftToRight)
    }
}
