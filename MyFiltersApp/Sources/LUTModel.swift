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


