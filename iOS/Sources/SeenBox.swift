import SwiftUI

/// The one box every typed field stands in: seen when empty, by day and by night, on Mac, iPhone and iPad.
/// (Apple's `.roundedBorder` almost disappears at night, and a field in a grouped form on the Mac has no frame at all.)
/// The box's edge belongs to the field: a tap or click there starts typing too.
struct SeenBox: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @FocusState private var typing: Bool
    func body(content: Content) -> some View {
        content
            .focused($typing)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background {
                RoundedRectangle(cornerRadius: 7).fill(scheme == .dark ? Color.white.opacity(0.10) : Color.white)
                    .contentShape(Rectangle()).onTapGesture { typing = true }
                    .accessibilityHidden(true)
            }
            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.primary.opacity(scheme == .dark ? 0.38 : 0.28)).allowsHitTesting(false))
    }
}

struct SeenFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View { configuration.textFieldStyle(.plain).modifier(SeenBox()) }
}

extension TextFieldStyle where Self == SeenFieldStyle {
    /// TextField and SecureField; for a TextEditor use `.scrollContentBackground(.hidden).modifier(SeenBox())`.
    static var seen: SeenFieldStyle { SeenFieldStyle() }
}
