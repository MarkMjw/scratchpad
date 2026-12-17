/// A visible pad should be brought forward until it owns keyboard focus.
public enum WindowAction: Equatable {
    case hide
    case showAndFocus

    public static func forShortcut(isVisible: Bool, isKeyWindow: Bool) -> WindowAction {
        isVisible && isKeyWindow ? .hide : .showAndFocus
    }
}
