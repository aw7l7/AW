import Foundation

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
    case originalFilter = "أصلي"
    cancel = " إلغاء"
}

// Extracted for direct string usage
let selectImage = AWStrings.selectImage.rawValue
let selectVideo = "اختر فيديو"
let camera = "كاميرا"
let photoLibrary = "مكتبة الصور"
let undo = "تراجع"
let settings = "إعدادات"
let save = "حفظ"
let share = "مشاركة"
let filterIntensity = "قوة الفلتر"
let original = "أصلي"
let filtered = "معالج"
let comparison = "المقارنة"
let beforeAfter = "قبل/بعد"
let sideBySide = "جانباً بجانب"
let savedSuccessfully = "تم الحفظ بنجاح"
let errorSaving = "حدث خطأ أثناء الحفظ"
let chooseComparisonMode = "اختر نمط المقارنة"
let cinematic = "سينمائي"
let darkroom = "دارك روم"
let a100 = "A100"
let a110 = "A110"
let a200 = "A200"
let originalFilter = "أصلي"
let cancel = "إلغاء"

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
}

// Alignment for RTL support
struct RTLAlignment: AlignmentGuide {
    let direction: ReadingDirection

    init(direction: ReadingDirection = .leftToRight, axes: Axis.Set = .horizontal, _ guide: DefaultAlignmentGuide) {
        self.direction = direction
        // Store the original guide for the appropriate axis
    }

    func measure(in dimensions: Dimension, for axis: Axis) -> CGFloat {
        // Return based on reading direction
        return 0
    }
}

// Extension for Environment values
extension EnvironmentValues {
    var rtlReadingDirection: ReadingDirection {
        get { self[RTLEnvironmentKey.self] }
        set { self[RTLEnvironmentKey.self] = newValue }
    }
}