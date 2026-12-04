import Foundation
import CoreImage
import UIKit

// MARK: - Filter Models
enum FilterCategory: String, CaseIterable, Identifiable {
    case original = "أصلي"
    case darkroom = "دارك روم"
    case cinematic = "سينمائي"

    var id: String { rawValue }

    var arabic: String {
        switch self {
        case .original: return "أصلي"
        case .darkroom: return "دارك روم"
        case .cinematic: return "سينمائي"
        }
    }
}

enum BuiltInFilter: String, CaseIterable, Identifiable {
    case a100 = "A100"
    case a110 = "A110"
    case a200 = "A200"

    var id: String { rawValue }

    var arabic: String {
        switch self {
        case .a100: return "A100"
        case .a110: return "A110"
        case .a200: return "A200"
        }
    }

    var ciFilter: String {
        switch self {
        case .a100: return "A100_Warm"
        case .a110: return "A110_Cool"
        case .a200: return "A200_Cinematic"
        }
    }

    var kernelName: String {
        switch self {
        case .a100: return "a100_lut"
        case .a110: return "a110_lut"
        case .a200: return "a200_lut"
        }
    }
}
