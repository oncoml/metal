#import "Renderer.h"
#include "OSDEngine.hpp"

@implementation Renderer {
    id<MTLCommandQueue> _commandQueue;
    OSDEngine* _engine; // Pointer to C++ class
}

- (instancetype)initWithMetalKitView:(MTKView *)mtkView imageName:(NSString *)name {
    self = [super init];
    if(self) {
        mtkView.device = MTLCreateSystemDefaultDevice();
        if (!mtkView.device) {
            NSLog(@"No Metal Device found!");
            return nil;
        }
        mtkView.colorPixelFormat = MTLPixelFormatBGRA8Unorm;
        
        _commandQueue = [mtkView.device newCommandQueue];
        
        // Instantiate C++ Engine
        _engine = new OSDEngine(mtkView.device);
        _engine->updateSize(mtkView.drawableSize.width, mtkView.drawableSize.height);
        
        mtkView.delegate = self;
        NSLog(@"Renderer initialized and delegate set");
    }
    return self;
}

- (void)dealloc {
    delete _engine; // Clean up C++ memory
}

- (void)mtkView:(nonnull MTKView *)view drawableSizeWillChange:(CGSize)size {
    if (_engine) {
        _engine->updateSize(size.width, size.height);
    }
}
    
- (void)drawInMTKView:(MTKView *)view {
    id<MTLCommandBuffer> buffer = [_commandQueue commandBuffer];
    MTLRenderPassDescriptor* pass = view.currentRenderPassDescriptor;
    
    if(pass) {
        id<MTLRenderCommandEncoder> encoder = [buffer renderCommandEncoderWithDescriptor:pass];
        
        // Hand off control to C++ Engine
        _engine->draw(encoder);
        
        [encoder endEncoding];
        [buffer presentDrawable:view.currentDrawable];
    }
    
    [buffer commit];
}

-(void)zoom:(float)delta atLocation:(CGPoint)location inViewSize:(CGSize)size {
    if (!_engine) return;
    
    // Convert the screen pixels to Metal coords
    float mouseX = (location.x / size.width) * 2.0f - 1.0f;
    float mouseY = (location.y / size.height) * 2.0f - 1.0f;
    _engine->zoomAtPoint(delta, mouseX, mouseY);
}

-(void)panX:(float)dx y:(float)dy { _engine->updateViewport(0, dx, dy); }

-(void)updateSize:(CGSize)size {
    if (_engine) {
        _engine->setAspectRatio(size.width / size.height);
    }
}

@end
