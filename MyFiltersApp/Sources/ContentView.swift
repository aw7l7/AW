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
    case savedSuccessfully = "تم الحفظ بنجاح"
    case cacheCleared = "تم مسح الكاش بنجاح"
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

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var selectedVideoItem: PhotosPickerItem?

    @State private var originalImage: UIImage?
    @State private var previewSourceImage: UIImage?
    @State private var displayedImage: UIImage?

    @State private var videoURL: URL?
    @State private var videoPlayer: AVPlayer?

    @State private var selectedFilter: BuiltInFilter = .a100
    @State private var filterStates: [BuiltInFilter: FilterPresetState] = [:]

    @State private var intensity: Double = BuiltInFilter.a100.defaultIntensity
    @State private var brightness: Double = BuiltInFilter.a100.defaultBrightness
    @State private var contrast: Double = BuiltInFilter.a100.defaultContrast
    @State private var sharpness: Double = BuiltInFilter.a100.defaultSharpness

    @State private var isComparing = false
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

            VStack(spacing: 10) {
                topBar
                mediaPreviewArea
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
                onClearCache: {
                    clearAppCache()
                }
            )
        }
    }

    // MARK: - Top Bar (Single Line, Clean Spacing)
    private var topBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Button {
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
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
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
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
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
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(Color.purple.opacity(0.85))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }

                Button {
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
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .background(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
                    .foregroundColor(primaryTextColor)
                    .clipShape(Capsule())
                }

                Button {
                    saveMedia()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.caption2)
                        Text(AWStrings.save.rawValue)
                            .font(.caption2.bold())
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color.green.opacity(0.88))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                }
                .disabled(originalImage == nil && videoURL == nil)
            }
        }
    }

    // MARK: - Preview Area
    private var mediaPreviewArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(surfaceFill)
                .overlay {
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(editorBorderColor.opacity(isDark ? 0.65 : 1.0), lineWidth: 1.5)
                }

            if let player = videoPlayer {
                VideoPlayer(player: player)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            } else if let imageToShow = isComparing ? originalImage : (displayedImage ?? originalImage) {
                Image(uiImage: imageToShow)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .onLongPressGesture(
                        minimumDuration: 0.08,
                        pressing: { pressing in
                            isComparing = pressing
                        },
                        perform: {}
                    )
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.largeTitle)
                        .foregroundColor(secondaryTextColor)
                    Text("اختر صورة أو فيديو للبدء")
                        .foregroundColor(secondaryTextColor)
                        .font(.subheadline)
                }
            }

            VStack {
                if videoPlayer == nil {
                    Text("اضغط مطوّلاً للمقارنة")
                        .font(.caption2.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.65))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                        .padding(.top, 8)
                }

                Spacer()

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.85))
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                        .padding(.bottom, 8)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Sliders
    private var slidersSection: some View {
        VStack(spacing: 6) {
            adjustmentRow(
                title: "الشدة",
                value: $intensity,
                range: 0.0...1.0,
                displayText: "\(Int(round(intensity * 100)))%"
            )
            adjustmentRow(
                title: "السطوع",
                value: $brightness,
                range: -0.45...0.45,
                displayText: "\(Int(round(brightness * 100)))%"
            )
            adjustmentRow(
                title: "التباين",
                value: $contrast,
                range: 0.5...1.5,
                displayText: "\(Int(round((contrast - 1.0) * 100)))%"
            )
            adjustmentRow(
                title: "الحدة",
                value: $sharpness,
                range: 0.0...1.0,
                displayText: "\(Int(round(sharpness * 100)))%"
            )
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(surfaceFill)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(editorBorderColor.opacity(isDark ? 0.55 : 0.85), lineWidth: 1.2)
        }
    }

    private func adjustmentRow(
        title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        displayText: String
    ) -> some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.caption.bold())
                .foregroundColor(primaryTextColor.opacity(0.92))
                .frame(width: 52, alignment: .leading)

            Slider(
                value: value,
                in: range,
                onEditingChanged: { editing in
                    persistCurrentState()
                    triggerRender(isDragging: editing)
                }
            )
            .tint(accentTheme.accentColor)
            .onChange(of: value.wrappedValue) { _ in
                persistCurrentState()
                triggerRender(isDragging: true)
            }

            Text(displayText)
                .font(.caption.monospacedDigit())
                .foregroundColor(primaryTextColor.opacity(0.85))
                .frame(width: 44, alignment: .trailing)
        }
    }

    // MARK: - Filter Strip
    private var filterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(BuiltInFilter.allCases) { filter in
                    let isSelected = (filter == selectedFilter)
                    Button {
                        selectFilter(filter)
                    } label: {
                        VStack(spacing: 4) {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(surfaceFill)
                                .frame(width: 62, height: 62)
                                .overlay {
                                    Text(filter.code)
                                        .font(.caption.bold())
                                        .foregroundColor(primaryTextColor)
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(isSelected ? accentTheme.accentColor : editorBorderColor.opacity(0.35), lineWidth: isSelected ? 2.2 : 1.0)
                                }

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

        let normalized = FilterProcessor.shared.normalizeOrientation(image)
        originalImage = normalized
        previewSourceImage = FilterProcessor.shared.makePreviewSource(from: normalized, maxDimension: 720)
        filterStates.removeAll()
        selectFilter(.a100)
    }

    private func loadNewVideo(_ url: URL) {
        originalImage = nil
        previewSourceImage = nil
        displayedImage = nil
        videoURL = url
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

    private func applyVideoFilter() {
        guard let url = videoURL else { return }
        let asset = AVURLAsset(url: url)
        let currentFilter = selectedFilter
        let currentIntensity = intensity
        let currentBrightness = brightness
        let currentContrast = contrast
        let currentSharpness = sharpness

        let composition = AVVideoComposition(asset: asset) { request in
            let sourceCI = request.sourceImage.clampedToExtent()
            if let cg = CIContext(options: [.useSoftwareRenderer: false]).createCGImage(sourceCI, from: request.sourceImage.extent) {
                let frameUI = UIImage(cgImage: cg)
                let filteredUI = FilterProcessor.shared.render(
                    sourceImage: frameUI,
                    filter: currentFilter,
                    intensity: currentIntensity,
                    brightness: currentBrightness,
                    contrast: currentContrast,
                    sharpness: currentSharpness
                )
                if let outCG = filteredUI.cgImage {
                    request.finish(with: CIImage(cgImage: outCG), context: nil)
                    return
                }
            }
            request.finish(with: request.sourceImage, context: nil)
        }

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
            UISaveVideoAtPathToSavedPhotosAlbum(url.path, nil, nil, nil)
            showToast(AWStrings.savedSuccessfully.rawValue)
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
                showToast(AWStrings.savedSuccessfully.rawValue)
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
        displayedImage = nil
        filterStates.removeAll()
        showToast(AWStrings.cacheCleared.rawValue)
    }

    private func showToast(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            if statusMessage == message {
                statusMessage = nil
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
    var onClearCache: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cacheClearedNotice = false

    private var isDark: Bool {
        (AppAppearanceMode(rawValue: appearanceModeRaw) ?? .dark) == .dark
    }

    private var currentAccent: Color {
        (AppAccentTheme(rawValue: accentThemeRaw) ?? .darkOrangeBorder).accentColor
    }

    var body: some View {
        NavigationStack {
            List {
                Section("شكل البرنامج") {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        Button {
                            appearanceModeRaw = mode.rawValue
                        } label: {
                            HStack {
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

                Section("إدارة التخزين") {
                    Button(role: .destructive) {
                        onClearCache()
                        cacheClearedNotice = true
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
