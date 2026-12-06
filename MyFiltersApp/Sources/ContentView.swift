import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import UIKit
import AudioToolbox
// MARK: - Strings Fallback
enum AWStrings: String {
    case save = "حفظ"
    case undo = "تراجع"
    case selectImage = "اختيار صورة"
    case selectVideo = "اختيار فيديو"
    case settings = "الإعدادات"
    case savedSuccessfully = "تم الحفظ بنجاح"
    case cacheCleared = "تم مسح الكاش بنجاح"
}

// MARK: - Video Export Quality
enum VideoExportQuality: String, CaseIterable, Identifiable {
    case originalMatch
    case high1080p
    case standard720p

    var id: String { rawValue }

    var title: String {
        switch self {
        case .originalMatch: return "نفس جودة الأصل (60fps)"
        case .high1080p: return "عالية 1080p"
        case .standard720p: return "متوسطة 720p"
        }
    }

    var preferredPreset: String {
        switch self {
        case .originalMatch: return AVAssetExportPresetHEVCHighestQuality
        case .high1080p: return AVAssetExportPreset1920x1080
        case .standard720p: return AVAssetExportPreset1280x720
        }
    }
}

// MARK: - Haptics Helper
enum AppHaptics {
    private static var isSoundEnabled: Bool {
        if UserDefaults.standard.object(forKey: "soundEffectsEnabled") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "soundEffectsEnabled")
    }

    static func tapSound() {
        guard isSoundEnabled else { return }
        AudioServicesPlaySystemSound(1104)
    }

    static func selection() {
        tapSound()
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        tapSound()
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.prepare()
        generator.impactOccurred()
    }

    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }

    static var uiSpring: Animation {
        .spring(response: 0.28, dampingFraction: 0.72, blendDuration: 0.1)
    }
}

// MARK: - Appearance & Theme Options
enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case dark
    case light

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dark: return "الداكن"
        case .light: return "الأبيض"
        }
    }
}

enum AppAccentTheme: String, CaseIterable, Identifiable {
    case darkOrangeBorder
    case darkPinkBorder
    case darkBlueBorder
    case darkEmeraldBorder
    case darkGoldBorder

    var id: String { rawValue }

    var title: String {
        switch self {
        case .darkOrangeBorder: return "داكن بحواف برتقالية"
        case .darkPinkBorder: return "داكن بحواف وردية"
        case .darkBlueBorder: return "داكن بحواف زرقاء"
        case .darkEmeraldBorder: return "داكن بحواف زمردية"
        case .darkGoldBorder: return "داكن بحواف ذهبية"
        }
    }

    var accentColor: Color {
        switch self {
        case .darkOrangeBorder: return .orange
        case .darkPinkBorder: return Color(red: 1.0, green: 0.35, blue: 0.65)
        case .darkBlueBorder: return Color(red: 0.20, green: 0.55, blue: 1.0)
        case .darkEmeraldBorder: return Color(red: 0.16, green: 0.78, blue: 0.52)
        case .darkGoldBorder: return Color(red: 0.95, green: 0.76, blue: 0.18)
        }
    }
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

    var code: String {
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

    var arabicName: String {
        switch self {
        case .a100: return "أصلي ناعم"
        case .a110: return "صفاء طبيعي"
        case .a200: return "وضوح متوازن"
        case .f300: return "فيلم كلاسيك"
        case .f310: return "فيلم دافئ"
        case .f320: return "فيلم بارد"
        case .m400: return "أبيض وأسود"
        case .m410: return "مونو حاد"
        case .v500: return "ريترو قديم"
        case .v510: return "حنين دافئ"
        case .c600: return "أكشن سينمائي"
        }
    }

    var defaultIntensity: Double {
        switch self {
        case .a100, .a110, .a200: return 0.75
        case .f300, .f310, .f320: return 0.85
        case .m400, .m410: return 0.90
        case .v500, .v510: return 0.80
        case .c600: return 0.85
        }
    }

    var defaultBrightness: Double {
        switch self {
        case .a110: return 0.04
        case .v510: return 0.03
        case .m410: return -0.02
        default: return 0.0
        }
    }

    var defaultContrast: Double {
        switch self {
        case .m410: return 1.18
        case .c600: return 1.15
        case .v500: return 0.96
        default: return 1.0
        }
    }

    var defaultSharpness: Double {
        switch self {
        case .a200, .m410, .c600: return 0.20
        default: return 0.0
        }
    }
}

struct FilterPresetState: Equatable {
    var intensity: Double
    var brightness: Double
    var contrast: Double
    var sharpness: Double
}

// MARK: - Fast Non-Accumulating Filter Engine
final class FilterProcessor {
    static let shared = FilterProcessor()
    private let context = CIContext(options: [.useSoftwareRenderer: false, .cacheIntermediates: true])

    private init() {}

    func makePreviewSource(from original: UIImage, maxDimension: CGFloat = 720) -> UIImage {
        let size = original.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension, maxSide > 0 else {
            return normalizeOrientation(original)
        }

        let scale = maxDimension / maxSide
        let targetSize = CGSize(width: floor(size.width * scale), height: floor(size.height * scale))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        let normalized = normalizeOrientation(original)
        return renderer.image { _ in
            normalized.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }

    func render(
        sourceImage: UIImage,
        filter: BuiltInFilter,
        intensity: Double,
        brightness: Double,
        contrast: Double,
        sharpness: Double
    ) -> UIImage {
        let normalizedSource = normalizeOrientation(sourceImage)
        guard let cgImage = normalizedSource.cgImage else { return normalizedSource }

        let baseCI = CIImage(cgImage: cgImage)
        let extent = baseCI.extent

        let filteredCI = applyBaseFilter(filter, to: baseCI, intensity: intensity)

        let colorControls = CIFilter.colorControls()
        colorControls.inputImage = filteredCI
        colorControls.brightness = Float(brightness)
        colorControls.contrast = Float(contrast)
        colorControls.saturation = (filter == .m400 || filter == .m410) ? 0.0 : 1.0

        var currentCI = colorControls.outputImage ?? filteredCI

        if sharpness > 0.002 {
            let sharpen = CIFilter.sharpenLuminance()
            sharpen.inputImage = currentCI
            sharpen.sharpness = Float(sharpness * 1.0)
            if let sharpened = sharpen.outputImage {
                currentCI = sharpened
            }
        }

        guard let outputCG = context.createCGImage(currentCI.cropped(to: extent), from: extent) else {
            return normalizedSource
        }

        return UIImage(cgImage: outputCG, scale: 1.0, orientation: .up)
    }

    private func applyBaseFilter(_ filter: BuiltInFilter, to image: CIImage, intensity: Double) -> CIImage {
        let clampedIntensity = max(0.0, min(1.0, intensity))
        var styled = image

        switch filter {
        case .a100:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.saturation = 1.04
            cc.contrast = 1.02
            styled = cc.outputImage ?? styled

        case .a110:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.brightness = 0.02
            cc.contrast = 1.05
            cc.saturation = 1.10
            styled = cc.outputImage ?? styled

        case .a200:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.contrast = 1.12
            cc.saturation = 1.06
            styled = cc.outputImage ?? styled

        case .f300:
            if let f = CIFilter(name: "CIPhotoEffectChrome") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }

        case .f310:
            if let f = CIFilter(name: "CIPhotoEffectProcess") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = styled
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 5000, y: 15)
            styled = temp.outputImage ?? styled

        case .f320:
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = styled
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 8200, y: -12)
            styled = temp.outputImage ?? styled

        case .m400:
            if let f = CIFilter(name: "CIPhotoEffectMono") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }

        case .m410:
            if let f = CIFilter(name: "CIPhotoEffectNoir") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }

        case .v500:
            if let f = CIFilter(name: "CISepiaTone") {
                f.setValue(styled, forKey: kCIInputImageKey)
                f.setValue(0.65, forKey: kCIInputIntensityKey)
                styled = f.outputImage ?? styled
            }

        case .v510:
            if let f = CIFilter(name: "CIPhotoEffectFade") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = styled
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 5200, y: 18)
            styled = temp.outputImage ?? styled

        case .c600:
            if let f = CIFilter(name: "CIPhotoEffectTransfer") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.contrast = 1.15
            cc.saturation = 1.15
            styled = cc.outputImage ?? styled
        }

        if clampedIntensity < 0.999 {
            let blend = CIFilter.sourceOverCompositing()
            if let alphaFilter = CIFilter(name: "CIColorMatrix") {
                alphaFilter.setValue(styled, forKey: kCIInputImageKey)
                alphaFilter.setValue(CIVector(x: 0, y: 0, z: 0, w: clampedIntensity), forKey: "inputAVector")
                styled = alphaFilter.outputImage ?? styled
            }
            blend.inputImage = styled
            blend.backgroundImage = image
            styled = blend.outputImage ?? styled
        }

        return styled
    }

    func normalizeOrientation(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}

// MARK: - Main View
struct ContentView: View {
    @AppStorage("appAppearanceMode") private var appearanceModeRaw: String = AppAppearanceMode.dark.rawValue
    @AppStorage("appAccentTheme") private var accentThemeRaw: String = AppAccentTheme.darkOrangeBorder.rawValue
    @AppStorage("videoExportQuality") private var videoExportQualityRaw: String = VideoExportQuality.originalMatch.rawValue

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedVideoItem: PhotosPickerItem?

    @State private var originalImage: UIImage?
    @State private var previewSourceImage: UIImage?
    @State private var thumbSourceImage: UIImage?
    @State private var displayedImage: UIImage?
    @State private var filterThumbnails: [BuiltInFilter: UIImage] = [:]

    @State private var videoURL: URL?
    @State private var videoPlayer: AVPlayer?
    @State private var sourceFPS: Int = 30
    @State private var sourceResolutionText: String = ""

    @State private var selectedFilter: BuiltInFilter = .a100
    @State private var filterStates: [BuiltInFilter: FilterPresetState] = [:]

    @State private var intensity: Double = BuiltInFilter.a100.defaultIntensity
    @State private var brightness: Double = BuiltInFilter.a100.defaultBrightness
    @State private var contrast: Double = BuiltInFilter.a100.defaultContrast
    @State private var sharpness: Double = BuiltInFilter.a100.defaultSharpness

    @State private var isComparing = false
    @State private var splitCompareEnabled = false
    @State private var splitFraction: CGFloat = 0.5
    @State private var isExportingVideo = false

    @State private var statusMessage: String?
    @State private var showSettings = false

    private let renderQueue = DispatchQueue(label: "com.myfiltersapp.aw.fastrender", qos: .userInteractive)
    @State private var renderGeneration: Int = 0

    private var appearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: appearanceModeRaw) ?? .dark
    }

    private var accentTheme: AppAccentTheme {
        AppAccentTheme(rawValue: accentThemeRaw) ?? .darkOrangeBorder
    }

    private var videoExportQuality: VideoExportQuality {
        VideoExportQuality(rawValue: videoExportQualityRaw) ?? .originalMatch
    }

    private var isDark: Bool {
        appearanceMode == .dark
    }

    private var screenBackground: Color {
        isDark ? Color.black : Color(white: 0.95)
    }

    private var surfaceFill: Color {
        isDark ? Color.white.opacity(0.06) : Color.white
    }

    private var primaryTextColor: Color {
        isDark ? .white : .black
    }

    private var secondaryTextColor: Color {
        isDark ? Color.white.opacity(0.65) : Color.black.opacity(0.6)
    }

    private var editorBorderColor: Color {
        isDark ? accentTheme.accentColor : Color.black.opacity(0.14)
    }

    var body: some View {
        ZStack {
            screenBackground.ignoresSafeArea()

            VStack(spacing: 8) {
                topBar
                mediaPreviewArea
                activeFilterHeader
                slidersSection
                filterStrip
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .onChange(of: selectedPhotoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let uiImage = UIImage(data: data) {
                    await MainActor.run {
                        loadNewImage(uiImage)
                    }
                }
            }
        }
        .onChange(of: selectedVideoItem) { newItem in
            guard let newItem else { return }
            Task {
                if let movie = try? await newItem.loadTransferable(type: VideoTransferable.self) {
                    await MainActor.run {
                        loadNewVideo(movie.url)
                    }
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(
                appearanceModeRaw: $appearanceModeRaw,
                accentThemeRaw: $accentThemeRaw,
                videoExportQualityRaw: $videoExportQualityRaw,
                onClearCache: {
                    clearAppCache()
                }
            )
            .presentationDetents([.medium, .large])
        }
    }

    // MARK: - Top Bar
    private var topBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 5) {
                Button {
                    AppHaptics.impact(.light)
                    showSettings = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "gearshape")
                            .font(.caption2)
                        Text(AWStrings.settings.rawValue)
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
                    .foregroundColor(primaryTextColor)
                    .clipShape(Capsule())
                }

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    HStack(spacing: 4) {
                        Image(systemName: "photo")
                            .font(.caption2)
                        Text(AWStrings.selectImage.rawValue)
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }

                PhotosPicker(selection: $selectedVideoItem, matching: .videos) {
                    HStack(spacing: 4) {
                        Image(systemName: "video")
                            .font(.caption2)
                        Text(AWStrings.selectVideo.rawValue)
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(Color.purple.opacity(0.88))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }

                Button {
                    AppHaptics.impact(.light)
                    resetCurrentFilterToDefault()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.caption2)
                        Text(AWStrings.undo.rawValue)
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 6)
                    .background(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
                    .foregroundColor(primaryTextColor)
                    .clipShape(Capsule())
                }

                Button {
                    saveMedia()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isExportingVideo ? "hourglass" : "square.and.arrow.down")
                            .font(.caption2)
                        Text(isExportingVideo ? "جاري الحفظ..." : AWStrings.save.rawValue)
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.green.opacity(0.9))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }
                .disabled(isExportingVideo || (originalImage == nil && videoURL == nil))
            }
        }
    }

    // MARK: - Preview Area with Smooth Split Drag & Hold Comparison
    private var mediaPreviewArea: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(surfaceFill)
                    .shadow(color: editorBorderColor.opacity(isDark ? 0.22 : 0.08), radius: 10, x: 0, y: 4)
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(editorBorderColor.opacity(isDark ? 0.72 : 1.0), lineWidth: 1.5)
                    }

                if let player = videoPlayer {
                    VideoPlayer(player: player)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                } else if let edited = displayedImage ?? originalImage {
                    let base = originalImage ?? edited
                    let containerSize = geo.size
                    let fittedRect = aspectFitRect(imageSize: edited.size, in: containerSize)
                    let dividerX = fittedRect.minX + (fittedRect.width * splitFraction)

                    ZStack {
                        Image(uiImage: isComparing ? base : edited)
                            .resizable()
                            .scaledToFit()
                            .frame(width: containerSize.width, height: containerSize.height)
                            .clipShape(RoundedRectangle(cornerRadius: 14))

                        if splitCompareEnabled && !isComparing {
                            Image(uiImage: base)
                                .resizable()
                                .scaledToFit()
                                .frame(width: containerSize.width, height: containerSize.height)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .mask(alignment: .leading) {
                                    Rectangle()
                                        .frame(
                                            width: max(0, dividerX),
                                            height: containerSize.height
                                        )
                                }

                            ZStack {
                                Rectangle()
                                    .fill(Color.white)
                                    .frame(width: 2.5, height: fittedRect.height)
                                    .shadow(color: .black.opacity(0.45), radius: 2)

                                Circle()
                                    .fill(accentTheme.accentColor)
                                    .frame(width: 34, height: 34)
                                    .overlay {
                                        Circle()
                                            .stroke(Color.white, lineWidth: 1.5)
                                    }
                                    .overlay {
                                        Image(systemName: "arrow.left.and.right")
                                            .font(.caption.bold())
                                            .foregroundColor(.white)
                                    }
                                    .shadow(color: .black.opacity(0.4), radius: 4)
                            }
                            .position(x: dividerX, y: fittedRect.midY)
                            .contentShape(Rectangle().size(width: 64, height: fittedRect.height))
                            .gesture(
                                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                                    .onChanged { value in
                                        let clampedX = min(fittedRect.maxX, max(fittedRect.minX, value.location.x))
                                        let width = max(1, fittedRect.width)
                                        splitFraction = min(0.95, max(0.05, (clampedX - fittedRect.minX) / width))
                                    }
                            )
                        }
                    }
                    .simultaneousGesture(
                        LongPressGesture(minimumDuration: 0.25)
                            .onEnded { _ in
                                if !splitCompareEnabled {
                                    AppHaptics.selection()
                                    withAnimation(.easeInOut(duration: 0.12)) {
                                        isComparing.toggle()
                                    }
                                }
                            }
                    )
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.title2)
                            .foregroundColor(secondaryTextColor)
                        Text("اختر صورة أو فيديو للبدء")
                            .foregroundColor(secondaryTextColor)
                            .font(.caption.bold())
                    }
                }

                VStack {
                    if videoPlayer == nil && originalImage != nil {
                        HStack(spacing: 8) {
                            if !splitCompareEnabled {
                                Button {
                                    AppHaptics.selection()
                                    isComparing.toggle()
                                } label: {
                                    Text(isComparing ? "عرض المعدّل" : "مقارنة سريعة")
                                        .font(.caption2.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(isComparing ? accentTheme.accentColor : Color.black.opacity(0.72))
                                        .foregroundColor(.white)
                                        .clipShape(Capsule())
                                }
                            }

                            Button {
                                AppHaptics.selection()
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    splitCompareEnabled.toggle()
                                    isComparing = false
                                    splitFraction = 0.5
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "slider.horizontal.below.rectangle")
                                    Text(splitCompareEnabled ? "إخفاء الفاصل" : "مقارنة بالفاصل")
                                }
                                .font(.caption2.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(splitCompareEnabled ? accentTheme.accentColor : Color.black.opacity(0.72))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                            }
                        }
                        .padding(.top, 8)
                    }

                    Spacer()

                    if let statusMessage {
                        Text(statusMessage)
                            .font(.caption.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.black.opacity(0.86))
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .padding(.bottom, 8)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 190, maxHeight: .infinity)
    }

    private func aspectFitRect(imageSize: CGSize, in containerSize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0,
              containerSize.width > 0, containerSize.height > 0 else {
            return CGRect(origin: .zero, size: containerSize)
        }
        let scale = min(containerSize.width / imageSize.width, containerSize.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        let x = (containerSize.width - width) / 2
        let y = (containerSize.height - height) / 2
        return CGRect(x: x, y: y, width: width, height: height)
    }

    // MARK: - Active Filter & Video Quality Badge
    private var activeFilterHeader: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(accentTheme.accentColor)
                    .frame(width: 8, height: 8)
                Text(selectedFilter.code)
                    .font(.caption.bold())
                    .foregroundColor(accentTheme.accentColor)
                Text("•")
                    .foregroundColor(secondaryTextColor)
                Text(selectedFilter.arabicName)
                    .font(.caption.bold())
                    .foregroundColor(primaryTextColor)
            }

            Spacer()

            if videoURL != nil {
                Text("\(sourceFPS) fps • \(videoExportQuality.title)")
                    .font(.caption2.bold())
                    .foregroundColor(secondaryTextColor)
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Sliders with Center Markers
    private var slidersSection: some View {
        VStack(spacing: 5) {
            adjustmentRow(
                title: "الشدة",
                value: $intensity,
                range: 0.0...1.0,
                centerValue: nil,
                displayText: "\(Int(round(intensity * 100)))%"
            )
            adjustmentRow(
                title: "السطوع",
                value: $brightness,
                range: -0.45...0.45,
                centerValue: 0.0,
                displayText: "\(Int(round(brightness * 100)))%"
            )
            adjustmentRow(
                title: "التباين",
                value: $contrast,
                range: 0.5...1.5,
                centerValue: 1.0,
                displayText: "\(Int(round((contrast - 1.0) * 100)))%"
            )
            adjustmentRow(
                title: "الحدة",
                value: $sharpness,
                range: 0.0...1.0,
                centerValue: nil,
                displayText: "\(Int(round(sharpness * 100)))%"
            )
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(surfaceFill)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(editorBorderColor.opacity(isDark ? 0.55 : 0.85), lineWidth: 1.2)
        }
    }

    private func adjustmentRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        centerValue: Double?,
        displayText: String
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.caption.bold())
                .foregroundColor(primaryTextColor.opacity(0.92))
                .frame(width: 52, alignment: .leading)

            ZStack {
                if let center = centerValue {
                    let span = max(0.0001, range.upperBound - range.lowerBound)
                    let pos = CGFloat((center - range.lowerBound) / span)
                    GeometryReader { g in
                        Rectangle()
                            .fill(primaryTextColor.opacity(0.35))
                            .frame(width: 2, height: 10)
                            .position(x: g.size.width * pos, y: g.size.height / 2)
                    }
                    .frame(height: 16)
                    .allowsHitTesting(false)
                }

                Slider(
                    value: value,
                    in: range,
                    onEditingChanged: { editing in
                        persistCurrentState()
                        triggerRender(isDragging: editing)
                    }
                )
                .tint(accentTheme.accentColor)
                .onChange(of: value.wrappedValue) { newVal in
                    if let center = centerValue, abs(newVal - center) < 0.015 {
                        AppHaptics.selection()
                    }
                    persistCurrentState()
                    triggerRender(isDragging: true)
                }
            }

            Text(displayText)
                .font(.caption.monospacedDigit())
                .foregroundColor(primaryTextColor.opacity(0.88))
                .frame(width: 44, alignment: .trailing)
        }
    }

    // MARK: - Filter Strip with Live Thumbnails
    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(BuiltInFilter.allCases) { filter in
                    let isSelected = (filter == selectedFilter)
                    Button {
                        AppHaptics.selection()
                        selectFilter(filter)
                    } label: {
                        VStack(spacing: 4) {
                            ZStack {
                                if let thumb = filterThumbnails[filter] {
                                    Image(uiImage: thumb)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipped()
                                } else {
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(surfaceFill)
                                        .frame(width: 64, height: 64)
                                        .overlay {
                                            Text(filter.code)
                                                .font(.caption.bold())
                                                .foregroundColor(primaryTextColor)
                                        }
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay {
                                RoundedRectangle(cornerRadius: 10)
                                    .stroke(
                                        isSelected ? accentTheme.accentColor : editorBorderColor.opacity(0.35),
                                        lineWidth: isSelected ? 2.4 : 1.0
                                    )
                            }
                            .scaleEffect(isSelected ? 1.04 : 1.0)
                            .animation(.spring(response: 0.25, dampingFraction: 0.78), value: isSelected)

                            Text(filter.code)
                                .font(.caption2.bold())
                                .foregroundColor(isSelected ? accentTheme.accentColor : primaryTextColor)

                            Text(filter.arabicName)
                                .font(.system(size: 10))
                                .foregroundColor(secondaryTextColor)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
        }
    }

    // MARK: - Actions & Rendering
    private func loadNewImage(_ image: UIImage) {
        videoURL = nil
        videoPlayer?.pause()
        videoPlayer = nil
        sourceResolutionText = ""

        let normalized = FilterProcessor.shared.normalizeOrientation(image)
        originalImage = normalized
        previewSourceImage = FilterProcessor.shared.makePreviewSource(from: normalized, maxDimension: 720)
        thumbSourceImage = FilterProcessor.shared.makePreviewSource(from: normalized, maxDimension: 140)
        filterStates.removeAll()
        generateFilterThumbnails()
        selectFilter(.a100)
    }

    private func generateFilterThumbnails() {
        guard let source = thumbSourceImage else { return }
        filterThumbnails.removeAll()

        renderQueue.async {
            for filter in BuiltInFilter.allCases {
                let thumb = FilterProcessor.shared.render(
                    sourceImage: source,
                    filter: filter,
                    intensity: filter.defaultIntensity,
                    brightness: filter.defaultBrightness,
                    contrast: filter.defaultContrast,
                    sharpness: 0.0
                )
                DispatchQueue.main.async {
                    self.filterThumbnails[filter] = thumb
                }
            }
        }
    }

    private func loadNewVideo(_ url: URL) {
        originalImage = nil
        previewSourceImage = nil
        thumbSourceImage = nil
        displayedImage = nil
        filterThumbnails.removeAll()
        videoURL = url

        let asset = AVURLAsset(url: url)
        if let track = asset.tracks(withMediaType: .video).first {
            let fps = Int(round(track.nominalFrameRate))
            sourceFPS = max(24, fps)
            let transformed = track.naturalSize.applying(track.preferredTransform)
            let w = Int(abs(transformed.width))
            let h = Int(abs(transformed.height))
            sourceResolutionText = "\(w)x\(h)"
        } else {
            sourceFPS = 30
            sourceResolutionText = ""
        }

        let player = AVPlayer(url: url)
        videoPlayer = player
        player.play()
        applyVideoFilter()
    }

    private func selectFilter(_ filter: BuiltInFilter) {
        selectedFilter = filter
        let state = filterStates[filter] ?? FilterPresetState(
            intensity: filter.defaultIntensity,
            brightness: filter.defaultBrightness,
            contrast: filter.defaultContrast,
            sharpness: filter.defaultSharpness
        )
        intensity = state.intensity
        brightness = state.brightness
        contrast = state.contrast
        sharpness = state.sharpness

        if videoURL != nil {
            applyVideoFilter()
        } else {
            triggerRender(isDragging: false)
        }
    }

    private func resetCurrentFilterToDefault() {
        let defaultState = FilterPresetState(
            intensity: selectedFilter.defaultIntensity,
            brightness: selectedFilter.defaultBrightness,
            contrast: selectedFilter.defaultContrast,
            sharpness: selectedFilter.defaultSharpness
        )
        filterStates[selectedFilter] = defaultState
        intensity = defaultState.intensity
        brightness = defaultState.brightness
        contrast = defaultState.contrast
        sharpness = defaultState.sharpness

        if videoURL != nil {
            applyVideoFilter()
        } else {
            triggerRender(isDragging: false)
        }
    }

    private func persistCurrentState() {
        filterStates[selectedFilter] = FilterPresetState(
            intensity: intensity,
            brightness: brightness,
            contrast: contrast,
            sharpness: sharpness
        )
    }

    private func triggerRender(isDragging: Bool) {
        if videoURL != nil {
            applyVideoFilter()
            return
        }

        guard let fullSource = originalImage else { return }
        let source = isDragging ? (previewSourceImage ?? fullSource) : fullSource

        renderGeneration += 1
        let currentGen = renderGeneration
        let currentFilter = selectedFilter
        let currentIntensity = intensity
        let currentBrightness = brightness
        let currentContrast = contrast
        let currentSharpness = sharpness

        renderQueue.async {
            let rendered = FilterProcessor.shared.render(
                sourceImage: source,
                filter: currentFilter,
                intensity: currentIntensity,
                brightness: currentBrightness,
                contrast: currentContrast,
                sharpness: currentSharpness
            )
            DispatchQueue.main.async {
                guard currentGen == self.renderGeneration else { return }
                self.displayedImage = rendered
            }
        }
    }

    private func makeFilteredVideoComposition(
        asset: AVAsset,
        filter: BuiltInFilter,
        intensity: Double,
        brightness: Double,
        contrast: Double,
        sharpness: Double,
        targetFPS: Int
    ) -> AVVideoComposition {
        let composition = AVMutableVideoComposition(asset: asset) { request in
            let sourceCI = request.sourceImage.clampedToExtent()
            if let cg = CIContext(options: [.useSoftwareRenderer: false]).createCGImage(sourceCI, from: request.sourceImage.extent) {
                let frameUI = UIImage(cgImage: cg)
                let filteredUI = FilterProcessor.shared.render(
                    sourceImage: frameUI,
                    filter: filter,
                    intensity: intensity,
                    brightness: brightness,
                    contrast: contrast,
                    sharpness: sharpness
                )
                if let outCG = filteredUI.cgImage {
                    request.finish(with: CIImage(cgImage: outCG), context: nil)
                    return
                }
            }
            request.finish(with: request.sourceImage, context: nil)
        }

        if let videoTrack = asset.tracks(withMediaType: .video).first {
            let transformedSize = videoTrack.naturalSize.applying(videoTrack.preferredTransform)
            let width = max(1, abs(transformedSize.width))
            let height = max(1, abs(transformedSize.height))
            composition.renderSize = CGSize(width: width, height: height)
        }

        let effectiveFPS = max(24, targetFPS)
        composition.frameDuration = CMTime(value: 1, timescale: CMTimeScale(effectiveFPS))
        return composition
    }

    private func applyVideoFilter() {
        guard let url = videoURL else { return }
        let asset = AVURLAsset(url: url)
        let composition = makeFilteredVideoComposition(
            asset: asset,
            filter: selectedFilter,
            intensity: intensity,
            brightness: brightness,
            contrast: contrast,
            sharpness: sharpness,
            targetFPS: sourceFPS
        )

        let item = AVPlayerItem(asset: asset)
        item.videoComposition = composition
        if let player = videoPlayer {
            player.replaceCurrentItem(with: item)
            player.play()
        } else {
            let player = AVPlayer(playerItem: item)
            videoPlayer = player
            player.play()
        }
    }

    private func saveMedia() {
        if let url = videoURL {
            exportAndSaveVideo(sourceURL: url, quality: videoExportQuality)
            return
        }

        guard let originalImage else { return }
        let currentFilter = selectedFilter
        let currentIntensity = intensity
        let currentBrightness = brightness
        let currentContrast = contrast
        let currentSharpness = sharpness

        renderQueue.async {
            let finalImage = FilterProcessor.shared.render(
                sourceImage: originalImage,
                filter: currentFilter,
                intensity: currentIntensity,
                brightness: currentBrightness,
                contrast: currentContrast,
                sharpness: currentSharpness
            )
            DispatchQueue.main.async {
                UIImageWriteToSavedPhotosAlbum(finalImage, nil, nil, nil)
                AppHaptics.success()
                showToast(AWStrings.savedSuccessfully.rawValue)
            }
        }
    }

    private func exportAndSaveVideo(sourceURL: URL, quality: VideoExportQuality) {
        isExportingVideo = true
        let asset = AVURLAsset(url: sourceURL)
        let resolvedFPS: Int
        if quality == .originalMatch {
            resolvedFPS = (sourceFPS >= 45) ? 60 : sourceFPS
        } else {
            resolvedFPS = min(sourceFPS, 30)
        }

        let composition = makeFilteredVideoComposition(
            asset: asset,
            filter: selectedFilter,
            intensity: intensity,
            brightness: brightness,
            contrast: contrast,
            sharpness: sharpness,
            targetFPS: resolvedFPS
        )

        let compatiblePresets = AVAssetExportSession.exportPresets(compatibleWith: asset)
        let chosenPreset: String
        if compatiblePresets.contains(quality.preferredPreset) {
            chosenPreset = quality.preferredPreset
        } else if compatiblePresets.contains(AVAssetExportPresetHighestQuality) {
            chosenPreset = AVAssetExportPresetHighestQuality
        } else {
            chosenPreset = AVAssetExportPresetPassthrough
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("AW_Export_\(UUID().uuidString).mp4")

        guard let exporter = AVAssetExportSession(asset: asset, presetName: chosenPreset) else {
            UISaveVideoAtPathToSavedPhotosAlbum(sourceURL.path, nil, nil, nil)
            isExportingVideo = false
            AppHaptics.success()
            showToast(AWStrings.savedSuccessfully.rawValue)
            return
        }

        exporter.outputURL = outputURL
        exporter.outputFileType = .mp4
        exporter.videoComposition = (chosenPreset == AVAssetExportPresetPassthrough) ? nil : composition
        exporter.shouldOptimizeForNetworkUse = true

        exporter.exportAsynchronously {
            DispatchQueue.main.async {
                self.isExportingVideo = false
                if exporter.status == .completed {
                    UISaveVideoAtPathToSavedPhotosAlbum(outputURL.path, nil, nil, nil)
                    AppHaptics.success()
                    self.showToast(AWStrings.savedSuccessfully.rawValue)
                } else {
                    UISaveVideoAtPathToSavedPhotosAlbum(sourceURL.path, nil, nil, nil)
                    AppHaptics.success()
                    self.showToast(AWStrings.savedSuccessfully.rawValue)
                }
            }
        }
    }

    private func clearAppCache() {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory
        if let contents = try? fm.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil) {
            for itemURL in contents {
                try? fm.removeItem(at: itemURL)
            }
        }

        if let cachesDir = fm.urls(for: .cachesDirectory, in: .userDomainMask).first,
           let cacheItems = try? fm.contentsOfDirectory(at: cachesDir, includingPropertiesForKeys: nil) {
            for itemURL in cacheItems {
                try? fm.removeItem(at: itemURL)
            }
        }

        videoPlayer?.pause()
        videoPlayer = nil
        videoURL = nil
        originalImage = nil
        previewSourceImage = nil
        thumbSourceImage = nil
        displayedImage = nil
        filterThumbnails.removeAll()
        filterStates.removeAll()
        AppHaptics.success()
        showToast(AWStrings.cacheCleared.rawValue)
    }

    private func showToast(_ message: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            statusMessage = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if statusMessage == message {
                withAnimation(.easeInOut(duration: 0.2)) {
                    statusMessage = nil
                }
            }
        }
    }
}
// MARK: - Video Transferable Helper
struct VideoTransferable: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension.isEmpty ? "mp4" : received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: tempURL)
            return Self(url: tempURL)
        }
    }
}

// MARK: - Settings Sheet
struct SettingsView: View {
    @Binding var appearanceModeRaw: String
    @Binding var accentThemeRaw: String
    @Binding var videoExportQualityRaw: String
    var onClearCache: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cacheClearedNotice = false
    @AppStorage("soundEffectsEnabled") private var soundEffectsEnabled: Bool = true

    private var isDark: Bool {
        (AppAppearanceMode(rawValue: appearanceModeRaw) ?? .dark) == .dark
    }

    private var currentAccent: Color {
        (AppAccentTheme(rawValue: accentThemeRaw) ?? .darkOrangeBorder).accentColor
    }

    var body: some View {
        NavigationStack {
            List {
                Section("معاينة الثيم الحالي") {
                    VStack(spacing: 10) {
                        HStack {
                            Text("حواف التعديلات والمؤشرات")
                                .font(.caption.bold())
                            Spacer()
                            Text("نشط")
                                .font(.caption2.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(currentAccent.opacity(0.2))
                                .foregroundColor(currentAccent)
                                .clipShape(Capsule())
                        }

                        Capsule()
                            .fill(currentAccent)
                            .frame(height: 6)
                    }
                    .padding(10)
                    .background(isDark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(currentAccent, lineWidth: 1.5)
                    }
                }

                Section("شكل البرنامج") {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        Button {
                            AppHaptics.selection()
                            appearanceModeRaw = mode.rawValue
                        } label: {
                            HStack {
                                Image(systemName: mode == .dark ? "moon.fill" : "sun.max.fill")
                                    .foregroundColor(currentAccent)
                                Text(mode.title)
                                    .foregroundColor(.primary)
                                Spacer()
                                if appearanceModeRaw == mode.rawValue {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(currentAccent)
                                }
                            }
                        }
                    }
                }

                Section("ألوان وثيمات التعديلات") {
                    ForEach(AppAccentTheme.allCases) { theme in
                        Button {
                            AppHaptics.selection()
                            accentThemeRaw = theme.rawValue
                        } label: {
                            HStack(spacing: 10) {
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.black.opacity(0.85))
                                    .frame(width: 28, height: 28)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(theme.accentColor, lineWidth: 2.2)
                                    }

                                Text(theme.title)
                                    .foregroundColor(.primary)

                                Spacer()

                                if accentThemeRaw == theme.rawValue {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(theme.accentColor)
                                }
                            }
                        }
                    }
                }

                Section("جودة حفظ الفيديو") {
                    ForEach(VideoExportQuality.allCases) { quality in
                        Button {
                            AppHaptics.selection()
                            withAnimation(AppHaptics.uiSpring) {
                                videoExportQualityRaw = quality.rawValue
                            }
                        } label: {
                            HStack {
                                Image(systemName: "film.stack")
                                    .foregroundColor(currentAccent)
                                Text(quality.title)
                                    .foregroundColor(.primary)
                                Spacer()
                                if videoExportQualityRaw == quality.rawValue {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(currentAccent)
                                }
                            }
                        }
                    }
                }

                Section("الصوت") {
                    Toggle("أصوات النقرات", isOn: $soundEffectsEnabled)
                        .tint(currentAccent)
                }

                Section("إدارة التخزين") {
                    Button(role: .destructive) {
                        onClearCache()
                        withAnimation(AppHaptics.uiSpring) {
                            cacheClearedNotice = true
                        }
                    } label: {
                        HStack {
                            Image(systemName: "trash.fill")
                            Text("مسح الكاش")
                                .font(.body.bold())
                            Spacer()
                            if cacheClearedNotice {
                                Text("تم")
                                    .font(.caption.bold())
                            }
                        }
                        .foregroundColor(.red)
                    }
                }

                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("صُنع بحب احمد السهلي")
                            .font(.headline.bold())
                            .foregroundColor(.yellow)

                        Text("رقم الإصدار 717")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .preferredColorScheme(isDark ? .dark : .light)
            .navigationTitle(AWStrings.settings.rawValue)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") {
                        dismiss()
                    }
                }
            }
        }
    }
}
