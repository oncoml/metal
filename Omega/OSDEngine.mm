#include "OSDEngine.hpp"
#include <algorithm>

// Define vertex data structure for C++ usage
struct VertexData {
    float x, y, z, w;
    float u, v;
};

struct TileVertex {
    float x, y, z, w;
    float u, v;
};

float map(float value, float min1, float max1, float min2, float max2) {
    return min2 + (value - min1) * (max2 - min2) / (max1 - min1);
}

void OSDEngine::updateSize(float width, float height) {
    _viewportSize = { width, height };
    _aspectRatio = width / height;
}

OSDEngine::OSDEngine(id<MTLDevice> device) : _device(device) {
    NSString* resourcePath = [[NSBundle mainBundle] resourcePath];
    NSError* error = nil;
    NSArray* directoryContents = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:resourcePath error:&error];
    
    NSLog(@"--- App Bundle Contents ---");
    for (NSString* item in directoryContents) {
        NSLog(@"Found: %@", item);
    }
    NSLog(@"---------------");
    
    _tileSource = new OSD::TileSource(97792.0f, 221184.0f, 512);
    buildPipeline();
    buildBuffers();
}

OSDEngine::~OSDEngine() {
    delete _tileSource;
}

void OSDEngine::loadTexture(NSString* imageName) {
    MTKTextureLoader* loader = [[MTKTextureLoader alloc] initWithDevice:_device];
    NSImage* img = [NSImage imageNamed:imageName];
    
    if (!img) return;
    
    NSRect imageRect = NSMakeRect(0, 0, img.size.width, img.size.height);
    CGImageRef cgImage = [img CGImageForProposedRect:&imageRect context:nil hints:nil];
    
    NSError* error = nil;
    _texture = [loader newTextureWithCGImage:cgImage options:@{MTKTextureLoaderOptionOrigin: MTKTextureLoaderOriginBottomLeft} error: &error];
    
    if (error) {
        NSLog(@"Texture Loading Error: %@", error.localizedDescription);
    }
}

void OSDEngine::buildPipeline() {
    id<MTLLibrary> library = [_device newDefaultLibrary];
    id<MTLFunction> vertFunc = [library newFunctionWithName:@"vertex_main"];
    id<MTLFunction> fragFunc = [library newFunctionWithName:@"fragment_main"];
    
    MTLRenderPipelineDescriptor* desc = [[MTLRenderPipelineDescriptor alloc] init];
    desc.vertexFunction = vertFunc;
    desc.fragmentFunction = fragFunc;
    desc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
    
    // Define Vertex Descriptor
    MTLVertexDescriptor* vertDesc = [[MTLVertexDescriptor alloc] init];
    vertDesc.attributes[0].format = MTLVertexFormatFloat4; // Pos
    vertDesc.attributes[0].offset = 0;
    vertDesc.attributes[0].bufferIndex = 0;
    vertDesc.attributes[1].format = MTLVertexFormatFloat2; // Tex
    vertDesc.attributes[1].offset = sizeof(float) * 4;
    vertDesc.attributes[1].bufferIndex = 0;
    vertDesc.layouts[0].stride = sizeof(float) * 6;
    
    desc.vertexDescriptor = vertDesc;
    
    NSError* err = nil;
    _pipelineState = [_device newRenderPipelineStateWithDescriptor:desc error:&err];
}

void OSDEngine::buildBuffers() {
    // 2 Triangles (Quad)
    VertexData quad[] = {
        {-1.0, -1.0, 0.0, 1.0,  0.0, 1.0}, // BL
        { 1.0, -1.0, 0.0, 1.0,  1.0, 1.0}, // BR
        {-1.0,  1.0, 0.0, 1.0,  0.0, 0.0}, // TL
        { 1.0,  1.0, 0.0, 1.0,  1.0, 0.0}  // TR
    };
    
    _vertexBuffer = [_device newBufferWithBytes:quad length:sizeof(quad) options:MTLResourceStorageModeShared];
    
    _uniformBuffer = [_device newBufferWithLength:sizeof(OSDRendererUniforms) options:MTLResourceStorageModeShared];
}

NSString* OSDEngine::getPathForTile(int level, int x, int y) {
    NSString* resourcePath = [[NSBundle mainBundle] resourcePath];
    NSString* relativePath = [NSString stringWithFormat:@"normal_001_files/%d/%d_%d.jpeg", level, x, y];
    
    return [resourcePath stringByAppendingPathComponent:relativePath];
}

id<MTLTexture> OSDEngine::loadTextureFromPath(NSString* path) {
    if (!path) return nil;
    
    MTKTextureLoader* loader = [[MTKTextureLoader alloc] initWithDevice:_device];
    NSURL* url = [NSURL fileURLWithPath:path];
    
    // Check if file actually exists before trying to load
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        // NSLog(@"File not found: %@", path);
        return nil;
    }
    
    NSDictionary* options = @{
        MTKTextureLoaderOptionSRGB: @YES,
        MTKTextureLoaderOptionOrigin: MTKTextureLoaderOriginTopLeft,
        MTKTextureLoaderOptionTextureUsage: @(MTLTextureUsageShaderRead),
        MTKTextureLoaderOptionTextureStorageMode: @(MTLStorageModeShared)
    };
    
    NSError* error = nil;
    id<MTLTexture> texture = [loader newTextureWithContentsOfURL:url options:options error:&error];
    
    if (error) {
        // NSLog(@"Error loading tile: %@", error.localizedDescription);
        return nil;
    }
    
    return texture;
}

void OSDEngine::draw(id<MTLRenderCommandEncoder> encoder) {
    if (!_uniformBuffer || !_pipelineState) return;

    // Setup World coordinates
    float worldHeight = 2.0f;
    float worldWidth = worldHeight * (_imageWidth / _imageHeight);
    float startX = -worldWidth / 2.0f;
    float startY = 1.0f;
    
    // Update Uniforms
    OSDRendererUniforms u;
    u.scale = _currentScale;
    u.offsetX = _panX;
    u.offsetY = _panY;
    u.aspectRatio = _aspectRatio;
    
    // Copy to GPU buffer
    memcpy([_uniformBuffer contents], &u, sizeof(u));
    
    [encoder setRenderPipelineState:_pipelineState];
    [encoder setVertexBuffer:_uniformBuffer offset:0 atIndex:1];
    
    // Determine level
    float baseScale = _viewportSize.x / _imageWidth;
    float dziScale = _currentScale * baseScale;
    int level = _tileSource->getLevelForScale(dziScale);
    if (level < 0) level = 0;
    
    simd_int2 grid = _tileSource->getGridSize(level);
    
    // Tile sizing
    float scaleAtLevel = pow(2.0f, (_tileSource->_maxLevel - level));
    float tilePixelSize = 512.0f;
    float tileWidthWorld  = (tilePixelSize * scaleAtLevel / _imageWidth) * worldWidth;
    float tileHeightWorld = (tilePixelSize * scaleAtLevel / _imageHeight) * worldHeight;
    
    // Viewport Culling
    // Determine the visible range in Metal coordinates
    // We adjust by scale and pan to see what "fits" in the window
    float visibleWidth = 2.0f / _currentScale;
    float visibleHeight = 2.0f / _currentScale;
    
    float visibleLeft = (-_panX / _currentScale) - (visibleWidth / 2.0f);
    float visibleRight = visibleLeft + visibleWidth;
    float visibleTop = (-_panY / _currentScale) + (visibleHeight / 2.0f);
    float visibleBottom = visibleTop - visibleHeight;

    // Convert World coordinates -> Tile indices
    int minX = floor((visibleLeft - startX) / tileWidthWorld);
    int maxX = floor((visibleRight - startX) / tileWidthWorld) + 1;
    int minY = floor((startY - visibleTop) / tileHeightWorld);
    int maxY = floor((startY - visibleBottom) / tileHeightWorld) + 1;
    
    // Clamp to valid grid range (0 to grid.x)
    minX = std::max(0, std::min(minX, grid.x));
    maxX = std::max(0, std::min(maxX, grid.x));
    minY = std::max(0, std::min(minY, grid.y));
    maxY = std::max(0, std::min(maxY, grid.y));
    
    for (int y = minY; y < maxY; y++) {
        float currentTileHeight = tileHeightWorld;
        if (y == grid.y - 1) {
            float fullHeightAtLevel = _imageHeight / scaleAtLevel;
            float remainder = fullHeightAtLevel - (y * tilePixelSize);
            currentTileHeight = tileHeightWorld * (remainder / tilePixelSize);
        }
        
        float yPosTop = startY - (y * tileHeightWorld);
        float yPosBottom = yPosTop - currentTileHeight;
        
        // Skip row if it's completely off-screen vertically
//        if (yPosTop < visibleBottom || yPosBottom > visibleTop) continue;
        
        for (int x = minX; x < maxX; x++) {
            float currentTileWidth = tileWidthWorld;
            if (x == grid.x - 1) {
                float fullWidthAtLevel = _imageWidth / scaleAtLevel;
                float remainder = fullWidthAtLevel - (x * tilePixelSize);
                currentTileWidth = tileWidthWorld * (remainder / tilePixelSize);
            }
            
            float xPosLeft = startX + (x * tileWidthWorld);
            float xPosRight = xPosLeft + currentTileWidth;
            
            // Skip tile if it's completely off-screen horizontally
//            if (xPosRight < visibleLeft || xPosLeft > visibleRight) continue;
            
            // Only tiles that pass the above checks get drawn
            // Texture UV sampling: this makes the 4 tiles show different parts of the image, together forming the whole image
//            float uStart = (float)x / grid.x;
//            float uEnd   = (float)(x + 1) / grid.x;
//            float vStart = (float)y / grid.y;
//            float vEnd   = (float)(y + 1) / grid.y;
            float uStart = 0.0f;
            float uEnd = 1.0f;
            float vStart = 0.0f;
            float vEnd = 1.0f;
            
            TileVertex tileQuad[] = {
                {xPosLeft,  yPosBottom, 0, 1, uStart, vEnd},
                {xPosRight, yPosBottom, 0, 1, uEnd,   vEnd},
                {xPosLeft,  yPosTop,    0, 1, uStart, vStart},
                {xPosRight, yPosTop,    0, 1, uEnd,   vStart}
            };
            
            // Cache lookup
            OSD::TileKey key = { level, x, y };
            id<MTLTexture> tileTexture = _tileCache[key];
            
            if (!tileTexture) {
                // Check if we've already marked this for loadiing
                if (_loadingSet.find(key) == _loadingSet.end()) {
                    _loadingSet.insert(key);
                    
                    // Dispatch to background thread
                    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
                        NSString* path = getPathForTile(key.level, key.x, key.y);
                        id<MTLTexture> tex = loadTextureFromPath(path);
                        
                        // Jump back to main thread to update the cache safely
                        dispatch_async(dispatch_get_main_queue(), ^{
                            if (tex) _tileCache[key] = tex;
                            _loadingSet.erase(key);
                        });
                    });
                }
                continue;
            }
            
            // Draw
            [encoder setVertexBytes:tileQuad length:sizeof(tileQuad) atIndex:0];
            [encoder setFragmentTexture:tileTexture atIndex:0];
            [encoder drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
        }
    }
}

void OSDEngine::updateViewport(float deltaZoom, float deltaX, float deltaY) {
    _currentScale += deltaZoom * 0.0001f; // Sensitivity adjustment
    _panX += deltaX;
    _panY += deltaY;
}

void OSDEngine::setAspectRatio(float ratio) {
    _aspectRatio = ratio;
}

void OSDEngine::zoomAtPoint(float delta, float x, float y) {
    float zoomSpeed = 0.001f;
    float effectiveDelta = delta * zoomSpeed;
    
    float oldScale = _currentScale;
    
    // Apply zoom
    _currentScale += effectiveDelta * _currentScale;
    
    if (_currentScale < 0.001f) _currentScale = 0.001f;
    if (_currentScale > 1000.0f) _currentScale = 1000.0f;
    
    // To zoom toward the mouse, we shift the pan based on the scale change
    float scaleRatio = _currentScale / oldScale;
    _panX = x - (x - _panX) * scaleRatio;
    _panY = y - (y - _panY) * scaleRatio;
}
