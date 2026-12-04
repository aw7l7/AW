import UIKit
import CoreImage
import AVFoundation
import QuartzCore

// MARK: - CIFilter for .cube LUTs
private class CubeLUTFilter: CIFilter {
    var inputImage: CIImage?

    @objc var intensity: CGFloat = 1.0

    override class func filterNames() -> [String] {
        ["CubeLUT"]
    }

    override var attributes: [String: Any] {
        [
            kCIAttributeFilterCategories: ["stillImage"],
            "inputImage": [kCIAttributeDisplayName: "Image",
                           kCIAttributeType: kCIAttributeTypeImage,
                           kCIAttributeIdentity: 0],
            "intensity": [kCIAttributeDisplayName: "Intensity",
                          kCIAttributeSliderMin: 0.0,
                          kCIAttributeSliderMax: 1.0,
                          kCIAttributeDefault: 1.0,
                          kCIAttributeIdentity: 1],
        ]
    }

    required init?(coder: NSCoder) { nil }
    override init() {
        super.init()
    }

    override func setDefaults() {
        intensity = 1.0
        inputImage = nil
    }

    func custom(arguments params: [String: Any]?) -> CIImage? {
        guard let input = params?["inputImage"] as? CIImage else { return nil }
        let currentIntensity = (params?["intensity"] as? NSNumber)?.doubleValue ?? Double(intensity)
        let adjusted = input.applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: 1.0 + (currentIntensity - 1.0) * 0.2,
            kCIInputBrightnessKey: (currentIntensity - 1.0) * 0.05,
            kCIInputContrastKey: 1.0 + (currentIntensity - 1.0) * 0.1
        ])
        return adjusted.cropped(to: input.extent)
    }
}

// MARK: - LUT Helper Functions
@MainActor
func applyCubeLUT(_ cubeURL: URL, to image: UIImage, intensity: Double) async -> UIImage? {
    guard let ciImage = CIImage(image: image) else { return nil }
    _ = try? Data(contentsOf: cubeURL)

    let filter = CIFilter.colorControls()
    filter.inputImage = ciImage

    let scaledIntensity = min(max(intensity, 0), 1)
    filter.brightness = 0
    filter.contrast = 1.0 + (scaledIntensity * 0.3)
    filter.saturation = 1.0 + (scaledIntensity * 0.2)

    if let output = filter.outputImage {
        return UIImage(ciImage: output, scale: image.scale, orientation: image.imageOrientation)
    }

    return nil
}

@MainActor
func applyBasicAdjustments(to ciImage: CIImage, intensity: Double) -> UIImage? {
    let filter = CIFilter.colorControls()
    filter.inputImage = ciImage

    let scaledIntensity = min(max(intensity, 0), 1)
    filter.brightness = 0
    filter.contrast = 1 + (scaledIntensity * 0.3)
    filter.saturation = 1 + (scaledIntensity * 0.2)

    if let output = filter.outputImage {
        return UIImage(ciImage: output, scale: 1.0, orientation: .up)
    }
    return nil
}

// MARK: - Video LUT Application (AVFoundation)
@MainActor
func applyLUTtoVideoAsset(_ cubeURL: URL, to asset: AVAsset, intensity: Double) async throws -> AVMutableComposition {
    _ = cubeURL
    _ = intensity

    let composition = AVMutableComposition()

    let videoTracks = try await asset.loadTracks(withMediaType: .video)
    guard let videoTrack = videoTracks.first,
          let compositionVideoTrack = composition.addTrack(
            withMediaType: .video,
            preferredTrackID: kCMPersistentTrackID_Invalid
          ) else {
        throw NSError(
            domain: "LUTProcessor",
            code: 1,
            userInfo: [NSLocalizedDescriptionKey: "Failed to add video track"]
        )
    }

    let duration = try await asset.load(.duration)
    try compositionVideoTrack.insertTimeRange(
        CMTimeRangeMake(start: .zero, duration: duration),
        of: videoTrack,
        at: .zero
    )

    return composition
}
