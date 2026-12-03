#pragma once
#include <cstdint>

namespace peek {

// Lage des Reiters im Windows-Ordnersymbol, als Anteile der Bildgroesse (0..1).
struct FolderTab {
    float left = 0, top = 0, right = 0, bottom = 0;
    float darkBottom = 0;   // Ende der dunkleren Rueckwand unter dem Reiter (Beginn der helleren Vorderseite)
};

// Sucht den Reiter oben links: die obersten deckenden Zeilen sind schmaler als das Symbol, bis die Rueckwand
// in voller Breite beginnt. Darunter: wo die Farbe der Rueckwand endet (Vorderseite). bgra: w * h * 4 Bytes
// (Alpha im vierten Byte). false, wenn kein Reiter erkennbar ist.
bool FindFolderTab(const uint8_t* bgra, uint32_t w, uint32_t h, FolderTab& out);

}  // namespace peek
