#import <MetalKit/MetalKit.h>

@interface Renderer : NSObject <MTKViewDelegate>
- (instancetype)initWithMetalKitView:(MTKView *)mtkView imageName:(NSString *)name;
- (void)zoom:(float)delta atLocation:(CGPoint)location inViewSize:(CGSize)size;
- (void)panX:(float)dx y:(float)dy;
- (void)updateSize:(CGSize)size;
@end
