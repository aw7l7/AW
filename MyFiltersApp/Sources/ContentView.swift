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
    case comparison = "مقارنة"
    case beforeAfter = "قبل وبعد"
    case sideBySide = "جنباً إلى جنب"
    case cancel = "إلغاء"
    case chooseComparisonMode = "اختر وضع المقارنة"
    case savedSuccessfully = "تم الحفظ بنجاح"
    case errorSaving = "حدث خطأ أثناء الحفظ"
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
        case .a110: return 0.05
        case .v510: return 0.04
        case .m410: return -0.03
        default: return 0.0
        }
    }

    var defaultContrast: Double {
        switch self {
        case .m410: return 1.20
        case .c600: return 1.15
        case .v500: return 0.95
        default: return 1.0
        }
    }

    var defaultSharpness: Double {
        switch self {
        case .a200, .m410, .c600: return 0.25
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
    private let context = CIContext(options: [.useSoftwareRenderer: false])

    private init() {}

    func makePreviewSource(from original: UIImage, maxDimension: CGFloat = 960) -> UIImage {
        let size = original.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension, maxSide > 0 else { return original }

        let scale = maxDimension / maxSide
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            original.draw(in: CGRect(origin: .zero, size: targetSize))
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

        // 1. تطبيق الفلتر المختار على الصورة الأصلية فقط (بدون تراكم فلاتر سابقة)
        let filteredCI = applyBaseFilter(filter, to: baseCI, intensity: intensity)

        // 2. تطبيق السطوع والتباين
        let colorControls = CIFilter.colorControls()
        colorControls.inputImage = filteredCI
        colorControls.brightness = Float(brightness)
        colorControls.contrast = Float(contrast)
        colorControls.saturation = (filter == .m400 || filter == .m410) ? 0.0 : 1.0

        var currentCI = colorControls.outputImage ?? filteredCI

        // 3. تطبيق الحدة بشكل خفيف وسريع
        if abs(sharpness) > 0.001 {
            let sharpen = CIFilter.sharpenLuminance()
            sharpen.inputImage = currentCI
            sharpen.sharpness = Float(max(0.0, sharpness * 1.2))
            if let sharpened = sharpen.outputImage {
                currentCI = sharpened
            }
        }

        let extent = baseCI.extent
        guard let outputCG = context.createCGImage(currentCI.cropped(to: extent), from: extent) else {
            return normalizedSource
        }

        return UIImage(cgImage: outputCG, scale: normalizedSource.scale, orientation: .up)
    }

    private func applyBaseFilter(_ filter: BuiltInFilter, to image: CIImage, intensity: Double) -> CIImage {
        let clampedIntensity = max(0.0, min(1.0, intensity))
        var styled = image

        switch filter {
        case .a100:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.saturation = 1.05
            cc.contrast = 1.03
            styled = cc.outputImage ?? styled

        case .a110:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.brightness = 0.03
            cc.contrast = 1.05
            cc.saturation = 1.08
            styled = cc.outputImage ?? styled

        case .a200:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.contrast = 1.10
            cc.saturation = 1.04
            styled = cc.outputImage ?? styled

        case .f300:
            if let f = CIFilter(name: "CIPhotoEffectChrome") {
                f.setValue(styled, forKey: kCIInputImageKey)
                styled = f.outputImage ?? styled
            }

        case .f310:
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = styled
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 5200, y: 12)
            styled = temp.outputImage ?? styled

        case .f320:
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = styled
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 7800, y: -8)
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
                f.setValue(0.55, forKey: kCIInputIntensityKey)
                styled = f.outputImage ?? styled
            }

        case .v510:
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = styled
            temp.neutral = CIVector(x: 6500, y: 0)
            temp.targetNeutral = CIVector(x: 5400, y: 18)
            let cc = CIFilter.colorControls()
            cc.inputImage = temp.outputImage ?? styled
            cc.brightness = 0.02
            cc.contrast = 0.97
            styled = cc.outputImage ?? styled

        case .c600:
            let cc = CIFilter.colorControls()
            cc.inputImage = styled
            cc.contrast = 1.18
            cc.saturation = 1.15
            if let vig = CIFilter(name: "CIVignette") {
                vig.setValue(cc.outputImage ?? styled, forKey: kCIInputImageKey)
                vig.setValue(0.8, forKey: kCIInputIntensityKey)
                vig.setValue(1.5, forKey: kCIInputRadiusKey)
                styled = vig.outputImage ?? styled
            }
        }

        // مزج الفلتر مع الصورة الأصلية حسب شدة الفلتر (وليس فوق فلتر سابق)
        if clampedIntensity < 0.999 {
            let blend = CIFilter.sourceOverCompositing()
            let alphaFilter = CIFilter(name: "CIColorMatrix")
            if let alphaFilter {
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

    private func normalizeOrientation(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = image.scale
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}
// MARK: - Main View
struct ContentView: View {
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var originalImage: UIImage?
    @State private var previewSourceImage: UIImage?
    @State private var displayedImage: UIImage?

    @State private var selectedFilter: BuiltInFilter = .a100
    @State private var filterStates: [BuiltInFilter: FilterPresetState] = [:]

    @State private var intensity: Double = BuiltInFilter.a100.defaultIntensity
    @State private var brightness: Double = BuiltInFilter.a100.defaultBrightness
    @State private var contrast: Double = BuiltInFilter.a100.defaultContrast
    @State private var sharpness: Double = BuiltInFilter.a100.defaultSharpness

    @State private var isComparing = false
    @State private var statusMessage: String?
    @State private var showSettings = false

    private let renderQueue = DispatchQueue(label: "com.myfiltersapp.aw.render", qos: .userInteractive)
    @State private var renderWorkItem: DispatchWorkItem?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 12) {
                topBar
                imagePreviewArea
                slidersSection
                filterStrip
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .environment(\.layoutDirection, .rightToLeft)
        .onChange(of: selectedPhotoItem) { _, newItem in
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
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
    }

    // MARK: - Top Bar
    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                showSettings = true
            } label: {
                Label(AWStrings.settings.rawValue, systemImage: "gearshape")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.12))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                Label(AWStrings.selectImage.rawValue, systemImage: "photo")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }

            Button {
                resetCurrentFilterToDefault()
            } label: {
                Label(AWStrings.undo.rawValue, systemImage: "arrow.uturn.backward")
                    .font(.caption.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.12))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }

            Spacer()

            Button {
                saveImage()
            } label: {
                Label(AWStrings.save.rawValue, systemImage: "square.and.arrow.down")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.green.opacity(0.85))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
            }
            .disabled(originalImage == nil)
        }
    }

    // MARK: - Preview Area
    private var imagePreviewArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.05))

            if let imageToShow = isComparing ? originalImage : (displayedImage ?? originalImage) {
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
                        .foregroundColor(.gray)
                    Text(AWStrings.selectImage.rawValue)
                        .foregroundColor(.gray)
                        .font(.subheadline)
                }
            }

            VStack {
                Text("اضغط مطوّلاً للمقارنة")
                    .font(.caption2.bold())
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.65))
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                    .padding(.top, 8)

                Spacer()

                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption.bold())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.8))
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
        VStack(spacing: 8) {
            adjustmentRow(
                title: "الشدة",
                value: $intensity,
                range: 0.0...1.0,
                displayText: "\(Int(round(intensity * 100)))%"
            )
            adjustmentRow(
                title: "السطوع",
                value: $brightness,
                range: -0.5...0.5,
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
        .padding(.vertical, 4)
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
                .foregroundColor(.white.opacity(0.9))
                .frame(width: 52, alignment: .leading)

            Slider(
                value: value,
                in: range,
                onEditingChanged: { editing in
                    persistCurrentState()
                    // عند السحب نستخدم المعاينة السريعة، وعند الإفلات نحدث بالدقة الكاملة
                    scheduleRender(isDragging: editing)
                }
            )
            .tint(.orange)
            .onChange(of: value.wrappedValue) { _, _ in
                persistCurrentState()
                scheduleRender(isDragging: true)
            }

            Text(displayText)
                .font(.caption.monospacedDigit())
                .foregroundColor(.white.opacity(0.85))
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
                                .fill(Color.white.opacity(0.14))
                                .frame(width: 62, height: 62)
                                .overlay {
                                    Text(filter.code)
                                        .font(.caption.bold())
                                        .foregroundColor(.white)
                                }
                                .overlay {
                                    RoundedRectangle(cornerRadius: 8)
                                        .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2)
                                }

                            Text(filter.code)
                                .font(.caption2.bold())
                                .foregroundColor(isSelected ? .orange : .white)

                            Text(filter.arabicName)
                                .font(.system(size: 10))
                                .foregroundColor(.gray)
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
        originalImage = image
        previewSourceImage = FilterProcessor.shared.makePreviewSource(from: image, maxDimension: 960)
        filterStates.removeAll()
        selectFilter(.a100)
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
        scheduleRender(isDragging: false)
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
        scheduleRender(isDragging: false)
    }

    private func persistCurrentState() {
        filterStates[selectedFilter] = FilterPresetState(
            intensity: intensity,
            brightness: brightness,
            contrast: contrast,
            sharpness: sharpness
        )
    }

    private func scheduleRender(isDragging: Bool) {
        guard let fullSource = originalImage else { return }
        let source = isDragging ? (previewSourceImage ?? fullSource) : fullSource

        let currentFilter = selectedFilter
        let currentIntensity = intensity
        let currentBrightness = brightness
        let currentContrast = contrast
        let currentSharpness = sharpness

        renderWorkItem?.cancel()

        let workItem = DispatchWorkItem {
            let rendered = FilterProcessor.shared.render(
                sourceImage: source,
                filter: currentFilter,
                intensity: currentIntensity,
                brightness: currentBrightness,
                contrast: currentContrast,
                sharpness: currentSharpness
            )
            DispatchQueue.main.async {
                self.displayedImage = rendered
            }
        }

        renderWorkItem = workItem
        renderQueue.asyncAfter(deadline: .now() + (isDragging ? 0.015 : 0.0), execute: workItem)
    }

    private func saveImage() {
        guard let originalImage else { return }
        let finalImage = FilterProcessor.shared.render(
            sourceImage: originalImage,
            filter: selectedFilter,
            intensity: intensity,
            brightness: brightness,
            contrast: contrast,
            sharpness: sharpness
        )
        UIImageWriteToSavedPhotosAlbum(finalImage, nil, nil, nil)
        statusMessage = AWStrings.savedSuccessfully.rawValue
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            statusMessage = nil
        }
    }
}

// MARK: - Settings Sheet
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("حول التطبيق") {
                    Text("AW Filters")
                    Text("تبديل فوري للفلاتر ومعالجة سريعة للسطوع والحدة.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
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
