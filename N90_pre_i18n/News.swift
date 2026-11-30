import SwiftUI

struct TablesView: View {
    @EnvironmentObject var store: Store
    @State private var slug = TABLES[0]
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Header(title: "الترتيب", sub: "فرقك تنعلّم بالأحمر")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { ForEach(TABLES, id: \.self) { s in Chip(text: LNAME[s] ?? s, on: s == slug) { slug = s } } }.padding(.horizontal, 12)
                }.padding(.bottom, 14)
                MiniTable(slug: slug, only: [], mark: store.favs).id(slug)
            }.padding(.bottom, 24)
        }.background(C.turf)
    }
}

struct NewsView: View {
    @State private var list: [News]? = nil
    @State private var src = "all"
    var body: some View {
        let shown = (list ?? []).filter { src == "all" || $0.src == src }
        ScrollView {
            LazyVStack(spacing: 0) {
                Header(title: "الأخبار", sub: "آخر الأخبار الرياضيّة بالعربيّ")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Chip(text: "الكلّ", on: src == "all") { src = "all" }
                        ForEach(NSRC, id: \.0) { k, n in Chip(text: n, on: src == k) { src = k } }
                    }.padding(.horizontal, 12)
                }.padding(.bottom, 12)
                if list == nil { ForEach(0..<4, id: \.self) { _ in Skel(h: 110).padding(.horizontal, 12).padding(.vertical, 6) } }
                else if shown.isEmpty { EmptyBox(title: "ما وصلت أخبار", body_: "تأكّد من النت وجرّب مرّة ثانية.", action: "حدّث") { Task { list = nil; list = await fetchNews() } } }
                else {
                    let first = shown[0]
                    NavigationLink(value: Route.article(first)) { LeadNews(n: first) }.buttonStyle(.plain).padding(.horizontal, 12).padding(.vertical, 4)
                    ForEach(shown.dropFirst()) { n in NavigationLink(value: Route.article(n)) { NewsRow(n: n) }.buttonStyle(.plain) }
                }
            }.padding(.bottom, 24)
        }
        .background(C.turf)
        .refreshable { list = await fetchNews() }
        .task { if list == nil { list = await fetchNews() } }
    }
}

private func meta(_ n: News) -> String { [srcName(n.src), ago(n.at)].filter { !$0.isEmpty }.joined(separator: "، ") }

private struct Pic: View {
    let url: String
    var body: some View {
        AsyncImage(url: URL(string: url)) { ph in
            if let i = ph.image { i.resizable().scaledToFill() } else { C.turf3 }
        }
    }
}

private struct LeadNews: View {
    let n: News
    var body: some View {
        CardBox {
            VStack(alignment: .leading, spacing: 0) {
                if !n.im.isEmpty { Pic(url: n.im).frame(height: 200).frame(maxWidth: .infinity).clipped() }
                VStack(alignment: .leading, spacing: 6) {
                    Text(n.t).font(rx(18, .heavy)).foregroundStyle(C.chalk).lineLimit(3).multilineTextAlignment(.leading)
                    if !n.d.isEmpty { Text(n.d).font(rx(13)).foregroundStyle(C.mute).lineLimit(2).multilineTextAlignment(.leading) }
                    Text(meta(n)).font(rx(12, .medium)).foregroundStyle(C.dim)
                }.padding(14)
            }
        }
    }
}

private struct NewsRow: View {
    let n: News
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(n.t).font(rx(15, .bold)).foregroundStyle(C.chalk).lineLimit(3).multilineTextAlignment(.leading)
                Text(meta(n)).font(rx(12, .medium)).foregroundStyle(C.dim)
            }.frame(maxWidth: .infinity, alignment: .leading)
            if !n.im.isEmpty { Pic(url: n.im).frame(width: 96, height: 72).clipShape(RoundedRectangle(cornerRadius: 10)) }
        }.padding(.horizontal, 16).padding(.vertical, 12).contentShape(Rectangle())
    }
}

struct ArticleView: View {
    let n: News
    @Environment(\.openURL) private var openURL
    @State private var a: Article? = nil
    @State private var err = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                let im = (a?.im.isEmpty == false ? a!.im : n.im)
                if !im.isEmpty { Pic(url: im).frame(height: 220).frame(maxWidth: .infinity).clipped() }
                VStack(alignment: .leading, spacing: 8) {
                    Text((a?.t.isEmpty == false ? a!.t : n.t)).font(rx(22, .heavy)).foregroundStyle(C.chalk)
                    Text([a?.by ?? "", ago(n.at)].filter { !$0.isEmpty }.joined(separator: "، ")).font(rx(12, .medium)).foregroundStyle(C.dim)
                }.padding(.horizontal, 18).padding(.vertical, 16)
                if let a, !a.blocks.isEmpty {
                    ForEach(Array(a.blocks.enumerated()), id: \.offset) { _, b in
                        switch b.0 {
                        case "lead": Text(b.1).font(rx(17, .semibold)).foregroundStyle(C.chalk).padding(.horizontal, 18).padding(.vertical, 8)
                        case "h": Text(b.1).font(rx(18, .heavy)).foregroundStyle(C.chalk).padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 6)
                        case "im": Pic(url: b.1).frame(maxWidth: .infinity).frame(height: 210).clipped().padding(.vertical, 10)
                        default: Text(b.1).font(rx(16)).foregroundStyle(C.chalk.opacity(0.9)).lineSpacing(8).padding(.horizontal, 18).padding(.vertical, 6)
                        }
                    }
                    Button { if let u = URL(string: n.u) { openURL(u) } } label: {
                        Text("المصدر: \(srcName(n.src)) — افتح الخبر الأصليّ").font(rx(13, .semibold)).foregroundStyle(C.mute)
                    }.padding(18)
                } else if a != nil || err {
                    EmptyBox(title: "ما كدرنا نعرض الخبر هنا", body_: "تكدر تفتحه بموقعه الأصليّ.", action: "افتح بالمتصفّح") { if let u = URL(string: n.u) { openURL(u) } }
                } else {
                    ForEach(0..<4, id: \.self) { _ in Skel(h: 60).padding(.horizontal, 18).padding(.vertical, 6) }
                }
            }.padding(.bottom, 32)
        }
        .background(C.turf)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(srcName(n.src)).font(rx(14, .semibold)).foregroundStyle(C.mute) }
            ToolbarItem(placement: .primaryAction) { if let u = URL(string: n.u) { ShareLink(item: u, subject: Text(n.t)) { Image(systemName: "square.and.arrow.up") } } }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task { do { a = try await fetchArticle(n.u) } catch { err = true } }
    }
}
