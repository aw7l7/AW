import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Strings Fallback
enum AWStrings: String {
    case save = "حفظ"
    case undo = "تراجع"
    case selectImage = "اختيار صورة"
    case selectVideo = "اختيار فيديو"
    case settings = "الإعدادات"
}

// MARK: - 11 Built-In Filters
enum BuiltInFilter: String, CaseIterable, Identifiable {
    case a100
    case a110
    case a200
    case f300
    case f310
    case f320
    case m400
    case m410
    case v500
    case v510
    case c600

    var id: String { rawValue }

    var arabic: String {
        switch self {
        case .a100: return "A100"
        case .a110: return "A110"
        case .a200: return "A200"
        case .f300: return "F300"
        case .f310: return "F310"
        case .f320: return "F320"
        case .m400: return "M400"
        case .m410: return "M410"
        case .v500: return "V500"
        case .v510: return "V510"
        case .c600: return "C600"
        }
    }

    var subtitleArabic: String {
        switch self {
        case .a100: return "دافئ فيلمي"
        case .a110: return "سينمائي متوازن"
        case .a200: return "بارد درامي"
        case .f300: return "كلاسيك كوداك"
        case .f310: return "بورتريه ناعم"
        case .f320: return "غروب ذهبي"
        case .m400: return "أبيض وأسود"
        case .m410: return "مونو حاد"
        case .v500: return "ريترو قديم"
        case .v510: return "حنين دافئ"
        case .c600: return "أكشن سينمائي"
        }
    }
}

// MARK: - Manual Adjustments Model
struct ManualAdjustments: Equatable {
    var brightness: Double = 0.0   // -0.35 ... +0.35
    var contrast: Double = 1.0     // 0.70 ... 1.45
    var sharpness: Double = 0.0    // 0.00 ... 1.00

    var isDefault: Bool {
        abs(brightness) < 0.001 && abs(contrast - 1.0) < 0.001 && abs(sharpness) < 0.001
    }
}

// MARK: - Film Filter Engine (Fast Preview + Full Export)
enum FilmFilterEngine {
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(
        to source: CIImage,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ManualAdjustments = ManualAdjustments()
    ) -> CIImage {
        let extent = source.extent
        guard !extent.isEmpty, extent.width > 1, extent.height > 1 else { return source }

        let working = source.clampedToExtent()
        var current = working

        if let filter = filter {
            let clampedIntensity = max(0.0, min(1.0, intensity))
            if clampedIntensity > 0.001 {
                let styled: CIImage
                switch filter {
                case .a100:
                    styled = applyWarmFilm(to: working)
                case .a110:
                    styled = applyBalancedCinema(to: working)
                case .a200:
                    styled = applyMoodyCool(to: working)
                case .f300:
                    styled = applyClassicKodak(to: working)
                case .f310:
                    styled = applySoftPortrait(to: working)
                case .f320:
                    styled = applyGoldenHour(to: working)
                case .m400:
                    styled = applyFilmBW(to: working)
                case .m410:
                    styled = applyHighContrastMono(to: working)
                case .v500:
                    styled = applyVintageRetro(to: working)
                case .v510:
                    styled = applyWarmNostalgia(to: working)
                case .c600:
                    styled = applyCinemaAction(to: working)
                }

                let dissolve = CIFilter.dissolveTransition()
                dissolve.inputImage = working
                dissolve.targetImage = styled.cropped(to: working.extent)
                dissolve.time = Float(clampedIntensity)
                if let dissolved = dissolve.outputImage {
                    current = dissolved
                }
            }
        }

        if !adjustments.isDefault {
            let controls = CIFilter.colorControls()
            controls.inputImage = current
            controls.brightness = Float(adjustments.brightness)
            controls.contrast = Float(adjustments.contrast)
            if let adjusted = controls.outputImage {
                current = adjusted
            }

            if adjustments.sharpness > 0.001 {
                let sharpen = CIFilter.sharpenLuminance()
                sharpen.inputImage = current
                sharpen.sharpness = Float(adjustments.sharpness)
                if let sharpened = sharpen.outputImage {
                    current = sharpened
                }
            }
        }

        return current.cropped(to: extent)
    }

    private static func applyWarmFilm(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 7850, y: -2)
        temp.targetNeutral = CIVector(x: 6500, y: 5)
        current = temp.outputImage ?? current

        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = current
        hs.highlightAmount = 0.78
        hs.shadowAmount = 0.28
        current = hs.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.05)
        curve.point1 = CGPoint(x: 0.25, y: 0.22)
        curve.point2 = CGPoint(x: 0.50, y: 0.53)
        curve.point3 = CGPoint(x: 0.75, y: 0.79)
        curve.point4 = CGPoint(x: 1.0, y: 0.96)
        current = curve.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.34
        current = vibrance.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 1.12
        color.contrast = 1.10
        current = color.outputImage ?? current

        return current
    }

    private static func applyBalancedCinema(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 7200, y: -5)
        temp.targetNeutral = CIVector(x: 6500, y: 2)
        current = temp.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.06)
        curve.point1 = CGPoint(x: 0.25, y: 0.19)
        curve.point2 = CGPoint(x: 0.50, y: 0.50)
        curve.point3 = CGPoint(x: 0.75, y: 0.81)
        curve.point4 = CGPoint(x: 1.0, y: 0.95)
        current = curve.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.36
        current = vibrance.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 1.08
        color.contrast = 1.14
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.45
        vignette.radius = 1.65
        current = vignette.outputImage ?? current

        return current
    }

    private static func applyMoodyCool(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 4950, y: 2)
        temp.targetNeutral = CIVector(x: 6500, y: -6)
        current = temp.outputImage ?? current

        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = current
        hs.highlightAmount = 0.76
        hs.shadowAmount = 0.05
        current = hs.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.08)
        curve.point1 = CGPoint(x: 0.25, y: 0.20)
        curve.point2 = CGPoint(x: 0.50, y: 0.46)
        curve.point3 = CGPoint(x: 0.75, y: 0.72)
        curve.point4 = CGPoint(x: 1.0, y: 0.92)
        current = curve.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.72
        color.contrast = 1.18
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.62
        vignette.radius = 1.5
        current = vignette.outputImage ?? current

        return current
    }

    private static func applyClassicKodak(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 7400, y: 4)
        temp.targetNeutral = CIVector(x: 6500, y: 0)
        current = temp.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.30
        current = vibrance.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 1.15
        color.contrast = 1.12
        current = color.outputImage ?? current

        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = current
        hs.highlightAmount = 0.84
        hs.shadowAmount = 0.20
        current = hs.outputImage ?? current

        return current
    }

    private static func applySoftPortrait(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 6900, y: 6)
        temp.targetNeutral = CIVector(x: 6500, y: 2)
        current = temp.outputImage ?? current

        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = current
        hs.highlightAmount = 0.72
        hs.shadowAmount = 0.32
        current = hs.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.92
        color.contrast = 0.96
        current = color.outputImage ?? current

        return current
    }

    private static func applyGoldenHour(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 8400, y: 8)
        temp.targetNeutral = CIVector(x: 6500, y: 4)
        current = temp.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.40
        current = vibrance.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 1.18
        color.contrast = 1.08
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.32
        vignette.radius = 1.75
        current = vignette.outputImage ?? current

        return current
    }

    private static func applyFilmBW(to image: CIImage) -> CIImage {
        var current = image

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.0
        color.contrast = 1.12
        current = color.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.05)
        curve.point1 = CGPoint(x: 0.25, y: 0.22)
        curve.point2 = CGPoint(x: 0.50, y: 0.50)
        curve.point3 = CGPoint(x: 0.75, y: 0.78)
        curve.point4 = CGPoint(x: 1.0, y: 0.95)
        current = curve.outputImage ?? current

        return current
    }

    private static func applyHighContrastMono(to image: CIImage) -> CIImage {
        var current = image

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.0
        color.contrast = 1.26
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.50
        vignette.radius = 1.55
        current = vignette.outputImage ?? current

        return current
    }

    private static func applyVintageRetro(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 7500, y: 5)
        temp.targetNeutral = CIVector(x: 6500, y: 0)
        current = temp.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.85
        color.contrast = 1.08
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.48
        vignette.radius = 1.6
        current = vignette.outputImage ?? current

        return current
    }

    private static func applyWarmNostalgia(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 8000, y: 6)
        temp.targetNeutral = CIVector(x: 6500, y: 3)
        current = temp.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.94
        color.contrast = 1.06
        current = color.outputImage ?? current

        return current
    }

    private static func applyCinemaAction(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 5400, y: -4)
        temp.targetNeutral = CIVector(x: 6500, y: -2)
        current = temp.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.28
        current = vibrance.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 1.10
        color.contrast = 1.20
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.45
        vignette.radius = 1.65
        current = vignette.outputImage ?? current

        return current
    }

    static func renderUIImage(
        from source: UIImage,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ManualAdjustments
    ) -> UIImage {
        guard let ciImage = CIImage(image: source) else { return source }
        let output = apply(to: ciImage, filter: filter, intensity: intensity, adjustments: adjustments)
        guard !output.extent.isEmpty,
              let cgImage = ciContext.createCGImage(output, from: output.extent) else {
            return source
        }
        return UIImage(cgImage: cgImage, scale: source.scale, orientation: source.imageOrientation)
    }

    static func makeVideoComposition(
        for asset: AVAsset,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ManualAdjustments
    ) -> AVVideoComposition? {
        let hasFilter = filter != nil && intensity > 0.001
        guard hasFilter || !adjustments.isDefault else { return nil }
        return AVMutableVideoComposition(asset: asset) { request in
            let output = apply(
                to: request.sourceImage,
                filter: filter,
                intensity: intensity,
                adjustments: adjustments
            )
            request.finish(with: output, context: ciContext)
        }
    }

    static func resizeImage(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        guard max(size.width, size.height) > maxDimension else { return image }
        let scale = maxDimension / max(size.width, size.height)
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - Main Content View
struct ContentView: View {
    @Environment(\.layoutDirection) var layoutDirection
    @StateObject private var filterManager = FilterManager()

    @State private var selectedImage: UIImage?
    @State private var selectedVideo: URL?
    @State private var isShowingPhotoPicker = false
    @State private var isShowingVideoPicker = false
    @State private var showSettings = false
    @State private var isComparingOriginal = false

    @State private var isSaving = false
    @State private var showSaveAlert = false
    @State private var saveAlertMessage = ""

    private var isRTL: Bool {
        layoutDirection == .rightToLeft
    }

    private var previewDisplayImage: UIImage? {
        if isComparingOriginal {
            return selectedImage
        }
        return filterManager.filteredImage ?? selectedImage
    }

    private var hasMedia: Bool {
        selectedImage != nil || selectedVideo != nil
    }

    private var hasActiveEdits: Bool {
        filterManager.selectedFilter != nil || !filterManager.adjustments.isDefault
    }

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 8) {
                    topToolbar
                        .padding(.horizontal, 12)
                        .padding(.top, 6)

                    ZStack(alignment: .top) {
                        PreviewView(
                            displayImage: previewDisplayImage,
                            selectedVideo: $selectedVideo,
                            selectedFilter: filterManager.selectedFilter,
                            filterIntensity: filterManager.filterIntensity,
                            adjustments: filterManager.adjustments,
                            isComparingOriginal: $isComparingOriginal
                        )

                        if selectedImage != nil && hasActiveEdits {
                            Text(isComparingOriginal ? "الأصلية" : "اضغط مطوّلاً للمقارنة")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.6))
                                .cornerRadius(12)
                                .padding(.top, 8)
                        }
                    }
                    .frame(minHeight: 200, maxHeight: .infinity)
                    .padding(.horizontal, 12)

                    bottomFilterPanel
                        .padding(.horizontal, 12)
                        .padding(.bottom, 8)
                }

                if isSaving {
                    Color.black.opacity(0.55).ignoresSafeArea()
                    VStack(spacing: 12) {
                        ProgressView()
                            .scaleEffect(1.3)
                            .tint(.white)
                        Text(selectedVideo != nil ? "جاري تصدير وحفظ الفيديو..." : "جاري حفظ الصورة...")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.white)
                    }
                    .padding(24)
                    .background(Color(.systemGray6).opacity(0.25))
                    .cornerRadius(16)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarHidden(true)
            .sheet(isPresented: $isShowingPhotoPicker) {
                PhotoPicker(selectedImage: $selectedImage)
            }
            .sheet(isPresented: $isShowingVideoPicker) {
                VideoPicker(selectedVideo: $selectedVideo)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(activeVideoURL: selectedVideo)
                    .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
            }
            .alert(AWStrings.save.rawValue, isPresented: $showSaveAlert) {
                Button("موافق", role: .cancel) { }
            } message: {
                Text(saveAlertMessage)
            }
            .onChange(of: selectedImage) { newImage in
                if let image = newImage {
                    selectedVideo = nil
                    filterManager.loadImage(image)
                }
            }
            .onChange(of: selectedVideo) { newURL in
                if let url = newURL {
                    selectedImage = nil
                    filterManager.loadVideo(url)
                }
            }
        }
        .navigationViewStyle(.stack)
        .environment(\.layoutDirection, isRTL ? .rightToLeft : .leftToRight)
    }

    private var topToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button(AWStrings.undo.rawValue) {
                    filterManager.resetFilter()
                }
                .buttonStyle(.bordered)
                .tint(.gray)
                .disabled(!hasActiveEdits)

                Button(AWStrings.selectImage.rawValue) {
                    isShowingPhotoPicker = true
                }
                .buttonStyle(.borderedProminent)
                .tint(.blue)

                Button(AWStrings.selectVideo.rawValue) {
                    isShowingVideoPicker = true
                }
                .buttonStyle(.bordered)
                .tint(.green)

                Button(action: { showSettings = true }) {
                    Label(AWStrings.settings.rawValue, systemImage: "gearshape")
                }
                .buttonStyle(.bordered)
                .tint(.gray)

                Button(AWStrings.save.rawValue) {
                    saveCurrentMedia()
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(!hasMedia || isSaving)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.08))
        .cornerRadius(14)
    }

    private var bottomFilterPanel: some View {
        VStack(spacing: 6) {
            if hasMedia {
                VStack(spacing: 6) {
                    if filterManager.selectedFilter != nil {
                        InstantSliderRow(
                            title: "الشدة",
                            value: filterManager.filterIntensity,
                            range: 0...1,
                            displayText: { "\(Int($0 * 100))%" },
                            onCommit: { filterManager.commitIntensity($0) }
                        )
                    }

                    InstantSliderRow(
                        title: "السطوع",
                        value: filterManager.adjustments.brightness,
                        range: -0.35...0.35,
                        displayText: { "\(Int(($0 / 0.35) * 100))%" },
                        onCommit: { filterManager.commitBrightness($0) }
                    )

                    InstantSliderRow(
                        title: "التباين",
                        value: filterManager.adjustments.contrast,
                        range: 0.70...1.45,
                        displayText: { "\(Int(($0 - 1.0) * 100))%" },
                        onCommit: { filterManager.commitContrast($0) }
                    )

                    InstantSliderRow(
                        title: "الحدة",
                        value: filterManager.adjustments.sharpness,
                        range: 0...1,
                        displayText: { "\(Int($0 * 100))%" },
                        onCommit: { filterManager.commitSharpness($0) }
                    )
                }
                .padding(.top, 8)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    FilterThumbnailCard(
                        title: "الأصلي",
                        subtitle: "بدون فلتر",
                        thumbnail: filterManager.originalThumbnail,
                        isSelected: filterManager.selectedFilter == nil
                    ) {
                        filterManager.selectFilter(nil)
                    }

                    ForEach(BuiltInFilter.allCases) { filter in
                        FilterThumbnailCard(
                            title: filter.arabic,
                            subtitle: filter.subtitleArabic,
                            thumbnail: filterManager.filterThumbnails[filter] ?? filterManager.originalThumbnail,
                            isSelected: filterManager.selectedFilter == filter
                        ) {
                            filterManager.selectFilter(filter)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.08))
        .cornerRadius(14)
    }

    private func saveCurrentMedia() {
        guard !isSaving else { return }

        let finishWithMessage: (String) -> Void = { msg in
            DispatchQueue.main.async {
                self.isSaving = false
                self.saveAlertMessage = msg
                self.showSaveAlert = true
            }
        }

        let proceedSave = {
            if let videoURL = selectedVideo {
                saveFilteredVideo(url: videoURL, completion: finishWithMessage)
            } else if let image = filterManager.filteredImage ?? selectedImage {
                saveFilteredImage(image, completion: finishWithMessage)
            } else {
                finishWithMessage("لا يوجد محتوى للحفظ.")
            }
        }

        if #available(iOS 14, *) {
            let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
            if status == .authorized || status == .limited {
                proceedSave()
            } else if status == .notDetermined {
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
                    if newStatus == .authorized || newStatus == .limited {
                        proceedSave()
                    } else {
                        finishWithMessage("تم رفض إذن إضافة الصور. فعّله من الإعدادات.")
                    }
                }
            } else {
                finishWithMessage("إذن إضافة الصور متوقف. فعّله من إعدادات الآيفون.")
            }
        } else {
            PHPhotoLibrary.requestAuthorization { status in
                if status == .authorized {
                    proceedSave()
                } else {
                    finishWithMessage("تم رفض إذن إضافة الصور.")
                }
            }
        }
    }

    private func saveFilteredImage(_ image: UIImage, completion: @escaping (String) -> Void) {
        isSaving = true
        DispatchQueue.global(qos: .userInitiated).async {
            guard let data = image.jpegData(compressionQuality: 0.92) else {
                completion("تعذر تجهيز الصورة للحفظ.")
                return
            }

            PHPhotoLibrary.shared().performChanges({
                let creationRequest = PHAssetCreationRequest.forAsset()
                creationRequest.addResource(with: .photo, data: data, options: nil)
            }) { success, error in
                if success {
                    completion("تم حفظ الصورة في الاستوديو بنجاح.")
                } else {
                    completion("فشل الحفظ: \(error?.localizedDescription ?? "تحقق من صلاحية الصور في Info.plist")")
                }
            }
        }
    }

    private func saveFilteredVideo(url: URL, completion: @escaping (String) -> Void) {
        isSaving = true
        let activeFilter = filterManager.selectedFilter
        let intensity = filterManager.filterIntensity
        let adjustments = filterManager.adjustments

        let hasFilter = activeFilter != nil && intensity > 0.001
        guard hasFilter || !adjustments.isDefault else {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { success, error in
                completion(success ? "تم حفظ الفيديو في الاستوديو بنجاح." : "فشل حفظ الفيديو: \(error?.localizedDescription ?? "خطأ غير معروف")")
            }
            return
        }

        let asset = AVURLAsset(url: url)
        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            completion("تعذر بدء تصدير الفيديو.")
            return
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("AW_export_\(UUID().uuidString).mp4")
        try? FileManager.default.removeItem(at: outputURL)

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.shouldOptimizeForNetworkUse = true
        exportSession.videoComposition = FilmFilterEngine.makeVideoComposition(
            for: asset,
            filter: activeFilter,
            intensity: intensity,
            adjustments: adjustments
        )

        exportSession.exportAsynchronously {
            switch exportSession.status {
            case .completed:
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: outputURL)
                }) { success, error in
                    try? FileManager.default.removeItem(at: outputURL)
                    completion(success ? "تم حفظ الفيديو بالفلتر في الاستوديو بنجاح." : "فشل حفظ الفيديو: \(error?.localizedDescription ?? "خطأ غير معروف")")
                }
            default:
                try? FileManager.default.removeItem(at: outputURL)
                completion("تعذر تصدير الفيديو: \(exportSession.error?.localizedDescription ?? "خطأ غير معروف")")
            }
        }
    }
}

// MARK: - Instant Slider Row (Smooth Drag + Apply on Release)
struct InstantSliderRow: View {
    let title: String
    let value: Double
    let range: ClosedRange<Double>
    let displayText: (Double) -> String
    let onCommit: (Double) -> Void

    @State private var draftValue: Double
    @State private var isDragging = false

    init(
        title: String,
        value: Double,
        range: ClosedRange<Double>,
        displayText: @escaping (Double) -> String,
        onCommit: @escaping (Double) -> Void
    ) {
        self.title = title
        self.value = value
        self.range = range
        self.displayText = displayText
        self.onCommit = onCommit
        _draftValue = State(initialValue: value)
    }

    private var activeValue: Double {
        isDragging ? draftValue : value
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.caption)
                .foregroundColor(.gray)
                .frame(width: 46, alignment: .leading)

            Slider(
                value: Binding(
                    get: { activeValue },
                    set: { newVal in
                        draftValue = newVal
                    }
                ),
                in: range,
                onEditingChanged: { editing in
                    isDragging = editing
                    if !editing {
                        onCommit(draftValue)
                    }
                }
            )
            .tint(.orange)

            Text(displayText(activeValue))
                .font(.caption.monospacedDigit())
                .foregroundColor(.white)
                .frame(width: 44, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .onChange(of: value) { newValue in
            if !isDragging {
                draftValue = newValue
            }
        }
    }
}

// MARK: - Filter Thumbnail Card
struct FilterThumbnailCard: View {
    let title: String
    let subtitle: String
    let thumbnail: UIImage?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    if let thumb = thumbnail {
                        Image(uiImage: thumb)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Color.gray.opacity(0.35)
                        Image(systemName: "camera.filters")
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
                .frame(width: 60, height: 60)
                .clipped()
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2.5)
                )

                Text(title)
                    .font(.caption.weight(isSelected ? .bold : .semibold))
                    .foregroundColor(isSelected ? .orange : .white)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 9))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }
            .frame(width: 72)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Filter Manager
@MainActor
class FilterManager: ObservableObject {
    @Published var originalImage: UIImage?
    @Published var fastPreviewImage: UIImage?
    @Published var filteredImage: UIImage?
    @Published var originalThumbnail: UIImage?
    @Published var filterThumbnails: [BuiltInFilter: UIImage] = [:]

    @Published var selectedFilter: BuiltInFilter? = nil
    @Published var filterIntensity: Double = 0.75
    @Published var adjustments = ManualAdjustments()
    @Published var originalVideoURL: URL?

    private var renderTicket: Int = 0

    func loadImage(_ image: UIImage) {
        renderTicket += 1
        originalVideoURL = nil
        originalImage = image
        fastPreviewImage = FilmFilterEngine.resizeImage(image, maxDimension: 550)
        filteredImage = image
        selectedFilter = nil
        filterIntensity = 0.75
        adjustments = ManualAdjustments()
        generateThumbnails(from: image)
    }

    func loadVideo(_ url: URL) {
        renderTicket += 1
        originalImage = nil
        fastPreviewImage = nil
        filteredImage = nil
        originalVideoURL = url
        selectedFilter = nil
        filterIntensity = 0.75
        adjustments = ManualAdjustments()
        generateVideoThumbnails(from: url)
    }

    func selectFilter(_ filter: BuiltInFilter?) {
        selectedFilter = filter
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func commitIntensity(_ value: Double) {
        filterIntensity = value
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func commitBrightness(_ value: Double) {
        adjustments.brightness = value
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func commitContrast(_ value: Double) {
        adjustments.contrast = value
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func commitSharpness(_ value: Double) {
        adjustments.sharpness = value
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func resetFilter() {
        renderTicket += 1
        selectedFilter = nil
        adjustments = ManualAdjustments()
        filteredImage = originalImage
    }

    private func renderImage(fullResolution: Bool) {
        guard let original = originalImage else { return }
        if selectedFilter == nil && adjustments.isDefault {
            filteredImage = original
            return
        }

        let source = fullResolution ? original : (fastPreviewImage ?? original)
        let filter = selectedFilter
        let intensity = filterIntensity
        let currentAdjustments = adjustments

        renderTicket += 1
        let currentTicket = renderTicket

        DispatchQueue.global(qos: .userInteractive).async {
            let result = FilmFilterEngine.renderUIImage(
                from: source,
                filter: filter,
                intensity: intensity,
                adjustments: currentAdjustments
            )
            DispatchQueue.main.async {
                guard self.renderTicket == currentTicket else { return }
                self.filteredImage = result
            }
        }
    }

    private func generateThumbnails(from image: UIImage) {
        let baseThumb = FilmFilterEngine.resizeImage(image, maxDimension: 120)
        self.originalThumbnail = baseThumb
        self.filterThumbnails = [:]

        DispatchQueue.global(qos: .utility).async {
            var generated: [BuiltInFilter: UIImage] = [:]
            for filter in BuiltInFilter.allCases {
                let styled = FilmFilterEngine.renderUIImage(
                    from: baseThumb,
                    filter: filter,
                    intensity: 0.85,
                    adjustments: ManualAdjustments()
                )
                generated[filter] = styled
            }
            DispatchQueue.main.async {
                self.filterThumbnails = generated
            }
        }
    }

    private func generateVideoThumbnails(from url: URL) {
        self.originalThumbnail = nil
        self.filterThumbnails = [:]

        DispatchQueue.global(qos: .utility).async {
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 140, height: 140)

            guard let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil) else { return }
            let frame = UIImage(cgImage: cgImage)

            var generated: [BuiltInFilter: UIImage] = [:]
            for filter in BuiltInFilter.allCases {
                let styled = FilmFilterEngine.renderUIImage(
                    from: frame,
                    filter: filter,
                    intensity: 0.85,
                    adjustments: ManualAdjustments()
                )
                generated[filter] = styled
            }

            DispatchQueue.main.async {
                self.originalThumbnail = frame
                self.filterThumbnails = generated
            }
        }
    }
}

// MARK: - Preview View
struct PreviewView: View {
    let displayImage: UIImage?
    @Binding var selectedVideo: URL?
    let selectedFilter: BuiltInFilter?
    let filterIntensity: Double
    let adjustments: ManualAdjustments
    @Binding var isComparingOriginal: Bool

    var body: some View {
        ZStack {
            if let image = displayImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .cornerRadius(12)
                    .onLongPressGesture(
                        minimumDuration: 0.1,
                        maximumDistance: 50,
                        pressing: { pressing in
                            isComparingOriginal = pressing
                        },
                        perform: {}
                    )
            } else if let videoURL = selectedVideo {
                VideoPreview(
                    url: videoURL,
                    selectedFilter: selectedFilter,
                    filterIntensity: filterIntensity,
                    adjustments: adjustments
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .cornerRadius(12)
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 56))
                        .foregroundColor(.gray)
                    Text("اختر صورة أو فيديو للبدء")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.white.opacity(0.06))
        .cornerRadius(14)
    }
}

// MARK: - Video Preview (Smooth Playback + Visual Filter Overlay)
struct VideoPreview: View {
    let url: URL
    let selectedFilter: BuiltInFilter?
    let filterIntensity: Double
    let adjustments: ManualAdjustments

    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player = player {
                VideoPlayer(player: player)
                    .brightness(adjustments.brightness * 0.45)
                    .contrast(adjustments.contrast)
                    .overlay(filterTintOverlay.allowsHitTesting(false))
                    .onDisappear { player.pause() }
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .onAppear {
            let newPlayer = AVPlayer(url: url)
            self.player = newPlayer
            newPlayer.play()
        }
        .onChange(of: url) { newURL in
            player?.pause()
            let newPlayer = AVPlayer(url: newURL)
            self.player = newPlayer
            newPlayer.play()
        }
    }

    @ViewBuilder
    private var filterTintOverlay: some View {
        if let filter = selectedFilter, filterIntensity > 0.001 {
            let alpha = min(0.6, filterIntensity * 0.48)
            switch filter {
            case .a100, .f300, .f320, .v500, .v510:
                Color.orange.opacity(alpha * 0.55).blendMode(.softLight)
            case .a110, .f310:
                Color.yellow.opacity(alpha * 0.45).blendMode(.softLight)
            case .a200, .c600:
                Color.blue.opacity(alpha * 0.6).blendMode(.softLight)
            case .m400, .m410:
                Color.gray.opacity(alpha * 0.45).blendMode(.saturation)
            }
        }
    }
}

// MARK: - Photo Picker
struct PhotoPicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        config.preferredAssetRepresentationMode = .current

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: PhotoPicker
        init(_ parent: PhotoPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            guard let provider = results.first?.itemProvider,
                  provider.canLoadObject(ofClass: UIImage.self) else { return }

            provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                guard let image = object as? UIImage else { return }
                DispatchQueue.main.async {
                    self?.parent.selectedImage = image
                }
            }
        }
    }
}

// MARK: - Video Picker
struct VideoPicker: UIViewControllerRepresentable {
    @Binding var selectedVideo: URL?
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration(photoLibrary: .shared())
        config.filter = .videos
        config.selectionLimit = 1

        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        private let parent: VideoPicker
        init(_ parent: VideoPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            parent.dismiss()
            guard let provider = results.first?.itemProvider else { return }

            let movieType = UTType.movie.identifier
            if provider.hasItemConformingToTypeIdentifier(movieType) {
                provider.loadFileRepresentation(forTypeIdentifier: movieType) { url, _ in
                    guard let url = url else { return }
                    let tempURL = FileManager.default.temporaryDirectory
                        .appendingPathComponent(UUID().uuidString)
                        .appendingPathExtension(url.pathExtension.isEmpty ? "mov" : url.pathExtension)
                    do {
                        try? FileManager.default.removeItem(at: tempURL)
                        try FileManager.default.copyItem(at: url, to: tempURL)
                        DispatchQueue.main.async {
                            self.parent.selectedVideo = tempURL
                        }
                    } catch {
                        print("Error copying video: \(error.localizedDescription)")
                    }
                }
            }
        }
    }
}

// MARK: - Settings View (Cache Only)
struct SettingsView: View {
    let activeVideoURL: URL?
    @Environment(\.dismiss) private var dismiss

    @State private var cacheSizeText = "جاري الحساب..."
    @State private var showClearedAlert = false

    var body: some View {
        NavigationView {
            List {
                Section(header: Text("التخزين المؤقت")) {
                    HStack {
                        Text("حجم الكاش الحالي")
                        Spacer()
                        Text(cacheSizeText)
                            .foregroundColor(.secondary)
                    }

                    Button(role: .destructive) {
                        clearCache()
                    } label: {
                        Label("مسح الكاش", systemImage: "trash")
                    }
                }

                Section {
                    HStack {
                        Spacer()
                        Text("صُنع بحُب احمد السهلي")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                }
            }
            .navigationTitle(AWStrings.settings.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") { dismiss() }
                }
            }
            .onAppear {
                refreshCacheSize()
            }
            .alert("مسح الكاش", isPresented: $showClearedAlert) {
                Button("موافق", role: .cancel) { }
            } message: {
                Text("تم مسح الملفات المؤقتة بنجاح.")
            }
        }
        .preferredColorScheme(.dark)
    }

    private func refreshCacheSize() {
        let tempDir = FileManager.default.temporaryDirectory
        let totalBytes = (try? FileManager.default.contentsOfDirectory(
            at: tempDir,
            includingPropertiesForKeys: [.fileSizeKey]
        ))?.reduce(Int64(0)) { sum, fileURL in
            let size = (try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return sum + Int64(size)
        } ?? 0

        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        cacheSizeText = formatter.string(fromByteCount: totalBytes)
    }

    private func clearCache() {
        let tempDir = FileManager.default.temporaryDirectory
        if let files = try? FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            for file in files {
                if file == activeVideoURL { continue }
                try? FileManager.default.removeItem(at: file)
            }
        }
        refreshCacheSize()
        showClearedAlert = true
    }
}
