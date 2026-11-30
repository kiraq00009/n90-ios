import Foundation
import SwiftUI

/* 2.7.0: لغة التطبيق — عربي أو إنكليزي. الاختيار محفوظ بـ n90_lang، وإذا ما مختار نتبع لغة الجهاز.
   مشترك بين التطبيق والودجت (الودجت ما يشوف اختيار التطبيق لأن ما عدنا app group، فيتبع لغة الجهاز). */
enum Lang {
    static let key = "n90_lang"
    static var en: Bool {
        if let v = UserDefaults.standard.string(forKey: key), !v.isEmpty { return v == "en" }
        return !(Locale.preferredLanguages.first ?? "ar").hasPrefix("ar")
    }
    static var dir: LayoutDirection { en ? .leftToRight : .rightToLeft }
    static var locale: Locale { en ? Locale(identifier: "en_US") : Locale(identifier: "ar@numbers=latn") }
}

func L(_ ar: String, _ en: String) -> String { Lang.en ? en : ar }
