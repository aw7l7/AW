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
}
