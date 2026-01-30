#pragma once
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#include <unordered_map>
#include <unordered_set>
#include "TileSource.hpp"

struct OSDRendererUniforms {
    float scale;
    float offsetX;
    float offsetY;
    float aspectRatio;
};

struct OSDRect {
    float x, y, width, height;
};

class OSDEngine {
public:
    OSDEngine(id<MTLDevice> device);
    ~OSDEngine();
    
    void loadTexture(NSString* imageName);
    void draw(id<MTLRenderCommandEncoder> encoder);
    void updateSize(float width, float height);
    void updateViewport(float deltaZoom, float deltaX, float deltaY);
    void setAspectRatio(float ratio);
    void zoomAtPoint(float delta, float x, float y);
    NSString* getPathForTile(int level, int x, int y);
    id<MTLTexture> loadTextureFromPath(NSString* path);
    
private:
    id<MTLDevice> _device;
    id<MTLRenderPipelineState> _pipelineState;
    id<MTLBuffer> _vertexBuffer;
    id<MTLTexture> _texture;
    id<MTLBuffer> _uniformBuffer;
    
    simd_float2 _viewportSize = { 1000.0f, 1000.0f };
    float _imageWidth = 97792.0f;
    float _imageHeight = 221184.0f;
    
    float _currentScale = 1.0f;
    float _panX = 0.0f;
    float _panY = 0.0f;
    float _aspectRatio = 1.0f;
    
    OSD::TileSource* _tileSource;
    std::unordered_set<OSD::TileKey, OSD::TileKeyHash> _loadingSet;
    
    OSDRect _imageBounds;  // The full size of the high-res image
    OSDRect _viewport;     // The current portion being looked at
    
    void buildPipeline();
    void buildBuffers();
    
    std::unordered_map<OSD::TileKey, id<MTLTexture>, OSD::TileKeyHash> _tileCache;
    id<MTLTexture>  _placeholderTexture; // Used while a tile is loading
};

