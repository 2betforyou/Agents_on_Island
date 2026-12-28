import Foundation
import Darwin

enum MacDisplayHardware {
    // Apple model list: https://support.apple.com/en-us/108052
    static func hasDynamicIsland(model: String, builtIn: Bool) -> Bool {
        builtIn && ["Mac17,10", "Mac17,11", "Mac17,12", "Mac17,13"].contains(model)
    }

    static let modelIdentifier: String = {
        var length = 0
        guard sysctlbyname("hw.model", nil, &length, nil, 0) == 0, length > 0 else { return "" }
        var bytes = [CChar](repeating: 0, count: length)
        guard sysctlbyname("hw.model", &bytes, &length, nil, 0) == 0 else { return "" }
        return String(cString: bytes)
    }()
}

/// Shared dimensions for the floating surface, its host window, and pointer tracking.
enum IslandMetrics {
    static let shadowInset: CGFloat = 16
    static let compactHeight: CGFloat = 28
    static let compactGap: CGFloat = 12
    // Approx. 100×40 in Apple's iPhone 18 Pro product image; not a published hardware measurement.
    static let mockCameraAspect: CGFloat = 2.5
    static let mockCameraWidth = compactHeight * mockCameraAspect
    static let expandedRadius: CGFloat = 26
}

enum IslandGeometry {
    /// Join a physical notch at the screen edge; float in the menu-bar band elsewhere.
    static func topEdge(screen: CGRect, visible: CGRect, safeAreaTop: CGFloat) -> CGFloat {
        // On built-in notched screens the surface joins the camera housing at the top edge.
        if safeAreaTop > 0 { return screen.maxY }
        let menuHeight = max(30, safeAreaTop, screen.maxY - visible.maxY)
        return screen.maxY - max(0, (menuHeight - IslandMetrics.compactHeight) / 2)
    }
    static func surfaceFrame(screen: CGRect, visible: CGRect, safeAreaTop: CGFloat, size: CGSize) -> CGRect {
        CGRect(x: screen.midX - size.width / 2,
               y: topEdge(screen: screen, visible: visible, safeAreaTop: safeAreaTop) - size.height,
               width: size.width, height: size.height)
    }
    static func hostFrame(screen: CGRect, visible: CGRect, safeAreaTop: CGFloat, content: CGSize) -> CGRect {
        surfaceFrame(screen: screen, visible: visible, safeAreaTop: safeAreaTop, size: content)
            .insetBy(dx: -IslandMetrics.shadowInset, dy: -IslandMetrics.shadowInset)
    }
}
