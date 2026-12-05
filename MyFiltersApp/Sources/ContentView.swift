import SwiftUI
import PhotosUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers
import Combine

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
    var positionY: Double = 0.35
    var span: Double = 0.32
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

// MARK: - Filter Manager
@MainActor
final class FilterManager: ObservableObject {
    @Published var selectedFilter: BuiltInFilter? = .a100
    @Published var intensity: Double = 0.85
    @Published var adjustments = ImageAdjustments()
    @Published var regional = RegionalAdjustment()
    @Published var showBeforeAfter: Bool = false

    func resetAll() {
        selectedFilter = nil
        intensity = 0.85
        adjustments = ImageAdjustments()
        regional = RegionalAdjustment()
        showBeforeAfter = false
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

    private static func applyWarmFilm(to image: CIImage) -> CIImage {
        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = image
        temp.neutral = CIVector(x: 7400, y: 0)
        temp.targetNeutral = CIVector(x: 6500, y: 0)

        let controls = CIFilter.colorControls()
        controls.inputImage = temp.outputImage ?? image
        controls.saturation = 1.08
        controls.brightness = 0.02
        controls.contrast = 1.05
        return controls.outputImage ?? image
    }

    private static func applyBalancedCinema(to image: CIImage) -> CIImage {
        let hs = CIFilter.highlightShadowAdjust()
        hs.inputImage = image
        hs.highlightAmount = 0.9
        hs.shadowAmount = 1.12

        let controls = CIFilter.colorControls()
        controls.inputImage = hs.outputImage ?? image
        controls.saturation = 1.03
        controls.contrast = 1.08
        return controls.outputImage ?? image
    }

    private static func applyMoodyCool(to image: CIImage) -> CIImage {
        let temp = CIFilter.temperatureAndTint()
        temp.inputImage = image
        temp.neutral = CIVector(x: 5400, y: 0)
        temp.targetNeutral = CIVector(x: 6500, y: 0)

        let controls = CIFilter.colorControls()
        controls.inputImage = temp.outputImage ?? image
        controls.saturation = 0.92
        controls.brightness = -0.02
        controls.contrast = 1.1
        return controls.outputImage ?? image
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
            let color = CIFilter.colorControls()
            color.inputImage = regionStyled
            color.brightness = Float(max(-0.5, min(0.5, regional.brightness)))
            color.contrast = Float(max(0.4, min(1.8, 1.0 + regional.contrast)))
            color.saturation = Float(max(0.0, min(2.2, 1.0 + regional.saturation)))
            regionStyled = color.outputImage ?? regionStyled
        }

        if abs(regional.sharpness) > 0.001 {
            let sharp = CIFilter.sharpenLuminance()
            sharp.inputImage = regionStyled
            sharp.sharpness = Float(max(0.0, min(2.0, (regional.sharpness + 1.0) * 0.9)))
            regionStyled = sharp.outputImage ?? regionStyled
        }

        let mask = makeHorizontalBandMask(regional: regional, extent: extent)
        let blend = CIFilter.blendWithMask()
        blend.inputImage = regionStyled
        blend.backgroundImage = image
        blend.maskImage = mask
        return blend.outputImage ?? image
    }

    private static func makeHorizontalBandMask(regional: RegionalAdjustment, extent: CGRect) -> CIImage {
        let height = max(extent.height, 1.0)
        let centerY = extent.minY + (1.0 - max(0.0, min(1.0, regional.positionY))) * height
        let halfSpan = max(0.02, regional.span * 0.5) * height
        let feather = max(1.0, regional.softness * height)

        let gradient = CIFilter.linearGradient()
        gradient.point0 = CGPoint(x: extent.midX, y: centerY - halfSpan - feather)
        gradient.color0 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)
        gradient.point1 = CGPoint(x: extent.midX, y: centerY - halfSpan)
        gradient.color1 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)

        let topGradient = CIFilter.linearGradient()
        topGradient.point0 = CGPoint(x: extent.midX, y: centerY + halfSpan)
        topGradient.color0 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)
        topGradient.point1 = CGPoint(x: extent.midX, y: centerY + halfSpan + feather)
        topGradient.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)

        let bottomMask = (gradient.outputImage ?? CIImage(color: .white)).cropped(to: extent)
        let topMask = (topGradient.outputImage ?? CIImage(color: .white)).cropped(to: extent)

        let multiply = CIFilter.multiplyCompositing()
        multiply.inputImage = bottomMask
        multiply.backgroundImage = topMask
        return (multiply.outputImage ?? bottomMask).cropped(to: extent)
    }
}

// MARK: - Main View
struct ContentView: View {
    @EnvironmentObject private var filterManager: FilterManager
    @State private var selectedItem: PhotosPickerItem?
    @State private var originalImage: UIImage?
    @State private var previewImage: UIImage?
    @State private var activeTab: EditorTab = .filters
    @State private var isExporting = false
    @State private var statusMessage: String?

    private enum EditorTab: String, CaseIterable {
        case filters = "Filters"
        case adjustments = "Adjust"
        case regional = "Regional"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                imagePreviewArea

                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                pickerBar

                tabSelector

                switch activeTab {
                case .filters:
                    filtersPanel
                case .adjustments:
                    adjustmentsPanel
                case .regional:
                    regionalPanel
                }
            }
            .padding()
            .navigationTitle("AW Studio")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") {
                        filterManager.resetAll()
                        renderPreview()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        exportFilteredImage()
                    } label: {
                        if isExporting {
                            ProgressView()
                        } else {
                            Label("Save", systemImage: "square.and.arrow.down")
                        }
                    }
                    .disabled(originalImage == nil || isExporting)
                }
            }
            .onChange(of: selectedItem) { newItem in
                Task { await loadSelectedPhoto(from: newItem) }
            }
            .onChange(of: filterManager.selectedFilter) { _ in renderPreview() }
            .onChange(of: filterManager.intensity) { _ in renderPreview() }
            .onChange(of: filterManager.adjustments) { _ in renderPreview() }
            .onChange(of: filterManager.regional) { _ in renderPreview() }
            .onAppear {
                if originalImage == nil {
                    originalImage = makeSampleImage()
                    renderPreview()
                }
            }
        }
    }

    private var imagePreviewArea: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.secondarySystemBackground))

            if let displayed = filterManager.showBeforeAfter ? originalImage : (previewImage ?? originalImage) {
                Image(uiImage: displayed)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                Text("Select a photo to begin")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxHeight: 340)
        .onLongPressGesture(minimumDuration: 0.05, pressing: { pressing in
            filterManager.showBeforeAfter = pressing
        }, perform: {})
    }

    private var pickerBar: some View {
        HStack {
            PhotosPicker(selection: $selectedItem, matching: .images) {
                Label("Choose Photo", systemImage: "photo.on.rectangle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)

            Button {
                filterManager.showBeforeAfter.toggle()
            } label: {
                Label(filterManager.showBeforeAfter ? "After" : "Before", systemImage: "eye")
            }
            .buttonStyle(.bordered)
            .disabled(originalImage == nil)
        }
    }

    private var tabSelector: some View {
        Picker("Mode", selection: $activeTab) {
            ForEach(EditorTab.allCases, id: \.self) { tab in
                Text(tab.rawValue).tag(tab)
            }
        }
        .pickerStyle(.segmented)
    }

    private var filtersPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                filterChip(title: "None", filter: nil)
                ForEach(BuiltInFilter.allCases, id: \.self) { item in
                    filterChip(title: item.rawValue.uppercased(), filter: item)
                }
            }

            sliderRow(title: "Intensity", value: $filterManager.intensity, range: 0...1)
        }
    }

    private func filterChip(title: String, filter: BuiltInFilter?) -> some View {
        let isSelected = filterManager.selectedFilter == filter
        return Button(title) {
            filterManager.selectedFilter = filter
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground))
        .foregroundStyle(isSelected ? .white : .primary)
        .clipShape(Capsule())
    }

    private var adjustmentsPanel: some View {
        ScrollView {
            VStack(spacing: 8) {
                sliderRow(title: "Temperature", value: $filterManager.adjustments.temperature, range: -1...1)
                sliderRow(title: "Saturation", value: $filterManager.adjustments.saturation, range: -1...1)
                sliderRow(title: "Vibrance", value: $filterManager.adjustments.vibrance, range: -1...1)
                sliderRow(title: "Whites", value: $filterManager.adjustments.whites, range: -1...1)
                sliderRow(title: "Blacks", value: $filterManager.adjustments.blacks, range: -1...1)
                sliderRow(title: "Sharpness", value: $filterManager.adjustments.sharpness, range: -1...1)
            }
        }
    }

    private var regionalPanel: some View {
        ScrollView {
            VStack(spacing: 8) {
                Toggle("Enable Regional Mask", isOn: $filterManager.regional.isEnabled)
                sliderRow(title: "Position Y", value: $filterManager.regional.positionY, range: 0...1)
                sliderRow(title: "Band Span", value: $filterManager.regional.span, range: 0.05...1)
                sliderRow(title: "Edge Softness", value: $filterManager.regional.softness, range: 0.01...0.5)
                sliderRow(title: "Brightness", value: $filterManager.regional.brightness, range: -0.5...0.5)
                sliderRow(title: "Contrast", value: $filterManager.regional.contrast, range: -0.6...0.8)
                sliderRow(title: "Regional Temp", value: $filterManager.regional.temperature, range: -1...1)
            }
        }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title)
                .font(.footnote)
                .frame(width: 105, alignment: .leading)
            Slider(value: value, in: range)
            Text(String(format: "%.2f", value.wrappedValue))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
        }
    }

    private func loadSelectedPhoto(from item: PhotosPickerItem?) async {
        guard let item else { return }
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                originalImage = image
                statusMessage = nil
                renderPreview()
            }
        } catch {
            statusMessage = "Failed to load image: \(error.localizedDescription)"
        }
    }

    private func renderPreview() {
        guard let sourceUIImage = originalImage else {
            previewImage = nil
            return
        }

        let baseCI: CIImage?
        if let cg = sourceUIImage.cgImage {
            baseCI = CIImage(cgImage: cg)
        } else {
            baseCI = CIImage(image: sourceUIImage)
        }

        guard let ciInput = baseCI else { return }

        let outputCI = FilmFilterEngine.apply(
            to: ciInput,
            filter: filterManager.selectedFilter,
            intensity: filterManager.intensity,
            adjustments: filterManager.adjustments,
            regional: filterManager.regional
        )

        if let outCG = FilmFilterEngine.ciContext.createCGImage(outputCI, from: outputCI.extent) {
            previewImage = UIImage(cgImage: outCG, scale: sourceUIImage.scale, orientation: sourceUIImage.imageOrientation)
        }
    }

    private func exportFilteredImage() {
        guard let img = previewImage ?? originalImage else { return }
        isExporting = true
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            Task { @MainActor in
                defer { isExporting = false }
                guard status == .authorized || status == .limited else {
                    statusMessage = "Photo library permission denied."
                    return
                }
                PHPhotoLibrary.shared().performChanges({
                    PHAssetChangeRequest.creationRequestForAsset(from: img)
                }) { success, error in
                    Task { @MainActor in
                        if success {
                            statusMessage = "Saved to Photos."
                        } else {
                            statusMessage = error?.localizedDescription ?? "Save failed."
                        }
                    }
                }
            }
        }
    }

    private func makeSampleImage() -> UIImage {
        let size = CGSize(width: 900, height: 600)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            let colors = [UIColor.systemTeal.cgColor, UIColor.systemOrange.cgColor]
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [])
            }
            ctx.cgContext.setFillColor(UIColor.black.withAlphaComponent(0.25).cgColor)
            ctx.cgContext.fill(CGRect(x: 0, y: size.height * 0.65, width: size.width, height: size.height * 0.35))
        }
    }
}
