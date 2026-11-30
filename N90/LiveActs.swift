import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/* يشغّل/يحدّث/ينهي نشاط شاشة القفل لمباريات فرقك. بلا حساب مطوّر ما كو إشعارات سحابيّة (APNs)،
   فالتحديث يصير لمّا التطبيق مفتوح أو بالتحديث بالخلفيّة؛ الساعة تمشي لحالها بينهم. */
enum LiveActs {
    static func sync(_ m: Match) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.2, *) else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let cur = Activity<N90Act>.activities.first { $0.attributes.id == m.id }
        let mn = Int(m.clock.trimmingCharacters(in: .whitespaces).prefix { $0.isNumber }) ?? 0
        let ht = (m.sname + " " + m.detail).range(of: "HT|Half|استراحة", options: [.regularExpression, .caseInsensitive]) != nil
        let label = m.state == "post" ? L("انتهت", "FT") : ht ? L("استراحة", "HT") : (mn > 0 ? "\(mn)'" : status(m).1)
        let st = N90Act.ContentState(hs: m.h.score, ag: m.a.score, label: label,
                                     kick: (m.state == "in" && !ht && mn > 0 && mn <= 125) ? Date().addingTimeInterval(-Double(mn) * 60) : nil, state: m.state)
        if m.state == "in" {
            let c = ActivityContent(state: st, staleDate: Date().addingTimeInterval(20 * 60))
            if let cur { Task { await cur.update(c) } }
            else { _ = try? Activity.request(attributes: N90Act(id: m.id, slug: m.slug, h: m.h.name, a: m.a.name, league: LNAME[m.slug] ?? "", en: Lang.en), content: c, pushType: nil) }
        } else if m.state == "post", let cur {
            Task { await cur.end(ActivityContent(state: st, staleDate: nil), dismissalPolicy: .after(Date().addingTimeInterval(30 * 60))) }
        }
        #endif
    }
}
