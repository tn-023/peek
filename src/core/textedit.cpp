#include "core/textedit.h"

#include <algorithm>
#include <cwctype>

namespace peek {

namespace {
bool IsWordChar(wchar_t c) { return std::iswalnum(c) || c == L'_' || c >= 0x80; }
bool IsSpace(wchar_t c) { return c == L' ' || c == L'\t' || c == 0xA0; }
}  // namespace

void TextEdit::Clamp() {
    caret = std::min(caret, text.size());
    anchor = std::min(anchor, text.size());
}

void TextEdit::Set(const std::wstring& t) {
    text = t;
    caret = anchor = text.size();
}

void TextEdit::SetCaret(size_t pos, bool extend) {
    caret = std::min(pos, text.size());
    if (!extend) anchor = caret;
}

void TextEdit::SelectAll() {
    anchor = 0;
    caret = text.size();
}

// wie Windows: zuerst Leerzeichen ueberspringen, dann bis zum Anfang des Wortes; Satzzeichen bilden eigene Woerter
size_t TextEdit::WordLeftOf(size_t p) const {
    while (p > 0 && IsSpace(text[p - 1])) --p;
    if (p == 0) return 0;
    const bool w = IsWordChar(text[p - 1]);
    while (p > 0 && !IsSpace(text[p - 1]) && IsWordChar(text[p - 1]) == w) --p;
    return p;
}

size_t TextEdit::WordRightOf(size_t p) const {
    const size_t n = text.size();
    if (p < n && !IsSpace(text[p])) {
        const bool w = IsWordChar(text[p]);
        while (p < n && !IsSpace(text[p]) && IsWordChar(text[p]) == w) ++p;
    }
    while (p < n && IsSpace(text[p])) ++p;
    return p;
}

void TextEdit::SelectWord(size_t pos) {
    pos = std::min(pos, text.size());
    if (text.empty()) return;
    size_t a = pos, b = pos;
    if (pos < text.size() && IsSpace(text[pos])) {   // auf Leerraum: den Leerraum markieren
        while (a > 0 && IsSpace(text[a - 1])) --a;
        while (b < text.size() && IsSpace(text[b])) ++b;
    } else {
        if (pos == text.size()) --a, --b;
        const bool w = IsWordChar(text[a]);
        while (a > 0 && !IsSpace(text[a - 1]) && IsWordChar(text[a - 1]) == w) --a;
        while (b < text.size() && !IsSpace(text[b]) && IsWordChar(text[b]) == w) ++b;
    }
    anchor = a;
    caret = b;
}

void TextEdit::MoveCaret(Move m, bool extend) {
    Clamp();
    size_t p = caret;
    switch (m) {
    case Move::Left:
        if (HasSel() && !extend) p = Lo();
        else if (p > 0) --p;
        break;
    case Move::Right:
        if (HasSel() && !extend) p = Hi();
        else if (p < text.size()) ++p;
        break;
    case Move::WordLeft: p = WordLeftOf(p); break;
    case Move::WordRight: p = WordRightOf(p); break;
    case Move::Home: p = 0; break;
    case Move::End: p = text.size(); break;
    }
    SetCaret(p, extend);
}

void TextEdit::Remember() {
    undoText_ = text;
    undoCaret_ = caret;
    undoAnchor_ = anchor;
    hasUndo_ = true;
}

void TextEdit::Insert(const std::wstring& s0) {
    Clamp();
    std::wstring s = s0;
    for (auto& c : s)
        if (c == L'\r' || c == L'\n' || c == L'\t') c = L' ';
    const size_t room = maxLen > text.size() - (Hi() - Lo()) ? maxLen - (text.size() - (Hi() - Lo())) : 0;
    if (s.size() > room) s.resize(room);
    if (s.empty() && !HasSel()) return;
    Remember();
    const size_t lo = Lo();
    text.replace(lo, Hi() - lo, s);
    caret = anchor = lo + s.size();
}

void TextEdit::Backspace(bool word) {
    Clamp();
    if (HasSel()) { Insert(L""); return; }
    if (caret == 0) return;
    Remember();
    const size_t from = word ? WordLeftOf(caret) : caret - 1;
    text.erase(from, caret - from);
    caret = anchor = from;
}

void TextEdit::Delete(bool word) {
    Clamp();
    if (HasSel()) { Insert(L""); return; }
    if (caret >= text.size()) return;
    Remember();
    const size_t to = word ? WordRightOf(caret) : caret + 1;
    text.erase(caret, to - caret);
    anchor = caret;
}

bool TextEdit::Undo() {
    if (!hasUndo_) return false;
    std::swap(text, undoText_);
    std::swap(caret, undoCaret_);
    std::swap(anchor, undoAnchor_);   // ein zweites Strg+Z stellt wieder her (wie bei Windows)
    Clamp();
    return true;
}

} // namespace peek
