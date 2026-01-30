#include "TileSource.hpp"
#include <algorithm>
#include <cmath>

using namespace OSD;

TileSource::TileSource(float w, float h, int tileSize)
: _fullWidth(w), _fullHeight(h), _tileSize(tileSize) {
    // Calculate max level: how many times can we halve the image until it's 1px?
    _maxLevel = std::ceil(std::log2(std::max(w, h)));
}

int TileSource::getLevelForScale(float scale) {
    // scale 1.0 means the image fits the screen
    // As we zoom in (scale > 1), we want higher levels
    int level = _maxLevel + std::log2(scale);
    return std::clamp(level, 0, _maxLevel);
}

simd_int2 TileSource::getGridSize(int level) {
    // How many tiles are in this level?
    // At maxLevel it's (Width/TileSize)
    // Each level down is half the tiles of the level above
    float scaleAtLevel = std::pow(2, level - _maxLevel);
    int cols = std::ceil((_fullWidth * scaleAtLevel) / _tileSize);
    int rows = std::ceil((_fullHeight * scaleAtLevel) / _tileSize);
    return { std::max(1, cols), std::max(1, rows)};
}
