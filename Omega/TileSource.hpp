#pragma once
#include <vector>
#include <string>
#include <simd/simd.h>

namespace OSD {
    struct TileCoordinate {
        int level;
        int x;
        int y;
    };

    struct TileKey {
        int level;
        int x;
        int y;
        bool operator==(const TileKey& other) const {
            return level == other.level && x == other.x && y == other.y;
        }
    };

    struct TileKeyHash {
        std::size_t operator()(const TileKey& k) const {
            return ((std::hash<int>()(k.level) ^ (std::hash<int>()(k.x) << 1)) >> 1) ^ (std::hash<int>()(k.y) << 1);
        }
    };

    class TileSource {
    public:
        TileSource(float fullWidth, float fullHeight, int tileSize = 256);
        int _maxLevel;
        
        // Given the current scale, which pyramid level should we show?
        int getLevelForScale(float scale);
        
        // Returns the number of tiles wide/high for a given level
        simd_int2 getGridSize(int level);
        
    private:
        float _fullWidth;
        float _fullHeight;
        int _tileSize;
    };
}
