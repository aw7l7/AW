import Foundation
import SwiftUI

// Arabic localization strings for the AW app
enum AWStrings: String {
    case appName = "AW"
    case selectImage = "اختر صورة"
    case selectVideo = "اختر فيديو"
    case camera = "كاميرا"
    case photoLibrary = "مكتبة الصور"
    case undo = "تراجع"
    case settings = "إعدادات"
    case save = "حفظ"
    case share = "مشاركة"
    case filterIntensity = "قوة الفلتر"
    case original = "أصلي"
    case filtered = "معالج"
    case comparison = "المقارنة"
    case beforeAfter = "قبل/بعد"
    case sideBySide = "جانباً بجانب"
    case savedSuccessfully = "تم الحفظ بنجاح"
    case errorSaving = "حدث خطأ أثناء الحفظ"
    case chooseComparisonMode = "اختر نمط المقارنة"
    case cinematic = "سينمائي"
    case darkroom = "دارك روم"
    case a100 = "A100"
    case a110 = "A110"
    case a200 = "A200"
    case originalFilter = "فلتر أصلي"
    case cancel = "إلغاء"
}

// RTL support enum
enum ReadingDirection: Sendable {
    case leftToRight
    case rightToLeft
}

// View modifier for RTL support
struct RTLEnvironmentKey: EnvironmentKey {
    static let defaultValue: ReadingDirection = .leftToRight
}

extension EnvironmentValues {
    var readingDirection: ReadingDirection {
        get { self[RTLEnvironmentKey.self] }
        set { self[RTLEnvironmentKey.self] = newValue }
    }

    var rtlReadingDirection: ReadingDirection {
        get { self[RTLEnvironmentKey.self] }
        set { self[RTLEnvironmentKey.self] = newValue }
    }
}

// Alignment helper for RTL support
struct RTLAlignment {
    let direction: ReadingDirection

    init(direction: ReadingDirection = .leftToRight) {
        self.direction = direction
    }

    func measure(in dimensions: ViewDimensions, for axis: Axis) -> CGFloat {
        0
    }
}
