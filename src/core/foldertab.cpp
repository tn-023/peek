#include "core/foldertab.h"

#include <algorithm>
#include <cmath>
#include <vector>

namespace peek {

bool FindFolderTab(const uint8_t* bgra, uint32_t w, uint32_t h, FolderTab& out) {
    if (!bgra || w < 16 || h < 16) return false;
    const uint8_t kSolid = 128;   // weiche Schatten und Kantenglaettung nicht mitzaehlen
    std::vector<int> rowL(h, -1), rowR(h, -1);
    int minX = static_cast<int>(w), maxX = -1, minY = -1, maxY = -1;
    for (uint32_t y = 0; y < h; ++y) {
        const uint8_t* row = bgra + static_cast<size_t>(y) * w * 4;
        for (uint32_t x = 0; x < w; ++x)
            if (row[x * 4 + 3] >= kSolid) {
                if (rowL[y] < 0) rowL[y] = static_cast<int>(x);
                rowR[y] = static_cast<int>(x);
            }
        if (rowL[y] < 0) continue;
        if (minY < 0) minY = static_cast<int>(y);
        maxY = static_cast<int>(y);
        minX = std::min(minX, rowL[y]);
        maxX = std::max(maxX, rowR[y]);
    }
    if (minY < 0 || maxX - minX < 8) return false;
    const float full = static_cast<float>(maxX - minX + 1);
    // Unterkante des Reiters: erste Zeile, in der die Rueckwand fast die volle Breite erreicht
    int bottom = -1;
    for (int y = minY; y <= maxY; ++y)
        if (rowR[y] >= 0 && rowR[y] - minX + 1 >= 0.85f * full) { bottom = y; break; }
    if (bottom < 0) return false;
    const int tabH = bottom - minY;
    if (tabH < 3 || tabH < 0.03f * (maxY - minY + 1) || tabH > 0.3f * (maxY - minY + 1)) return false;
    // Breite: an der oberen Kante (ohne die Rundung ganz oben); rechts davon faellt der Reiter schraeg ab
    int probe = std::min(bottom - 1, minY + std::max(1, tabH / 4));
    int left = rowL[probe], right = rowR[probe];
    for (int y = minY + std::max(1, tabH / 4); y < bottom; ++y)
        if (rowL[y] >= 0) left = std::min(left, rowL[y]);
    if (left < 0 || right <= left) return false;
    float tw = static_cast<float>(right - left + 1);
    if (tw < 0.15f * full || tw > 0.75f * full) return false;
    // Rueckwand: in einer Spalte im Reiter abwaerts, bis die Farbe deutlich von der des Reiters abweicht
    auto lum = [&](int x, int y) {
        const uint8_t* p = bgra + (static_cast<size_t>(y) * w + x) * 4;
        return 0.114f * p[0] + 0.587f * p[1] + 0.299f * p[2];
    };
    int col = left + static_cast<int>(tw * 0.3f);
    float ref = lum(col, (minY + bottom) / 2);
    int dark = bottom;
    while (dark <= maxY && bgra[(static_cast<size_t>(dark) * w + col) * 4 + 3] >= kSolid && std::abs(lum(col, dark) - ref) < 18.0f)
        ++dark;
    if (dark > maxY || dark - bottom > 2 * tabH) dark = bottom;   // keine Vorderseite gefunden: nur der Reiter
    out.left = static_cast<float>(left) / w;
    out.darkBottom = static_cast<float>(dark) / h;
    out.top = static_cast<float>(minY) / h;
    out.right = static_cast<float>(right + 1) / w;
    out.bottom = static_cast<float>(bottom) / h;
    return true;
}

}  // namespace peek
