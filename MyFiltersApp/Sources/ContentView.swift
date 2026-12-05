import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Film Filter Engine (Darkroom-style, Thread-Safe)
enum FilmFilterEngine {
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(to source: CIImage, filter: BuiltInFilter, intensity: Double) -> CIImage {
        let clampedIntensity = max(0.0, min(1.0, intensity))
        guard clampedIntensity > 0.001 else { return source }

        let extent = source.extent
        let working = source.clampedToExtent()
        let styled: CIImage

        switch filter {
        case .a100:
            // دافئ ناعم (طابع فيلمي متوازن قريب من Portra)
            styled = applyWarmFilm(to: working)
        case .a110:
            // سينمائي ناعم بتباين لطيف وتشبع حيوي غير مزعج
            styled = applyBalancedCinema(to: working)
        case .a200:
            // بارد ليلي هادئ (Moody Matte) بدون صبغة زرقاء حادة
            styled = applyMoodyCool(to: working)
        }

        let dissolve = CIFilter.dissolveTransition()
        dissolve.inputImage = working
        dissolve.targetImage = styled
        dissolve.time = Float(clampedIntensity)

        return (dissolve.outputImage ?? styled).cropped(to: extent)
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

    static func renderUIImage(from source: UIImage, filter: BuiltInFilter, intensity: Double) -> UIImage? {
        guard let ciImage = CIImage(image: source) else { return nil }
        let output = apply(to: ciImage, filter: filter, intensity: intensity)
        guard let cgImage = ciContext.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: source.scale, orientation: source.imageOrientation)
    }

    static func makeVideoComposition(for asset: AVAsset, filter: BuiltInFilter?, intensity: Double) -> AVVideoComposition? {
        guard let filter = filter, intensity > 0.001 else { return nil }
        return AVMutableVideoComposition(asset: asset) { request in
            let output = apply(to: request.sourceImage, filter: filter, intensity: intensity)
            request.finish(with: output, context: ciContext)
        }
    }

    static func resizeThumbnail(_ image: UIImage, maxDimension: CGFloat = 140) -> UIImage {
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

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 10) {
                    // MARK: - Top Toolbar
                    topToolbar
                        .padding(.horizontal, 12)
                        .padding(.top, 6)

                    // MARK: - Main Preview Area
                    ZStack(alignment: .top) {
                        PreviewView(
                            displayImage: previewDisplayImage,
                            selectedVideo: $selectedVideo,
                            selectedFilter: filterManager.selectedFilter,
                            filterIntensity: filterManager.filterIntensity,
                            isComparingOriginal: $isComparingOriginal
                        )

                        if selectedImage != nil && filterManager.selectedFilter != nil {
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

                    // MARK: - Bottom Filters & Intensity Panel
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
                        Text(selectedVideo != nil ? "جاري معالجة وحفظ الفيديو..." : "جاري حفظ الصورة...")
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

    // MARK: - Top Toolbar
    private var topToolbar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button(AWStrings.undo.rawValue) {
                    filterManager.resetFilter()
                }
                .buttonStyle(.bordered)
                .tint(.gray)
                .disabled(filterManager.selectedFilter == nil)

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

    // MARK: - Bottom Filter Panel (Darkroom-style)
    private var bottomFilterPanel: some View {
        VStack(spacing: 10) {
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
                        step: 0.01
                    )
                    .tint(.orange)

                    Text("\(Int(filterManager.filterIntensity * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.white)
                        .frame(width: 38, alignment: .trailing)
                }
                .padding(.horizontal, 12)
                .padding(.top, 8)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    // خيار الأصل
                    FilterThumbnailCard(
                        title: "الأصلي",
                        thumbnail: filterManager.originalThumbnail,
                        isSelected: filterManager.selectedFilter == nil
                    ) {
                        filterManager.selectFilter(nil)
                    }

                    // الفلاتر المدمجة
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
    }

    // MARK: - Save Current Media (Image or Video)
    private func saveCurrentMedia() {
        requestPhotoAddPermission { granted in
            guard granted else {
                saveAlertMessage = "يرجى السماح للتطبيق بإضافة الصور والفيديو من إعدادات الآيفون > الخصوصية والأمن > الصور."
                showSaveAlert = true
                return
            }

            if let videoURL = selectedVideo {
                saveFilteredVideo(url: videoURL)
            } else if let image = filterManager.filteredImage ?? selectedImage {
                saveFilteredImage(image)
            }
        }
    }

    private func requestPhotoAddPermission(completion: @escaping (Bool) -> Void) {
        if #available(iOS 14, *) {
            let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
            switch status {
            case .authorized, .limited:
                completion(true)
            case .notDetermined:
                PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
                    DispatchQueue.main.async {
                        completion(newStatus == .authorized || newStatus == .limited)
                    }
                }
            default:
                completion(false)
            }
        } else {
            PHPhotoLibrary.requestAuthorization { status in
                DispatchQueue.main.async {
                    completion(status == .authorized)
                }
            }
        }
    }

    private func saveFilteredImage(_ image: UIImage) {
        isSaving = true

        DispatchQueue.global(qos: .userInitiated).async {
            guard let jpegData = image.jpegData(compressionQuality: 0.95) else {
                DispatchQueue.main.async {
                    self.isSaving = false
                    self.saveAlertMessage = "تعذر تجهيز بيانات الصورة للحفظ."
                    self.showSaveAlert = true
                }
                return
            }

            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: jpegData, options: nil)
            }) { success, error in
                DispatchQueue.main.async {
                    self.isSaving = false
                    if success {
                        self.saveAlertMessage = "تم حفظ الصورة في الاستوديو بنجاح."
                    } else {
                        self.saveAlertMessage = "فشل حفظ الصورة: \(error?.localizedDescription ?? "خطأ غير معروف")"
                    }
                    self.showSaveAlert = true
                }
            }
        }
    }

    private func saveFilteredVideo(url: URL) {
        isSaving = true

        let activeFilter = filterManager.selectedFilter
        let intensity = filterManager.filterIntensity

        // إذا لم يتم اختيار فلتر، احفظ الفيديو مباشرة
        guard let filter = activeFilter, intensity > 0.001 else {
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { success, error in
                DispatchQueue.main.async {
                    self.isSaving = false
                    self.saveAlertMessage = success
                        ? "تم حفظ الفيديو في الاستوديو بنجاح."
                        : "فشل حفظ الفيديو: \(error?.localizedDescription ?? "خطأ غير معروف")"
                    self.showSaveAlert = true
                }
            }
            return
        }

        let asset = AVURLAsset(url: url)
        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            isSaving = false
            saveAlertMessage = "تعذر إنشاء جلسة تصدير الفيديو."
            showSaveAlert = true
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
            filter: filter,
            intensity: intensity
        )

        exportSession.exportAsynchronously {
            switch exportSession.status {
            case .completed:
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: outputURL)
                }) { success, error in
                    try? FileManager.default.removeItem(at: outputURL)
                    DispatchQueue.main.async {
                        self.isSaving = false
                        self.saveAlertMessage = success
                            ? "تم حفظ الفيديو بالفلتر في الاستوديو بنجاح."
                            : "فشل حفظ الفيديو: \(error?.localizedDescription ?? "خطأ غير معروف")"
                        self.showSaveAlert = true
                    }
                }
            default:
                try? FileManager.default.removeItem(at: outputURL)
                DispatchQueue.main.async {
                    self.isSaving = false
                    self.saveAlertMessage = "تعذر تصدير الفيديو: \(exportSession.error?.localizedDescription ?? "خطأ غير معروف")"
                    self.showSaveAlert = true
                }
            }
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
    @Published var filteredImage: UIImage?
    @Published var originalThumbnail: UIImage?
    @Published var filterThumbnails: [BuiltInFilter: UIImage] = [:]

    @Published var selectedFilter: BuiltInFilter? = nil
    @Published var filterIntensity: Double = 0.75
    @Published var originalVideoURL: URL?

    private var renderTicket: Int = 0

    func loadImage(_ image: UIImage) {
        originalVideoURL = nil
        originalImage = image
        filteredImage = image
        selectedFilter = nil
        filterIntensity = 0.75
        generateThumbnails(from: image)
    }

    func loadVideo(_ url: URL) {
        originalImage = nil
        filteredImage = nil
        originalVideoURL = url
        selectedFilter = nil
        filterIntensity = 0.75
        generateVideoThumbnails(from: url)
    }

    func selectFilter(_ filter: BuiltInFilter?) {
        selectedFilter = filter
        if originalImage != nil {
            renderFilteredImage()
        }
    }

    func updateIntensity(_ value: Double) {
        filterIntensity = value
        if originalImage != nil && selectedFilter != nil {
            renderFilteredImage()
        }
    }

    func resetFilter() {
        selectedFilter = nil
        filteredImage = originalImage
    }

    private func renderFilteredImage() {
        guard let source = originalImage else { return }
        guard let filter = selectedFilter else {
            filteredImage = source
            return
        }

        let intensity = filterIntensity
        renderTicket += 1
        let currentTicket = renderTicket

        DispatchQueue.global(qos: .userInteractive).async {
            let result = FilmFilterEngine.renderUIImage(from: source, filter: filter, intensity: intensity)
            DispatchQueue.main.async {
                guard self.renderTicket == currentTicket else { return }
                self.filteredImage = result ?? source
            }
        }
    }

    private func generateThumbnails(from image: UIImage) {
        let baseThumb = FilmFilterEngine.resizeThumbnail(image)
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
                    filterIntensity: filterIntensity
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

// MARK: - Live Filtered Video Preview
struct VideoPreview: View {
    let url: URL
    let selectedFilter: BuiltInFilter?
    let filterIntensity: Double

    @State private var player: AVPlayer?
    @State private var currentAsset: AVURLAsset?

    var body: some View {
        ZStack {
            if let player = player {
                VideoPlayer(player: player)
                    .onDisappear { player.pause() }
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .onAppear {
            setupPlayer(for: url)
        }
        .onChange(of: url) { newURL in
            setupPlayer(for: newURL)
        }
        .onChange(of: selectedFilter) { _ in
            updateVideoFilter()
        }
        .onChange(of: filterIntensity) { _ in
            updateVideoFilter()
        }
    }

    private func setupPlayer(for videoURL: URL) {
        player?.pause()
        let asset = AVURLAsset(url: videoURL)
        let item = AVPlayerItem(asset: asset)
        item.videoComposition = FilmFilterEngine.makeVideoComposition(
            for: asset,
            filter: selectedFilter,
            intensity: filterIntensity
        )
        let newPlayer = AVPlayer(playerItem: item)
        self.currentAsset = asset
        self.player = newPlayer
        newPlayer.play()
    }

    private func updateVideoFilter() {
        guard let player = player,
              let asset = currentAsset,
              let item = player.currentItem else { return }

        item.videoComposition = FilmFilterEngine.makeVideoComposition(
            for: asset,
            filter: selectedFilter,
            intensity: filterIntensity
        )

        // تحديث الإطار فوراً إذا كان الفيديو متوقفاً
        if player.timeControlStatus != .playing {
            let currentTime = player.currentTime()
            player.seek(to: currentTime, toleranceBefore: .zero, toleranceAfter: .zero)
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
