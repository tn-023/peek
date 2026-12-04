#pragma once
// Anmeldung bei Windows als Standard-App fuer Bilddateien (nur fuer den aktuellen Benutzer, HKCU, ohne Adminrechte).
// peek legt pro Endung einen Dateityp "peek.<ext>" an (Befehl, Dateisymbol peek.exe,1, Typname), traegt sich in
// "Oeffnen mit" ein und meldet seine Faehigkeiten an, damit es unter Einstellungen > Apps > Standard-Apps erscheint.
// Als Standard festlegen kann nur der Nutzer selbst (Windows erlaubt das Programmen nicht).
#include <string>
#include <vector>

namespace peek {

struct AssocType {
    std::wstring ext;        // ohne Punkt, klein geschrieben
    std::wstring typeName;   // z. B. "JPEG-Bild"
};

// Endungen, die peek derzeit angemeldet hat (leer: nicht angemeldet)
std::vector<std::wstring> RegisteredExts();
// peek.exe, mit der zuletzt angemeldet wurde (leer: nicht angemeldet)
std::wstring RegisteredExePath();
// Meldet genau diese Typen an; alle anderen von peek angemeldeten werden abgemeldet. Leer: alles entfernen.
bool ApplyFileAssociations(const std::vector<AssocType>& types, const std::wstring& appDescription);
// Einstellungen > Apps > Standard-Apps, wenn moeglich direkt bei peek
void OpenDefaultAppsSettings();

}  // namespace peek
