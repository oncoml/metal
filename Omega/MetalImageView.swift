import SwiftUI
import MetalKit

struct MetalImageView: NSViewRepresentable {
    typealias NSViewType = MTKView
    let imageName: String
    @Binding var renderer: Renderer?
    
    func makeNSView(context: Context) -> MTKView {
        let mtkView = OSDMTKView()
        
        // Use for Metal high-DPI support
        mtkView.autoResizeDrawable = true
        
        // Continuous rendering for smooth zoom/pan
        mtkView.isPaused = false
        mtkView.enableSetNeedsDisplay = false
        
        let newRenderer = Renderer(metalKitView: mtkView, imageName: imageName)
        mtkView.delegate = newRenderer
        
        // Set up the scroll callback
        mtkView.onScroll = { event in
            let location = mtkView.convert(event.locationInWindow, from: nil)
            let size = mtkView.bounds.size
            
            let scale = mtkView.window?.backingScaleFactor ?? 1.0
            
            let pixelLocation = CGPoint(x: location.x * scale, y: location.y * scale)
            let pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
            
            newRenderer?.zoom(Float(event.scrollingDeltaY),
                              atLocation: pixelLocation,
                              inViewSize: pixelSize)
        }
        
        // Push the renderer back up to SwiftUI state
        DispatchQueue.main.async {
            self.renderer = newRenderer
        }
        
        return mtkView
    }
    
    func updateNSView(_ nsView: MTKView, context: Context) {
        let scale = nsView.window?.backingScaleFactor ?? 1.0
        let pixelSize = CGSize(
            width: nsView.bounds.width * scale,
            height: nsView.bounds.height * scale
        )
        
        if pixelSize.width > 0 && pixelSize.height > 0 {
            renderer?.update(pixelSize)
//        let size = nsView.bounds.size
//        if size.width > 0 && size.height > 0 {
//            renderer?.update(size)
        }
    }
    
    func makeCoordinator() -> Coordinator { Coordinator() }
    
    class Coordinator {
        var renderer: Renderer?
    }
}

