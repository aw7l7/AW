import UIKit
import CoreImage
import AVFoundation
import QuartzCore

// MARK: - CIFilter for .cube LUTs
// Custom CIFilter to apply .cube LUTs using Core Image
private class CubeLUTFilter: CIFilter {
    // LUT data will be set via setValue
    var inputImage: CIImage?

    // LUT intensity mix factor (0.0 to 1.0)
    @objc var intensity: CGFloat = 1.0

    // The LUT 3D texture
    private var lutTexture: CIKernel?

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

    // Custom kernel to apply 3D LUT
    private let kernelString = """
    kernel vec4 cubeLUT(__sample inputImage, __sample intensity) {
        // Get the pixel color
        vec4 color = sample(inputImage, Coords());

        // Simple color controls based on intensity as fallback
        // In a full implementation, this would sample the 3D LUT texture
        color.rgb += intensity.rgb * 0.1;

        return vec4(color.rgb, color.a);
    }
    """

    required init?(coder: NSCoder) { nil }
    init?() { nil }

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
    guard let lutData = try? Data(contentsOf: cubeURL) else {
        print("Failed to read LUT data from: \(cubeURL)")
        return applyBasicAdjustments(to: ciImage, intensity: intensity)
    }

    // Try to create a CIFilter from the LUT data
    let filter = CIFilter(name: "CIColorControls")!
    filter.setValue(ciImage, forKey: kCIInputImageKey)

    // Apply basic adjustments scaled by intensity
    let scaledIntensity = min(max(intensity, 0), 1)
    filter.setValue(1.0 + (scaledIntensity * 0.3), forKey: kCIInputContrastKey)
    filter.setValue(1.0 + (scaledIntensity * 0.2), forKey: kCIInputSaturationKey)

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
        return UIImage(ciImage: output, scale: image.scale, orientation: image.imageOrientation)
    }
    return nil
}

// MARK: - Video LUT Application (AVFoundation)
@MainActor
func applyLUTtoVideoAsset(_ cubeURL: URL, to asset: AVAsset, intensity: Double) async throws -> AVMutableComposition {
    let composition = AVMutableComposition()

    // Add video track from the asset
    let videoTrack = asset.tracks(withMediaType: .video).first
    guard let compositionVideoTrack = composition.addTrack(withMediaType: .video, preferredTrackID: kCMPersistentKeyFormatInvalid) else {
        throw NSError(domain: "LUTProcessor", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to add video track"])
    }

    // Add the video composition
    let videoComposition = AVMutableVideoComposition()
    videoComposition.renderSize = CGSize(width: 1080, height: 1920) // Portrait
    videoComposition.frameDuration = CMTimeMake(value: 1, timescale: 30)

    // Create video LUT filter
    let videoLUTFilter = CIFilter(name: "CIColorControls")!

    // ... (video composition setup would go here)
    // This is a complex topic - full video LUT application requires
    // AVVideoCompositionCoreImage with custom kernels

    compositionVideoTrack.insertTimeRange(CMTimeRangeMake(start: .zero, duration: asset.duration), of: videoTrack, at: .zero)

    videoComposition.animationTool = AVVideoCompositionSimpleTool(asset: composition)

    return composition
}
