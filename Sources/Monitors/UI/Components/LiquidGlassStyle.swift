import SwiftUI

extension View {
    /// Applies Liquid Glass on macOS 26+ and falls back to native macOS material on earlier releases.
    @ViewBuilder
    func appleGlassSurface<S: Shape>(in shape: S, interactive: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: shape)
            } else {
                self.glassEffect(.regular, in: shape)
            }
        } else {
            self.background(.regularMaterial, in: shape)
        }
    }
}
