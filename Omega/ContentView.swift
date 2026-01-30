import SwiftUI
import MetalKit

struct ContentView: View {
    @State private var renderer: Renderer? = nil
    @State private var lastTranslation: CGSize = .zero
    
    var body: some View {
        MetalImageView(imageName: "histo", renderer: $renderer)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Handle Scroll Wheel for ZoomingExtra
            .onContinuousHover { _ in } // Encourages view to stay active
            .onAppear {
                // Focus handling or initial setups
            }
            .gesture(
                // Use Magnification for trackpad zoom
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let deltaWidth = Float(value.translation.width - lastTranslation.width)
                        let deltaHeight = Float(value.translation.height - lastTranslation.height)
                        let sensitivity: Float = 0.002
                        let dx = deltaWidth * sensitivity
                        let dy = -deltaHeight * sensitivity
                        
                        renderer?.panX(dx, y: dy)
                        lastTranslation = value.translation
                    }
                    .onEnded { _ in
                        lastTranslation = .zero
                    }
            )
            .onCommand(#selector(NSResponder.scrollWheel(with:))) {
                // Real-world apps usuaally subclass MTKView to override the scrollWheel
            }
    }
}

#Preview {
    ContentView()
}
