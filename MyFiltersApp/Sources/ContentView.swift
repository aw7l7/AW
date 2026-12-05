import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Adjustments Model
struct ImageAdjustments: Equatable {
    var whites: Double = 0.0
    var blacks: Double = 0.0
    var saturation: Double = 0.0
    var vibrance: Double = 0.0
    var temperature: Double = 0.0

    var hasChanges: Bool {
        abs(whites) > 0.001 ||
        abs(blacks) > 0.001 ||
        abs(saturation) > 0.001 ||
        abs(vibrance) > 0.001 ||
        abs(temperature) > 0.001
    }
}

// MARK: - Film Filter Engine (Fast Preview + Full Export)
enum FilmFilterEngine {
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(
        to source: CIImage,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ImageAdjustments = ImageAdjustments()
    ) -> CIImage {
        let clampedIntensity = max(0.0, min(1.0, intensity))
        let extent = source.extent
        var current = source.clampedToExtent()

        if let filter = filter, clampedIntensity > 0.001 {
            let styled: CIImage
            switch filter {
            case .a100:
                styled = applyWarmFilm(to: current)
            case .a110:
                styled = applyBalancedCinema(to: current)
            case .a200:
                styled = applyMoodyCool(to: current)
            }

            let dissolve = CIFilter.dissolveTransition()
            dissolve.inputImage = current
            dissolve.targetImage = styled
            dissolve.time = Float(clampedIntensity)
            current = dissolve.outputImage ?? styled
        }

        current = applyAdjustments(to: current, adjustments: adjustments)
        return current.cropped(to: extent)
    }

    private static func applyAdjustments(to image: CIImage, adjustments: ImageAdjustments) -> CIImage {
        var current = image

        // 1. الحرارة (Temperature)
        if abs(adjustments.temperature) > 0.001 {
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = current
            let kelvin = 6500.0 + (adjustments.temperature * 3200.0)
            temp.neutral = CIVector(x: CGFloat(kelvin), y: 0)
            temp.targetNeutral = CIVector(x: 6500, y: 0)
            current = temp.outputImage ?? current
        }

        // 2. التشبع (Saturation) + لمسة البياض/السواد
        if abs(adjustments.saturation) > 0.001 || abs(adjustments.whites) > 0.001 || abs(adjustments.blacks) > 0.001 {
            let color = CIFilter.colorControls()
            color.inputImage = current
            color.saturation = Float(max(0.0, min(2.2, 1.0 + adjustments.saturation * 1.1)))
            let brightnessShift = (adjustments.whites * 0.14) + (adjustments.blacks * 0.08)
            let contrastShift = 1.0 + (adjustments.whites * 0.18) - (adjustments.blacks * 0.18)
            color.brightness = Float(max(-0.5, min(0.5, brightnessShift)))
            color.contrast = Float(max(0.4, min(1.8, contrastShift)))
            current = color.outputImage ?? current
        }

        // 3. الحيوية (Vibrance)
        if abs(adjustments.vibrance) > 0.001 {
            let vib = CIFilter.vibrance()
            vib.inputImage = current
            vib.amount = Float(max(-1.5, min(1.5, adjustments.vibrance * 1.5)))
            current = vib.outputImage ?? current
        }

        // 4. تحكم إضافي واضح في البياض والسواد عبر HighlightShadowAdjust
        if abs(adjustments.whites) > 0.001 || abs(adjustments.blacks) > 0.001 {
            let hs = CIFilter.highlightShadowAdjust()
            hs.inputImage = current
            hs.highlightAmount = Float(max(0.0, min(1.5, 1.0 + adjustments.whites * 0.65)))
            hs.shadowAmount = Float(max(0.0, min(1.5, 1.0 + adjustments.blacks * 0.75)))
            current = hs.outputImage ?? current
        }

        return current
    }

    private static func applyWarmFilm(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 7100, y: 0)
        temp.targetNeutral = CIVector(x: 6500, y: 2)
        current = temp.outputImage ?? current

        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = current
        hs.highlightAmount = 0.88
        hs.shadowAmount = 0.18
        current = hs.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.03)
        curve.point1 = CGPoint(x: 0.25, y: 0.24)
        curve.point2 = CGPoint(x: 0.50, y: 0.51)
        curve.point3 = CGPoint(x: 0.75, y: 0.76)
        curve.point4 = CGPoint(x: 1.0, y: 0.97)
        current = curve.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.18
        current = vibrance.outputImage ?? current

        return current
    }

    private static func applyBalancedCinema(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 6800, y: -3)
        temp.targetNeutral = CIVector(x: 6500, y: 0)
        current = temp.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.04)
        curve.point1 = CGPoint(x: 0.25, y: 0.22)
        curve.point2 = CGPoint(x: 0.50, y: 0.50)
        curve.point3 = CGPoint(x: 0.75, y: 0.78)
        curve.point4 = CGPoint(x: 1.0, y: 0.96)
        current = curve.outputImage ?? current

        let vibrance = CIFilter.vibrance()
        vibrance.inputImage = current
        vibrance.amount = 0.22
        current = vibrance.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.96
        color.contrast = 1.04
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.28
        vignette.radius = 1.9
        current = vignette.outputImage ?? current

        return current
    }

    private static func applyMoodyCool(to image: CIImage) -> CIImage {
        var current = image

        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = current
        temp.neutral = CIVector(x: 5650, y: 0)
        temp.targetNeutral = CIVector(x: 6500, y: -3)
        current = temp.outputImage ?? current

        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = current
        hs.highlightAmount = 0.85
        hs.shadowAmount = 0.12
        current = hs.outputImage ?? current

        let curve = CIFilter.toneCurve()
        curve.inputImage = current
        curve.point0 = CGPoint(x: 0.0, y: 0.06)
        curve.point1 = CGPoint(x: 0.25, y: 0.23)
        curve.point2 = CGPoint(x: 0.50, y: 0.48)
        curve.point3 = CGPoint(x: 0.75, y: 0.74)
        curve.point4 = CGPoint(x: 1.0, y: 0.94)
        current = curve.outputImage ?? current

        let color = CIFilter.colorControls()
        color.inputImage = current
        color.saturation = 0.82
        color.contrast = 1.06
        current = color.outputImage ?? current

        let vignette = CIFilter.vignette()
        vignette.inputImage = current
        vignette.intensity = 0.42
        vignette.radius = 1.7
        current = vignette.outputImage ?? current

        return current
    }

    static func renderUIImage(
        from source: UIImage,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ImageAdjustments = ImageAdjustments()
    ) -> UIImage? {
        guard let ciImage = CIImage(image: source) else { return nil }
        let output = apply(to: ciImage, filter: filter, intensity: intensity, adjustments: adjustments)
        guard let cgImage = ciContext.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: source.scale, orientation: source.imageOrientation)
    }

    static func makeVideoComposition(
        for asset: AVAsset,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ImageAdjustments = ImageAdjustments()
    ) -> AVVideoComposition? {
        let hasFilter = filter != nil && intensity > 0.001
        guard hasFilter || adjustments.hasChanges else { return nil }
        return AVMutableVideoComposition(asset: asset) { request in
            let output = apply(to: request.sourceImage, filter: filter, intensity: intensity, adjustments: adjustments)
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
    @State private var showAdjustmentsSheet = false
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

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 10) {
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

                        if selectedImage != nil && (filterManager.selectedFilter != nil || filterManager.adjustments.hasChanges) {
                            Text(isComparingOriginal ? "الأصلية" : "اضغط مطوّلاً للمقارنة")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.6))
                                .cornerRadius(12)
                                .padding(.top, 10)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 12)

                    bottomFilterPanel
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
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
            .sheet(isPresented: $showAdjustmentsSheet) {
                AdjustmentsSheetView(
                    adjustments: $filterManager.adjustments,
                    onChange: { value in
                        filterManager.updateAdjustments(value)
                    },
                    onReset: {
                        filterManager.resetAdjustments()
                    }
                )
                .environment(\.layoutDirection, .rightToLeft)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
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
                .disabled(filterManager.selectedFilter == nil && !filterManager.adjustments.hasChanges)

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
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.08))
        .cornerRadius(14)
    }

    private var bottomFilterPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Capsule()
                    .fill(Color.white.opacity(0.35))
                    .frame(width: 36, height: 4)
                Text("اسحب للأعلى للتعديلات")
                    .font(.caption2)
                    .foregroundColor(.gray)
            }
            .padding(.top, 6)

            if filterManager.selectedFilter != nil && hasMedia {
                HStack(spacing: 10) {
                    Text("الشدة")
                        .font(.caption)
                        .foregroundColor(.gray)

                    Slider(
                        value: Binding(
                            get: { filterManager.filterIntensity },
                            set: { newValue in
                                filterManager.updateIntensity(newValue)
                            }
                        ),
                        in: 0...1,
                        step: 0.01,
                        onEditingChanged: { editing in
                            filterManager.finishSliding(isEditing: editing)
                        }
                    )
                    .tint(.orange)

                    Text("\(Int(filterManager.filterIntensity * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.white)
                        .frame(width: 38, alignment: .trailing)
                }
                .padding(.horizontal, 12)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    FilterThumbnailCard(
                        title: "الأصلي",
                        thumbnail: filterManager.originalThumbnail,
                        isSelected: filterManager.selectedFilter == nil
                    ) {
                        filterManager.selectFilter(nil)
                    }

                    ForEach(BuiltInFilter.allCases) { filter in
                        FilterThumbnailCard(
                            title: filter.arabic,
                            thumbnail: filterManager.filterThumbnails[filter] ?? filterManager.originalThumbnail,
                            isSelected: filterManager.selectedFilter == filter
                        ) {
                            filterManager.selectFilter(filter)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.08))
        .cornerRadius(14)
        .contentShape(Rectangle())
        .simultaneousGesture(
            DragGesture(minimumDistance: 20)
                .onEnded { value in
                    if value.translation.height < -30 && abs(value.translation.height) > abs(value.translation.width) {
                        showAdjustmentsSheet = true
                    }
                }
        )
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
        let currentAdjustments = filterManager.adjustments

        let hasFilter = activeFilter != nil && intensity > 0.001
        guard hasFilter || currentAdjustments.hasChanges else {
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
            adjustments: currentAdjustments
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

// MARK: - Adjustments Sheet View
struct AdjustmentsSheetView: View {
    @Binding var adjustments: ImageAdjustments
    let onChange: (ImageAdjustments) -> Void
    let onReset: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {
                    adjustmentSlider(title: "البياض", value: $adjustments.whites)
                    adjustmentSlider(title: "السواد", value: $adjustments.blacks)
                    adjustmentSlider(title: "التشبع", value: $adjustments.saturation)
                    adjustmentSlider(title: "الحيوية", value: $adjustments.vibrance)
                    adjustmentSlider(title: "الحرارة", value: $adjustments.temperature)
                }
                .padding(16)
            }
            .background(Color(white: 0.11).ignoresSafeArea())
            .navigationTitle("التعديلات")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إعادة") {
                        onReset()
                    }
                    .foregroundColor(.orange)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("تم") {
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func adjustmentSlider(title: String, value: Binding<Double>) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                Spacer()
                Text("\(Int(round(value.wrappedValue * 100)))")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(.white.opacity(0.85))
            }
            Slider(
                value: Binding(
                    get: { value.wrappedValue },
                    set: { newVal in
                        value.wrappedValue = newVal
                        onChange(adjustments)
                    }
                ),
                in: -1...1,
                step: 0.01
            )
            .tint(.orange)
        }
    }
}

// MARK: - Filter Thumbnail Card
struct FilterThumbnailCard: View {
    let title: String
    let thumbnail: UIImage?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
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
                .frame(width: 64, height: 64)
                .clipped()
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(isSelected ? Color.orange : Color.clear, lineWidth: 2.5)
                )

                Text(title)
                    .font(.caption.weight(isSelected ? .bold : .regular))
                    .foregroundColor(isSelected ? .orange : .white)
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
    @Published var adjustments: ImageAdjustments = ImageAdjustments()
    @Published var originalVideoURL: URL?

    private var renderTicket: Int = 0

    func loadImage(_ image: UIImage) {
        originalVideoURL = nil
        originalImage = image
        fastPreviewImage = FilmFilterEngine.resizeImage(image, maxDimension: 900)
        filteredImage = image
        selectedFilter = nil
        filterIntensity = 0.75
        adjustments = ImageAdjustments()
        generateThumbnails(from: image)
    }

    func loadVideo(_ url: URL) {
        originalImage = nil
        fastPreviewImage = nil
        filteredImage = nil
        originalVideoURL = url
        selectedFilter = nil
        filterIntensity = 0.75
        adjustments = ImageAdjustments()
        generateVideoThumbnails(from: url)
    }

    func selectFilter(_ filter: BuiltInFilter?) {
        selectedFilter = filter
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func updateIntensity(_ value: Double) {
        filterIntensity = value
        if originalImage != nil {
            renderImage(fullResolution: false)
        }
    }

    func updateAdjustments(_ value: ImageAdjustments) {
        adjustments = value
        objectWillChange.send()
        if originalImage != nil {
            renderImage(fullResolution: false)
        }
    }

    func resetAdjustments() {
        adjustments = ImageAdjustments()
        objectWillChange.send()
        if originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func finishSliding(isEditing: Bool) {
        if !isEditing && originalImage != nil {
            renderImage(fullResolution: true)
        }
    }

    func resetFilter() {
        selectedFilter = nil
        adjustments = ImageAdjustments()
        filteredImage = originalImage
    }

    private func renderImage(fullResolution: Bool) {
        guard let original = originalImage else { return }
        if selectedFilter == nil && !adjustments.hasChanges {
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
                self.filteredImage = result ?? self.originalImage
            }
        }
    }

    private func generateThumbnails(from image: UIImage) {
        let baseThumb = FilmFilterEngine.resizeImage(image, maxDimension: 140)
        self.originalThumbnail = baseThumb
        self.filterThumbnails = [:]

        DispatchQueue.global(qos: .utility).async {
            var generated: [BuiltInFilter: UIImage] = [:]
            for filter in BuiltInFilter.allCases {
                if let styled = FilmFilterEngine.renderUIImage(from: baseThumb, filter: filter, intensity: 0.85) {
                    generated[filter] = styled
                }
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
            generator.maximumSize = CGSize(width: 160, height: 160)

            guard let cgImage = try? generator.copyCGImage(at: .zero, actualTime: nil) else { return }
            let frame = UIImage(cgImage: cgImage)

            var generated: [BuiltInFilter: UIImage] = [:]
            for filter in BuiltInFilter.allCases {
                if let styled = FilmFilterEngine.renderUIImage(from: frame, filter: filter, intensity: 0.85) {
                    generated[filter] = styled
                }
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
    let adjustments: ImageAdjustments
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
    let adjustments: ImageAdjustments

    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player = player {
                VideoPlayer(player: player)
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
            let alpha = min(0.45, filterIntensity * 0.35)
            switch filter {
            case .a100:
                Color.orange.opacity(alpha * 0.45).blendMode(.softLight)
            case .a110:
                Color.yellow.opacity(alpha * 0.35).blendMode(.softLight)
            case .a200:
                Color.blue.opacity(alpha * 0.5).blendMode(.softLight)
            }
        } else if adjustments.hasChanges {
            Color.white.opacity(min(0.15, abs(adjustments.whites) * 0.12)).blendMode(.softLight)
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
