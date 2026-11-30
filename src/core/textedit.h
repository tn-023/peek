#pragma once
// Einzeiliges Textfeld wie ein normales Windows-Eingabefeld: Schreibmarke und Markierung (anchor .. caret),
// Bewegen mit und ohne Umschalt- und Strg-Taste, wortweises Loeschen, Ersetzen der Markierung, ein Schritt
// Rueckgaengig. Ohne Windows (fuer Tests); Zwischenablage und Zeichnen machen die Aufrufer.
#include <cstddef>
#include <string>

namespace peek {

struct TextEdit {
    std::wstring text;
    size_t caret = 0, anchor = 0;

    enum class Move { Left, Right, WordLeft, WordRight, Home, End };

    bool HasSel() const { return caret != anchor; }
    size_t Lo() const { return caret < anchor ? caret : anchor; }
    size_t Hi() const { return caret < anchor ? anchor : caret; }
    std::wstring Selected() const { return text.substr(Lo(), Hi() - Lo()); }

    void Set(const std::wstring& t);                 // neuer Text, Schreibmarke am Ende, keine Markierung
    void SetCaret(size_t pos, bool extend);          // extend: Markierung bis pos (Umschalt+Klick, Ziehen)
    void SelectAll();
    void SelectWord(size_t pos);                     // Doppelklick
    void MoveCaret(Move m, bool extend);
    void Insert(const std::wstring& s);              // ersetzt die Markierung; Zeilenumbrueche und Tabs werden Leerzeichen
    void Backspace(bool word);                       // word: Strg+Ruecktaste
    void Delete(bool word);                          // word: Strg+Entf
    bool Undo();                                     // Strg+Z: den letzten Stand vor einer Aenderung zurueckholen
    void Clamp();

    size_t maxLen = 4096;

private:
    void Remember();
    size_t WordLeftOf(size_t p) const;
    size_t WordRightOf(size_t p) const;
    std::wstring undoText_;
    size_t undoCaret_ = 0, undoAnchor_ = 0;
    bool hasUndo_ = false;
};

} // namespace peek
