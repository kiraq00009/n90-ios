import Foundation
#if canImport(ActivityKit)
import ActivityKit

/* 2.5: النتيجة الحيّة على شاشة القفل والجزيرة (Live Activity) — مشترك بين التطبيق والودجت */
@available(iOS 16.1, *)
struct N90Act: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var hs: String; var ag: String      // نتيجة المضيف / الضيف
        var label: String                   // «67'» أو «استراحة» أو «انتهت»
        var kick: Date?                     // بداية الشوط محسوبة حتى الساعة تمشي لحالها بين التحديثات
        var state: String                   // in / post
    }
    var id: String; var slug: String; var h: String; var a: String; var league: String
    var en: Bool? = nil                     // 2.7.0: لغة التطبيق وقت بدء النشاط (nil = عربي)
}
#endif
