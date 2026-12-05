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
        return extractColorCubeData(from: cgImage,