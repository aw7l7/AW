import SwiftUI

struct RTLButtonModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .multilineTextAlignment(.trailing)
    }
}

extension View {
    func rtlButtonStyle() -> some View {
        modifier(RTLButtonModifier())
    }
}
