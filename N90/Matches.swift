import SwiftUI

struct Brand: View {
    var body: some View {
        HStack(spacing: 6) {
            Text("90").font(anton(28)).foregroundStyle(C.brand)
            Text(L("دقيقة", "Minutes")).font(rx(20, .heavy)).foregroundStyle(C.chalk)
        }
    }
}

func fmtDM(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "d/M"; return f.string(from: d) }

/* النتيجة: صاحب الأرض يمين (HStack بالاتّجاه العربيّ) */
struct Score: View {
    let h: String; let a: String; let size: CGFloat
    var body: some View {
        HStack(spacing: size * 0.25) { Text(h); Text("-"); Text(a) }.font(anton(size)).foregroundStyle(C.chalk)
    }
}
