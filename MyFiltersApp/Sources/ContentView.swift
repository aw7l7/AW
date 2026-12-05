import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Adjustments & Regional Mask Models
struct ImageAdjustments: Equatable {
    var sharpness: Double = 0.0
    var whites: Double = 0.0
    var blacks: Double = 0.0
    var saturation: Double = 0.0
    var vibrance: Double = 0.0
    var temperature: Double = 0.0

    var hasChanges: Bool {
        abs(sharpness) > 0.001 ||
        abs(whites) > 0.001 ||
        abs(blacks) > 0.001 ||
        abs(saturation) > 0.001 ||
        abs(vibrance) > 0.001 ||
        abs(temperature) > 0.001
    }
}

struct RegionalAdjustment: Equatable {
    var isEnabled: Bool = false
    var showGuide: Bool = true
    /// موقع المنطقة عمودياً من 0.0 (الأعلى) إلى 1.0 (الأسفل)
    var positionY: Double = 0.35
    /// سماكة/نطاق المنطقة من 0.10 إلى 0.85
    var span: Double = 0.32
    /// نعومة الحواف (التلاشي) من 0.05 إلى 0.50
    var softness: Double = 0.18

    var brightness: Double = 0.0
    var contrast: Double = 0.0
    var sharpness: Double = 0.0
    var saturation: Double = 0.0
    var temperature: Double = 0.0

    var hasChanges: Bool {
        isEnabled && (
            abs(brightness) > 0.001 ||
            abs(contrast) > 0.001 ||
            abs(sharpness) > 0.001 ||
            abs(saturation) > 0.001 ||
            abs(temperature) > 0.001
        )
    }
}

// MARK: - Film Filter Engine (Fast Preview + Full Export)
enum FilmFilterEngine {
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(
        to source: CIImage,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ImageAdjustments = ImageAdjustments(),
        regional: RegionalAdjustment = RegionalAdjustment()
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

        current = applyGlobalAdjustments(to: current, adjustments: adjustments)

        if regional.hasChanges {
            current = applyRegionalAdjustment(to: current, regional: regional, extent: extent)
        }

        return current.cropped(to: extent)
    }

    private static func applyGlobalAdjustments(to image: CIImage, adjustments: ImageAdjustments) -> CIImage {
        var current = image

        if abs(adjustments.temperature) > 0.001 {
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = current
            let kelvin = 6500.0 + (adjustments.temperature * 3200.0)
            temp.neutral = CIVector(x: CGFloat(kelvin), y: 0)
            temp.targetNeutral = CIVector(x: 6500, y: 0)
            current = temp.outputImage ?? current
        }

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

        if abs(adjustments.vibrance) > 0.001 {
            let vib = CIFilter.vibrance()
            vib.inputImage = current
            vib.amount = Float(max(-1.5, min(1.5, adjustments.vibrance * 1.5)))
            current = vib.outputImage ?? current
        }

        if abs(adjustments.whites) > 0.001 || abs(adjustments.blacks) > 0.001 {
            let hs = CIFilter.highlightShadowAdjust()
            hs.inputImage = current
            hs.highlightAmount = Float(max(0.0, min(1.5, 1.0 + adjustments.whites * 0.65)))
            hs.shadowAmount = Float(max(0.0, min(1.5, 1.0 + adjustments.blacks * 0.75)))
            current = hs.outputImage ?? current
        }

        if abs(adjustments.sharpness) > 0.001 {
            let sharp = CIFilter.sharpenLuminance()
            sharp.inputImage = current
            sharp.sharpness = Float(max(0.0, min(2.0, (adjustments.sharpness + 1.0) * 0.9)))
            current = sharp.outputImage ?? current
        }

        return current
    }

    private static func applyRegionalAdjustment(to image: CIImage, regional: RegionalAdjustment, extent: CGRect) -> CIImage {
        var regionStyled = image

        if abs(regional.temperature) > 0.001 {
            let temp = CIFilter.temperatureAndTint()
            temp.inputImage = regionStyled
            let kelvin = 6500.0 + (regional.temperature * 3400.0)
            temp.neutral = CIVector(x: CGFloat(kelvin), y: 0)
            temp.targetNeutral = CIVector(x: 6500, y: 0)
            regionStyled = temp.outputImage ?? regionStyled
        }

        if abs(regional.brightness) > 0.001 || abs(regional.contrast) > 0.001 || abs(regional.saturation) > 0.001 {
            let cc = CIFilter.colorControls()
            cc.inputImage = regionStyled
            cc.brightness = Float(max(-0.6, min(0.6, regional.brightness * 0.35)))
            cc.contrast = Float(max(0.4, min(1.9, 1.0 + regional.contrast * 0.75)))
            cc.saturation = Float(max(0.0, min(2.2, 1.0 + regional.saturation * 1.1)))
            regionStyled = cc.outputImage ?? regionStyled
        }

        if abs(regional.sharpness) > 0.001 {
            let sharp = CIFilter.sharpenLuminance()
            sharp.inputImage = regionStyled
            sharp.sharpness = Float(max(0.0, min(2.0, (regional.sharpness + 1.0) * 0.95)))
            regionStyled = sharp.outputImage ?? regionStyled
        }

        // قناع شريطي ناعم يطابق مكان المؤشر على الصورة (CIImage y=0 في الأسفل، لذلك نعكس positionY)
        let centerY = extent.minY + (1.0 - max(0.0, min(1.0, regional.positionY))) * extent.height
        let halfBand = max(20.0, extent.height * (regional.span * 0.5))
        let feather = max(12.0, extent.height * (regional.softness * 0.5))

        let topEdge = centerY + halfBand
        let bottomEdge = centerY - halfBand

        let maskFilter = CIFilter.linearGradient()
        maskFilter.point0 = CGPoint(x: extent.midX, y: bottomEdge - feather)
        maskFilter.color0 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)
        maskFilter.point1 = CGPoint(x: extent.midX, y: bottomEdge + feather)
        maskFilter.color1 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)
        let lowerMask = (maskFilter.outputImage ?? CIImage.black()).cropped(to: extent)

        let upperMaskFilter = CIFilter.linearGradient()
        upperMaskFilter.point0 = CGPoint(x: extent.midX, y: topEdge - feather)
        upperMaskFilter.color0 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)
        upperMaskFilter.point1 = CGPoint(x: extent.midX, y: topEdge + feather)
        upperMaskFilter.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)
        let upperMask = (upperMaskFilter.outputImage ?? CIImage.white()).cropped(to: extent)

        let combinedMask = lowerMask.applyingFilter("CIMultiplyCompositing", parameters: [
            kCIInputBackgroundImageKey: upperMask
        ]).cropped(to: extent)

        let blend = CIFilter.blendWithMask()
        blend.inputImage = regionStyled.cropped(to: extent)
        blend.backgroundImage = image.cropped(to: extent)
        blend.maskImage = combinedMask

        return (blend.outputImage ?? image).cropped(to: extent)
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
        adjustments: ImageAdjustments = ImageAdjustments(),
        regional: RegionalAdjustment = RegionalAdjustment()
    ) -> UIImage? {
        guard let ciImage = CIImage(image: source) else { return nil }
        let output = apply(to: ciImage, filter: filter, intensity: intensity, adjustments: adjustments, regional: regional)
        guard let cgImage = ciContext.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: source.scale, orientation: source.imageOrientation)
    }

    static func makeVideoComposition(
        for asset: AVAsset,
        filter: BuiltInFilter?,
        intensity: Double,
        adjustments: ImageAdjustments = ImageAdjustments(),
        regional: RegionalAdjustment = RegionalAdjustment()
    ) -> AVVideoComposition? {
        let hasFilter = filter != nil && intensity > 0.001
        guard hasFilter || adjustments.hasChanges || regional.hasChanges else { return nil }
        return AVMutableVideoComposition(asset: asset) { request in
            let output = apply(to: request.sourceImage, filter: filter, intensity: intensity, adjustments: adjustments, regional: regional)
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
    @State private var showRegionalSheet = false
    @State private var showSaveSheet = false
    @State private var shareFileURL: URL?
    @State private var showShareSheet = false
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

    private var hasAnyEdit: Bool {
        filterManager.selectedFilter != nil || filterManager.adjustments.hasChanges || filterManager.regional.hasChanges
    }

    var body: some View {
        NavigationView {
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.06, green: 0.06, blue: 0.08), Color.black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 12) {
                    topModernHeader
                        .padding(.horizontal, 14)
                        .padding(.top, 6)

                    ZStack(alignment: .top) {
                        PreviewView(
                            displayImage: previewDisplayImage,
                            selectedVideo: $selectedVideo,
                            selectedFilter: filterManager.selectedFilter,
                            filterIntensity: filterManager.filterIntensity,
                            adjustments: filterManager.adjustments,
                            regional: filterManager.regional,
                            isComparingOriginal: $isComparingOriginal
                        )

                        if selectedImage != nil && hasAnyEdit {
                            Text(isComparingOriginal ? "الصورة الأصلية" : "اضغط مطوّلاً للمقارنة")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(.ultraThinMaterial)
                                .clipShape(Capsule())
                                .padding(.top, 12)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, 14)

                    bottomModernDock
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                }

                if isSaving {
                    Color.black.opacity(0.65).ignoresSafeArea()
                    VStack(spacing: 14) {
                        ProgressView()
                            .scaleEffect(1.35)
                            .tint(.orange)
                        Text(selectedVideo != nil ? "جاري تصدير وحفظ الفيديو..." : "جاري تجهيز وحفظ الصورة...")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                    }
                    .padding(26)
                    .background(Color(white: 0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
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
                    .environment(\.layoutDirection, .rightToLeft)
            }
            .sheet(isPresented: $showAdjustmentsSheet) {
                AdjustmentsSheetView(
                    adjustments: $filterManager.adjustments,
                    onChange: { value in filterManager.updateAdjustments(value) },
                    onReset: { filterManager.resetAdjustments() }
                )
                .environment(\.layoutDirection, .rightToLeft)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showRegionalSheet) {
                RegionalMaskSheetView(
                    regional: $filterManager.regional,
                    onChange: { value in filterManager.updateRegional(value) },
                    onReset: { filterManager.resetRegional() }
                )
                .environment(\.layoutDirection, .rightToLeft)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showSaveSheet) {
                SaveExportSheetView(
                    isVideo: selectedVideo != nil,
                    onSaveCopy: { quality in
                        showSaveSheet = false
                        saveCurrentMedia(jpegQuality: quality)
                    },
                    onExportShare: { quality in
                        showSaveSheet = false
                        exportAndShareMedia(jpegQuality: quality)
                    }
                )
                .environment(\.layoutDirection, .rightToLeft)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showShareSheet) {
                if let url = shareFileURL {
                    ShareSheetView(activityItems: [url])
                }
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

    private var topModernHeader: some View {
        HStack(spacing: 8) {
            Button {
                filterManager.resetFilter()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.10))
                    .foregroundColor(hasAnyEdit ? .white : .gray)
                    .clipShape(Circle())
            }
            .disabled(!hasAnyEdit)

            Menu {
                Button {
                    isShowingPhotoPicker = true
                } label: {
                    Label(AWStrings.selectImage.rawValue, systemImage: "photo")
                }
                Button {
                    isShowingVideoPicker = true
                } label: {
                    Label(AWStrings.selectVideo.rawValue, systemImage: "video")
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus.circle.fill")
                    Text("اختيار")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(Color.blue.gradient)
                .foregroundColor(.white)
                .clipShape(Capsule())
            }

            Spacer()

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.10))
                    .foregroundColor(.white)
                    .clipShape(Circle())
            }

            Button {
                showSaveSheet = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "square.and.arrow.up")
                    Text(AWStrings.save.rawValue)
                        .font(.subheadline.weight(.bold))
                }
                .padding(.horizontal, 16)
                .frame(height: 38)
                .background(hasMedia ? Color.orange.gradient : Color.white.opacity(0.12).gradient)
                .foregroundColor(hasMedia ? .white : .gray)
                .clipShape(Capsule())
            }
            .disabled(!hasMedia || isSaving)
        }
    }

    private var bottomModernDock: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    showAdjustmentsSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "slider.horizontal.3")
                        Text("التعديلات")
                            .font(.caption.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(filterManager.adjustments.hasChanges ? Color.orange.opacity(0.25) : Color.white.opacity(0.08))
                    .foregroundColor(filterManager.adjustments.hasChanges ? .orange : .white)
                    .clipShape(Capsule())
                }

                Button {
                    filterManager.regional.isEnabled = true
                    showRegionalSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "line.3.horizontal.decrease.circle")
                        Text("تحديد منطقة")
                            .font(.caption.weight(.bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(filterManager.regional.hasChanges ? Color.orange.opacity(0.25) : Color.white.opacity(0.08))
                    .foregroundColor(filterManager.regional.hasChanges ? .orange : .white)
                    .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 10)
            .padding(.top, 8)

            if filterManager.selectedFilter != nil && hasMedia {
                HStack(spacing: 10) {
                    Text("الشدة")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.gray)

                    Slider(
                        value: Binding(
                            get: { filterManager.filterIntensity },
                            set: { newValue in filterManager.updateIntensity(newValue) }
                        ),
                        in: 0...1,
                        step: 0.01,
                        onEditingChanged: { editing in
                            filterManager.finishSliding(isEditing: editing)
                        }
                    )
                    .tint(.orange)

                    Text("\(Int(filterManager.filterIntensity * 100))%")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundColor(.white)
                        .frame(width: 40, alignment: .trailing)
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
        .background(Color(white: 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    if value.translation.height < -35 && abs(value.translation.height) > abs(value.translation.width) {
                        showAdjustmentsSheet = true
                    }
                }
        )
    }

    private func saveCurrentMedia(jpegQuality: CGFloat = 0.92) {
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
                saveFilteredImage(image, quality: jpegQuality, completion: finishWithMessage)
            } else {
                finishWithMessage("لا يوجد محتوى للحفظ.")
            }
        }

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
    }

    private func exportAndShareMedia(jpegQuality: CGFloat) {
        guard !isSaving else { return }
        isSaving = true

        if let videoURL = selectedVideo {
            let activeFilter = filterManager.selectedFilter
            let intensity = filterManager.filterIntensity
            let currentAdjustments = filterManager.adjustments
            let currentRegional = filterManager.regional

            let asset = AVURLAsset(url: videoURL)
            guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
                isSaving = false
                saveAlertMessage = "تعذر تجهيز الفيديو للمشاركة."
                showSaveAlert = true
                return
            }

            let outURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("AW_share_\(UUID().uuidString).mp4")
            try? FileManager.default.removeItem(at: outURL)
            exportSession.outputURL = outURL
            exportSession.outputFileType = .mp4
            exportSession.videoComposition = FilmFilterEngine.makeVideoComposition(
                for: asset,
                filter: activeFilter,
                intensity: intensity,
                adjustments: currentAdjustments,
                regional: currentRegional
            )

            exportSession.exportAsynchronously {
                DispatchQueue.main.async {
                    self.isSaving = false
                    if exportSession.status == .completed {
                        self.shareFileURL = outURL
                        self.showShareSheet = true
                    } else {
                        self.saveAlertMessage = "تعذر تصدير الفيديو."
                        self.showSaveAlert = true
                    }
                }
            }
        } else if let image = filterManager.filteredImage ?? selectedImage {
            DispatchQueue.global(qos: .userInitiated).async {
                guard let data = image.jpegData(compressionQuality: jpegQuality) else {
                    DispatchQueue.main.async {
                        self.isSaving = false
                        self.saveAlertMessage = "تعذر تجهيز الصورة."
                        self.showSaveAlert = true
                    }
                    return
                }
                let outURL = FileManager.default.temporaryDirectory
                    .appendingPathComponent("AW_share_\(UUID().uuidString).jpg")
                try? data.write(to: outURL)
                DispatchQueue.main.async {
                    self.isSaving = false
                    self.shareFileURL = outURL
                    self.showShareSheet = true
                }
            }
        } else {
            isSaving = false
        }
    }

    private func saveFilteredImage(_ image: UIImage, quality: CGFloat, completion: @escaping (String) -> Void) {
        isSaving = true
        DispatchQueue.global(qos: .userInitiated).async {
            guard let data = image.jpegData(compressionQuality: quality) else {
                completion("تعذر تجهيز الصورة للحفظ.")
                return
            }

            PHPhotoLibrary.shared().performChanges({
                let creationRequest = PHAssetCreationRequest.forAsset()
                creationRequest.addResource(with: .photo, data: data, options: nil)
            }) { success, error in
                if success {
                    completion("تم حفظ نسخة الصورة في الاستوديو بنجاح.")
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
        let currentRegional = filterManager.regional

        let hasFilter = activeFilter != nil && intensity > 0.001
        guard hasFilter || currentAdjustments.hasChanges || currentRegional.hasChanges else {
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
            adjustments: currentAdjustments,
            regional: currentRegional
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
                    adjustmentSlider(title: "الحدة", value: $adjustments.sharpness)
                    adjustmentSlider(title: "البياض", value: $adjustments.whites)
                    adjustmentSlider(title: "السواد", value: $adjustments.blacks)
                    adjustmentSlider(title: "التشبع", value: $adjustments.saturation)
                    adjustmentSlider(title: "الحيوية", value: $adjustments.vibrance)
                    adjustmentSlider(title: "الحرارة", value: $adjustments.temperature)
                }
                .padding(18)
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
                    .foregroundColor(.orange)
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
        .padding(12)
        .background(Color.white.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Regional Mask Sheet View (تحديد منطقة وتعديلها لحالها)
struct RegionalMaskSheetView: View {
    @Binding var regional: RegionalAdjustment
    let onChange: (RegionalAdjustment) -> Void
    let onReset: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    Toggle("تفعيل تعديل المنطقة المحددة", isOn: Binding(
                        get: { regional.isEnabled },
                        set: { val in
                            regional.isEnabled = val
                            onChange(regional)
                        }
                    ))
                    .tint(.orange)
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    Toggle("إظهار خط التحديد على الصورة", isOn: Binding(
                        get: { regional.showGuide },
                        set: { val in
                            regional.showGuide = val
                            onChange(regional)
                        }
                    ))
                    .tint(.orange)
                    .padding(12)
                    .background(Color.white.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    regionSlider(title: "موقع المنطقة (أعلى/أسفل)", value: $regional.positionY, range: 0.05...0.95)
                    regionSlider(title: "مساحة المنطقة", value: $regional.span, range: 0.12...0.80)
                    regionSlider(title: "نعومة الحواف", value: $regional.softness, range: 0.05...0.45)

                    Divider().background(Color.white.opacity(0.15))

                    regionSlider(title: "الحدة للمنطقة", value: $regional.sharpness, range: -1...1)
                    regionSlider(title: "الإضاءة للمنطقة", value: $regional.brightness, range: -1...1)
                    regionSlider(title: "التباين للمنطقة", value: $regional.contrast, range: -1...1)
                    regionSlider(title: "التشبع للمنطقة", value: $regional.saturation, range: -1...1)
                    regionSlider(title: "الحرارة للمنطقة", value: $regional.temperature, range: -1...1)
                }
                .padding(16)
            }
            .background(Color(white: 0.11).ignoresSafeArea())
            .navigationTitle("تحديد منطقة")
            .navigationBarTitleDisplay
