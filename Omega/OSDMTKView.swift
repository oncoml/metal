import MetalKit

class OSDMTKView: MTKView {
    var onScroll: ((NSEvent) -> Void)?
    
    // Override the default init to ensure the format is locked in early
    init() {
        super.init(frame: .zero, device: MTLCreateSystemDefaultDevice())
        self.colorPixelFormat = .bgra8Unorm
    }
    
    required init(coder: NSCoder) {
        super.init(coder: coder)
        self.colorPixelFormat = .bgra8Unorm
    }
    
    // This allows the view to receive mouse events
    override var acceptsFirstResponder: Bool { true }
    
    override func scrollWheel(with event: NSEvent) {
        onScroll?(event)
    }
}
