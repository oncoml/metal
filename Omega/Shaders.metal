#include <metal_stdlib>
using namespace metal;

struct VertexIn {
    float4 position [[attribute(0)]];
    float2 texCoord [[attribute(1)]];
};

struct VertexOut {
    float4 position [[position]];
    float2 texCoord;
};

struct Uniforms {
    float scale;
    float offsetX;
    float offsetY;
    float aspectRatio;
};

vertex VertexOut vertex_main(VertexIn in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
    VertexOut out;
    float2 pos = in.position.xy;
    
    // Apply the OSD Camera math
    out.position.x = (pos.x * u.scale) + u.offsetX;
    out.position.y = (pos.y * u.scale) + u.offsetY;
    
    out.position.x /=  u.aspectRatio;
    
    out.position.z = 0.0;
    out.position.w = 1.0;
    out.texCoord = in.texCoord;
    return out;
}

fragment float4 fragment_main(VertexOut in [[stage_in]],
                              texture2d<float> texture [[texture(0)]]) {
    constexpr sampler textureSampler (mag_filter::linear, min_filter::linear);
    float4 color = texture.sample(textureSampler, in.texCoord);
    
    float4 correctedColor = color.bgra;
    
    return correctedColor;
}

