import PhotosUI
import SwiftUI
import Photos
import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import UniformTypeIdentifiers

// MARK: - Manual Adjustments Model
struct ImageAdjustments: Equatable {
    var whites: Double = 0.0        // -1.0 ... 1.0
    var blacks: Double = 0.0        // -1.0 ... 1.0
    var saturation: Double = 0.0    // -1.0 ... 1.0
    var vibrance: Double = 0.0      // -1.0 ... 1.0
    var temperature: Double = 0.0   // -1.0 ... 1.0

    var isDefault: Bool {
        abs(whites) < 0.001 &&
        abs(blacks) < 0.001 &&
        abs(saturation) < 0.001 &&
        abs(vibrance) < 0.001 &&
        abs(temperature) < 0.001
    }
}

enum AdjustmentParameter: String, CaseIterable, Identifiable {
    case whites
    case blacks
    case saturation
    case vibrance
    case temperature

    var id: String { rawValue }

    var title: String {
        switch self {
        case .whites: return "Whites"
        case .blacks: return "Blacks"
        case .saturation: return "Saturation"
        case .vibrance: return "Vibrance"
        case .temperature: return "Temp"
        }
    }

    var systemImage: String {
        switch self {
        case .whites: return "sun.max"
        case .blacks: return "circle.lefthalf.filled"
        case .saturation: return "drop.halffilled"
        case .vibrance: return "sparkles"
        case .temperature: return "thermometer.medium"
        }
    }
}

// MARK: - Film Filter Engine (Fast Preview + Full Export)
enum FilmFilterEngine {
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private static let cachedStreetCarCubeData: Data? = {
        guard let url = Bundle.main.url(forResource: "street_car_lut", withExtension: "png"),
              let uiImage = UIImage(contentsOfFile: url.path),
              let cgImage = uiImage.cgImage else {
            return nil
        }
        return extractColorCubeData(from: cgImage, cubeDimension: 64)
    }()
}

enum ExtraFilmFilter: String, CaseIterable, Identifiable {
    case warmFilm
    case balancedCinema
    case moodyCool
    case goldenHour
    case tealAndOrange
    case vintagePortra
    case crispBW
    case matteFilm
    case nordicMinimal
    case vibrantPop
    case redSplash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .warmFilm: return "Warm Film"
        case .balancedCinema: return "Balanced Cinema"
        case .moodyCool: return "Moody Cool"
        case .goldenHour: return "Golden Hour"
        case .tealAndOrange: return "Teal & Orange"
        case .vintagePortra: return "Vintage Portra"
        case .crispBW: return "Crisp B&W"
        case .matteFilm: return "Matte Film"
        case .nordicMinimal: return "Nordic Minimal"
        case .vibrantPop: return "Vibrant Pop"
        case .redSplash: return "Red Splash"
        }
    }
}

extension FilmFilterEngine {
    private static let redSplashKernel: CIColorKernel? = {
        let source = """
        kernel vec4 redSplashMask(__sample s, float threshold, float softness) {
            float r = s.r;
            float g = s.g;
            float b = s.b;

            float maxGB = max(g, b);
            float redness = r - maxGB;
            float satBoost = smoothstep(0.12, 0.35, r - min(g, b));
            float mask = smoothstep(threshold, threshold + softness, redness) * satBoost;

            return vec4(mask, mask, mask, 1.0);
        }
        """
        return CIColorKernel(source: source)
    }()

    static func applyExtraFilter(
        _ filter: ExtraFilmFilter,
        to source: CIImage,
        intensity: Double = 1.0
    ) -> CIImage {
        let extent = source.extent
        let clamped = max(0.0, min(1.0, intensity))
        guard !extent.isEmpty, clamped > 0.001 else { return source }

        let working = source.clampedToExtent()
        let styled: CIImage

        switch filter {
        case .warmFilm:
            styled = working
                .applyingFilter("CITemperatureAndTint", parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 5400, y: 8)
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 1.08,
                    kCIInputContrastKey: 1.04,
                    kCIInputBrightnessKey: 0.02
                ])

        case .balancedCinema:
            styled = working
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 1.04,
                    kCIInputContrastKey: 1.12,
                    kCIInputBrightnessKey: 0.0
                ])

        case .moodyCool:
            styled = working
                .applyingFilter("CITemperatureAndTint", parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 7600, y: -6)
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 0.90,
                    kCIInputContrastKey: 1.14,
                    kCIInputBrightnessKey: -0.02
                ])

        case .goldenHour:
            styled = working
                .applyingFilter("CITemperatureAndTint", parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 5000, y: 12)
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 1.18,
                    kCIInputContrastKey: 1.06,
                    kCIInputBrightnessKey: 0.04
                ])

        case .tealAndOrange:
            styled = working
                .applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": CIVector(x: 1.12, y: 0.04, z: -0.04, w: 0),
                    "inputGVector": CIVector(x: 0.02, y: 1.02, z: 0.05, w: 0),
                    "inputBVector": CIVector(x: -0.05, y: 0.06, z: 1.14, w: 0),
                    "inputBiasVector": CIVector(x: 0.01, y: 0.0, z: 0.02, w: 0)
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 1.12,
                    kCIInputContrastKey: 1.10
                ])

        case .vintagePortra:
            styled = working
                .applyingFilter("CITemperatureAndTint", parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 5600, y: 6)
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 0.92,
                    kCIInputContrastKey: 0.94,
                    kCIInputBrightnessKey: 0.03
                ])
                .applyingFilter("CIToneCurve", parameters: [
                    "inputPoint0": CIVector(x: 0.0, y: 0.06),
                    "inputPoint1": CIVector(x: 0.25, y: 0.27),
                    "inputPoint2": CIVector(x: 0.5, y: 0.52),
                    "inputPoint3": CIVector(x: 0.75, y: 0.77),
                    "inputPoint4": CIVector(x: 1.0, y: 0.96)
                ])

        case .crispBW:
            styled = working
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 0.0,
                    kCIInputContrastKey: 1.28,
                    kCIInputBrightnessKey: 0.01
                ])

        case .matteFilm:
            styled = working
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 0.90,
                    kCIInputContrastKey: 0.90,
                    kCIInputBrightnessKey: 0.02
                ])
                .applyingFilter("CIToneCurve", parameters: [
                    "inputPoint0": CIVector(x: 0.0, y: 0.09),
                    "inputPoint1": CIVector(x: 0.25, y: 0.28),
                    "inputPoint2": CIVector(x: 0.5, y: 0.50),
                    "inputPoint3": CIVector(x: 0.75, y: 0.73),
                    "inputPoint4": CIVector(x: 1.0, y: 0.93)
                ])

        case .nordicMinimal:
            styled = working
                .applyingFilter("CITemperatureAndTint", parameters: [
                    "inputNeutral": CIVector(x: 6500, y: 0),
                    "inputTargetNeutral": CIVector(x: 7400, y: -4)
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 0.78,
                    kCIInputContrastKey: 1.04,
                    kCIInputBrightnessKey: 0.04
                ])

        case .vibrantPop:
            styled = working
                .applyingFilter("CIVibrance", parameters: [
                    "inputAmount": 0.45
                ])
                .applyingFilter("CIColorControls", parameters: [
                    kCIInputSaturationKey: 1.10,
                    kCIInputContrastKey: 1.08
                ])

        case .redSplash:
            let bw = working.applyingFilter("CIColorControls", parameters: [
                kCIInputSaturationKey: 0.0,
                kCIInputContrastKey: 1.06
            ])
            if let kernel = redSplashKernel,
               let mask = kernel.apply(
                   extent: working.extent,
                   arguments: [working, Float(0.14), Float(0.16)]
               ) {
                styled = working
                    .applyingFilter("CIBlendWithMask", parameters: [
                        kCIInputBackgroundImageKey: bw,
                        kCIInputMaskImageKey: mask
                    ])
            } else {
                styled = bw
            }
        }

        let dissolved = working
            .applyingFilter("CIDissolveTransition", parameters: [
                kCIInputImageKey: working,
                kCIInputTargetImageKey: styled.clampedToExtent(),
                kCIInputTimeKey: Float(clamped)
            ])

        return dissolved.cropped(to: extent)
    }

    static func applyAdjustments(_ adjustments: ImageAdjustments, to source: CIImage) -> CIImage {
        guard !adjustments.isDefault, !source.extent.isEmpty else { return source }
        let extent = source.extent
        var current = source.clampedToExtent()

        if abs(adjustments.temperature) > 0.001 {
            let targetTemp = 6500.0 - (adjustments.temperature * 2000.0)
            current = current.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: 6500, y: 0),
                "inputTargetNeutral": CIVector(x: targetTemp, y: 0)
            ])
        }

        if abs(adjustments.vibrance) > 0.001 {
            current = current.applyingFilter("CIVibrance", parameters: [
                "inputAmount": adjustments.vibrance
            ])
        }

        if abs(adjustments.saturation) > 0.001 || abs(adjustments.whites) > 0.001 {
            let sat = max(0.0, 1.0 + adjustments.saturation)
            let bright = adjustments.whites * 0.12
            current = current.applyingFilter("CIColorControls", parameters: [
                kCIInputSaturationKey: sat,
                kCIInputBrightnessKey: bright,
                kCIInputContrastKey: 1.0
            ])
        }

        if abs(adjustments.blacks) > 0.001 || abs(adjustments.whites) > 0.001 {
            let blackLift = max(0.0, adjustments.blacks * 0.12)
            let whiteCeiling = min(1.0, 1.0 + (adjustments.whites * 0.08))
            current = current.applyingFilter("CIToneCurve", parameters: [
                "inputPoint0": CIVector(x: 0.0, y: blackLift),
                "inputPoint1": CIVector(x: 0.25, y: 0.25 + (adjustments.blacks * 0.05)),
                "inputPoint2": CIVector(x: 0.5, y: 0.5),
                "inputPoint3": CIVector(x: 0.75, y: 0.75 + (adjustments.whites * 0.04)),
                "inputPoint4": CIVector(x: 1.0, y: whiteCeiling)
            ])
        }

        return current.cropped(to: extent)
    }
}

// MARK: - Filter Manager
@MainActor
final class FilterManager: ObservableObject {
    @Published var selectedFilter: ExtraFilmFilter? = .warmFilm
    @Published var filterIntensity: Double = 0.85
    @Published var adjustments = ImageAdjustments()
    @Published var selectedParameter: AdjustmentParameter = .whites
    @Published var selectedPhotoItem: PhotosPickerItem? = nil
    @Published var originalImage: UIImage? = nil
    @Published var previewImage: UIImage? = nil
    @Published var saveMessage: String? = nil
    func loadPhoto(from item: PhotosPickerItem?) async {
        guard let item else { return }
        if let data = try? await item.loadTransferable(type: Data.self),
           let uiImage = UIImage(data: data) {
            self.originalImage = uiImage
            self.renderPreview()
        }
    }

    func renderPreview() {
        guard let baseUIImage = originalImage else {
            self.previewImage = nil
            return
        }

        let sourceCI = CIImage(image: baseUIImage) ?? CIImage(extent: CGRect(origin: .zero, size: baseUIImage.size))
        var result = sourceCI

        if let filter = selectedFilter {
            result = FilmFilterEngine.applyExtraFilter(filter, to: result, intensity: filterIntensity)
        }

        result = FilmFilterEngine.applyAdjustments(adjustments, to: result)

        if let cgImage = FilmFilterEngine.ciContext.createCGImage(result, from: result.extent) {
            self.previewImage = UIImage(cgImage: cgImage, scale: baseUIImage.scale, orientation: baseUIImage.imageOrientation)
        }
    }

    func resetAll() {
        selectedFilter = nil
        filterIntensity = 0.85
        adjustments = ImageAdjustments()
        renderPreview()
    }

    func saveProcessedImage() {
        guard let imageToSave = previewImage ?? originalImage else { return }
        UIImageWriteToSavedPhotosAlbum(imageToSave, nil, nil, nil)
        saveMessage = "تم حفظ الصورة في الألبوم"
    }
}

// MARK: - Main View
struct ContentView: View {
    @EnvironmentObject var filterManager: FilterManager

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.black.opacity(0.08))

                    if let image = filterManager.previewImage ?? filterManager.originalImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                            Text("اختر صورة لتطبيق الفلاتر")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxHeight: 340)
                .padding(.horizontal)

                if filterManager.selectedFilter != nil {
                    VStack(spacing: 4) {
                        HStack {
                            Text("شدة الفلتر")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(Int(filterManager.filterIntensity * 100))%")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $filterManager.filterIntensity, in: 0...1)
                            .onChange(of: filterManager.filterIntensity) { _ in
                                filterManager.renderPreview()
                            }
                    }
                    .padding(.horizontal)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(ExtraFilmFilter.allCases) { filter in
                            let isSelected = filterManager.selectedFilter == filter
                            Button {
                                filterManager.selectedFilter = isSelected ? nil : filter
                                filterManager.renderPreview()
                            } label: {
                                Text(filter.title)
                                    .font(.footnote.weight(isSelected ? .semibold : .regular))
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15))
                                    .foregroundStyle(isSelected ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal)
                }

                HStack(spacing: 12) {
                    PhotosPicker(selection: $filterManager.selectedPhotoItem, matching: .images) {
                        Label("صورة", systemImage: "photo")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)

                    Button(role: .destructive) {
                        filterManager.resetAll()
                    } label: {
                        Label("إعادة", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        filterManager.saveProcessedImage()
                    } label: {
                        Label("حفظ", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.bordered)
                    .disabled(filterManager.previewImage == nil && filterManager.originalImage == nil)
                }
                .padding(.horizontal)

                if let msg = filterManager.saveMessage {
                    Text(msg)
                        .font(.footnote)
                        .foregroundStyle(.green)
                }

                Spacer(minLength: 4)
            }
            .navigationTitle("MyFiltersApp")
            .onChange(of: filterManager.selectedPhotoItem) { newItem in
                Task {
                    await filterManager.loadPhoto(from: newItem)
                }
            }
        }
    }
}
