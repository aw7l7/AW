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

// Extracted for direct string usage
let selectImage = AWStrings.selectImage.rawValue
let selectVideo = AWStrings.selectVideo.rawValue
let camera = AWStrings.camera.rawValue
let photoLibrary = AWStrings.photoLibrary.rawValue
let undo = AWStrings.undo.rawValue
let settings = AWStrings.settings.rawValue
let save = AWStrings.save.rawValue
let share = AWStrings.share.rawValue
let filterIntensity = AWStrings.filterIntensity.rawValue
let original = AWStrings.original.rawValue
let filtered = AWStrings.filtered.rawValue
let comparison = AWStrings.comparison.rawValue
let beforeAfter = AWStrings.beforeAfter.rawValue
let sideBySide = AWStrings.sideBySide.rawValue
let savedSuccessfully = AWStrings.savedSuccessfully.rawValue
let errorSaving = AWStrings.errorSaving.rawValue
let chooseComparisonMode = AWStrings.chooseComparisonMode.rawValue
let cinematic = AWStrings.cinematic.rawValue
let darkroom = AWStrings.darkroom.rawValue
let a100 = AWStrings.a100.rawValue
let a110 = AWStrings.a110.rawValue
let a200 = AWStrings.a200.rawValue
let originalFilter = AWStrings.originalFilter.rawValue
let cancel = AWStrings.cancel.rawValue

// RTL support enum
enum ReadingDirection {
    case leftToRight
    case rightToLeft
}

// View modifier for RTL support
struct RTLEnvironmentKey: EnvironmentKey {
    static var defaultValue: ReadingDirection = .leftToRight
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
        return 0
    }
}
