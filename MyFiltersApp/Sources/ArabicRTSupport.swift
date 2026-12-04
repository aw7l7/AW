import SwiftUI

// MARK: - RTL View Modifier
struct RTLViewModifier: ViewModifier {
    @Environment(\.readingDirection) var readingDirection

    func body(content: Content) -> some View {
        content
            .environment(\.layoutDirection, readingDirection == .rightToLeft ? .rightToLeft : .leftToRight)
    }
}

// MARK: - Button RTL Style
extension View {
    func rtlButtonStyle() -> some View {
        modifier(RTLButtonModifier())
    }
}

struct RTLButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .readingDirection(.rightToLeft)
    }
}

// MARK: - HStack RTL Support
extension HorizontalAlignment {
    enum AWHorizontalAlignment: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[.leading]
        }
    }
}

// MARK: - VStack RTL Support
extension VerticalAlignment {
    enum AWVerticalAlignment: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat {
            context[.top]
        }
    }
}    }
}
