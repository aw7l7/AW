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
            hs.highlightAmount = Float(max(0.0, min(1.5, 1.
