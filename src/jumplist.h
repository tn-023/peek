#pragma once
#include <string>
#include <utility>
#include <vector>

namespace peek {

// Sprungliste der Taskleiste: eine eigene Gruppe (category) mit Ordnern; ein Klick startet peek mit dem Ordner.
// folders: (Titel, Pfad). hidden: Pfade, die nicht mehr hinein sollen. Rueckgabe: Pfade, die der Nutzer seit dem
// letzten Schreiben ueber "Aus Liste entfernen" herausgenommen hat (Windows laesst sie nicht wieder zu).
std::vector<std::wstring> WriteJumpList(const std::wstring& category,
                                        const std::vector<std::pair<std::wstring, std::wstring>>& folders,
                                        const std::vector<std::wstring>& hidden);

}  // namespace peek
