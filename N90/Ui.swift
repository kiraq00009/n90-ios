import SwiftUI
import UserNotifications

/* ——— ألوان 90 دقيقة (نفس الموقع، الوضع الليلي) ——— */
extension Color {
    init(hex: UInt32, _ a: Double = 1) { self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, opacity: a) }
}
enum C {
    static let turf = Color(hex: 0x0A0B0E), turf2 = Color(hex: 0x14161B), turf3 = Color(hex: 0x1D2027), line = Color(hex: 0x262A32)
    static let chalk = Color(hex: 0xF2F3F5), mute = Color(hex: 0xA3A9B4), dim = Color(hex: 0x7C828E)
    static let brand = Color(hex: 0xE4002B), live = Color(hex: 0xFF3352), gold = Color(hex: 0xF5C542)
}

func rx(_ size: CGFloat, _ w: Font.Weight = .regular) -> Font { Font.custom("Readex Pro", size: size).weight(w) }
func anton(_ size: CGFloat) -> Font { Font.custom("Anton", size: size) }

struct Logo: View {
    let url: String; let size: CGFloat
    var body: some View {
        Group {
            if let u = URL(string: url), !url.isEmpty {
                AsyncImage(url: u) { ph in
                    if let i = ph.image { i.resizable().scaledToFit() } else { Circle().fill(C.turf3).padding(size * 0.1) }
                }
            } else { Circle().fill(C.turf3).padding(size * 0.1) }
        }.frame(width: size, height: size)
    }
}

struct LiveDot: View {
    var color = C.live
    @State private var on = false
    var body: some View {
        Circle().fill(color).frame(width: 7, height: 7).opacity(on ? 0.25 : 1)
            .onAppear { withAnimation(.easeInOut(duration: 0.8).repeatForever()) { on = true } }
    }
}

struct Chip: View {
    let text: String; let on: Bool; var count: Int? = nil; let tap: () -> Void
    var body: some View {
        Button(action: tap) {
            HStack(spacing: 6) {
                Text(text).font(rx(13, .semibold)).foregroundStyle(on ? C.turf : C.mute)
                if let count { Text("\(count)").font(rx(12, .medium)).foregroundStyle(on ? C.turf.opacity(0.6) : C.dim) }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Capsule().fill(on ? C.chalk : C.turf2))
            .overlay(Capsule().stroke(on ? C.chalk : C.line, lineWidth: 1))
        }.buttonStyle(.plain)
    }
}

struct CardBox<V: View>: View {
    @ViewBuilder let content: V
    var body: some View {
        content.frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 14).fill(C.turf2))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(C.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

struct Skel: View {
    let h: CGFloat
    @State private var on = false
    var body: some View {
        RoundedRectangle(cornerRadius: 14).fill(C.turf2).frame(height: h).opacity(on ? 0.9 : 0.45)
            .onAppear { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { on = true } }
    }
}

struct EmptyBox: View {
    let title: String; var body_: String = ""; var action: String? = nil; var tap: () -> Void = {}
    var body: some View {
        VStack(spacing: 6) {
            Text(title).font(rx(16, .bold)).foregroundStyle(C.chalk).multilineTextAlignment(.center)
            if !body_.isEmpty { Text(body_).font(rx(13)).foregroundStyle(C.mute).multilineTextAlignment(.center) }
            if let action {
                Button(action: tap) { Text(action).font(rx(14, .bold)).foregroundStyle(.white).padding(.horizontal, 20).padding(.vertical, 10).background(Capsule().fill(C.brand)) }
                    .buttonStyle(.plain).padding(.top, 8)
            }
        }.frame(maxWidth: .infinity).padding(28)
    }
}

struct Header: View {
    let title: String; var sub = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(rx(26, .heavy)).foregroundStyle(C.chalk)
            if !sub.isEmpty { Text(sub).font(rx(13)).foregroundStyle(C.mute) }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 6)
    }
}

/* ——— فرقي + تذكيراتي (محفوظة بالجهاز) ——— */
final class Store: ObservableObject {
    static let shared = Store()
    @Published var favs: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "favs") ?? [])
    @Published var reminds: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "rem") ?? [])
    func toggleFav(_ id: String) {
        if favs.contains(id) { favs.remove(id) } else { favs.insert(id) }
        UserDefaults.standard.set(Array(favs), forKey: "favs")
    }
    /* تذكير قبل المباراة بربع ساعة: إشعار محلّي بالجهاز، بلا سيرفر */
    @discardableResult func toggleRemind(_ m: Match) -> Bool {
        let c = UNUserNotificationCenter.current()
        if reminds.contains(m.id) {
            reminds.remove(m.id); c.removePendingNotificationRequests(withIdentifiers: [m.id])
            UserDefaults.standard.set(Array(reminds), forKey: "rem"); return false
        }
        reminds.insert(m.id); UserDefaults.standard.set(Array(reminds), forKey: "rem")
        c.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            guard ok else { return }
            let n = UNMutableNotificationContent()
            n.title = "\(m.h.name) × \(m.a.name)"; n.body = "المباراة تبدأ بعد ربع ساعة"; n.sound = .default
            n.userInfo = ["match": m.id, "slug": m.slug]
            let at = max(m.date.addingTimeInterval(-900).timeIntervalSinceNow, 5)
            c.add(UNNotificationRequest(identifier: m.id, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: at, repeats: false)))
        }
        return true
    }
}
