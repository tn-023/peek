// Einstellungen > Standard-App: Popup mit Checkliste der Dateitypen, die peek bei Windows anmeldet (fileassoc).
#include "app.h"
#include "fileassoc.h"
#include "popup.h"
#include "renderer.h"

#include <algorithm>
#include <cmath>

namespace peek {

namespace {

struct TypeGroup {
    const wchar_t* label;
    const wchar_t* typeName;   // Typname im Explorer (uebersetzt)
    std::vector<const wchar_t*> exts;
};

// Die Bildformate, die peek selbst anzeigt (IsViewerFormat), zu Gruppen zusammengefasst
const std::vector<TypeGroup>& Groups() {
    static const std::vector<TypeGroup> g = {
        {L"JPEG", N_(L"JPEG-Bild"), {L"jpg", L"jpeg", L"jpe", L"jfif"}},
        {L"PNG", N_(L"PNG-Bild"), {L"png"}},
        {L"GIF", N_(L"GIF-Bild"), {L"gif"}},
        {L"WebP", N_(L"WebP-Bild"), {L"webp"}},
        {L"HEIC / HEIF", N_(L"HEIF-Bild"), {L"heic", L"heif", L"hif"}},
        {L"AVIF", N_(L"AVIF-Bild"), {L"avif"}},
        {L"TIFF", N_(L"TIFF-Bild"), {L"tif", L"tiff"}},
        {L"BMP", N_(L"Bitmap-Bild"), {L"bmp", L"dib"}},
        {L"SVG", N_(L"SVG-Grafik"), {L"svg"}},
        {L"TGA", N_(L"TGA-Bild"), {L"tga"}},
        {L"ICO", N_(L"Symbol"), {L"ico"}},
    };
    return g;
}

void Str(ID2D1DeviceContext* dc, Renderer& r, const std::wstring& s, const D2D1_RECT_F& rc, IDWriteTextFormat* f,
         const D2D1_COLOR_F& c) {
    if (f && !s.empty()) dc->DrawTextW(s.c_str(), static_cast<UINT32>(s.size()), f, rc, r.Brush(c), D2D1_DRAW_TEXT_OPTIONS_CLIP);
}

}  // namespace

class FileTypesPanel : public PopupPanel {
public:
    FileTypesPanel(App& app, std::vector<bool> checked) : app_(app), checked_(std::move(checked)) {}
    bool done = false;                 // "Uebernehmen" gewaehlt
    std::vector<bool> checked_;

    D2D1_SIZE_F Measure(Renderer& r) override {
        hintH_ = r.MeasureWrapped(Hint(), r.TextWrap(12), kW - 2 * kIn);
        float h = kIn + 26 + 6 + hintH_ + 12 + kRow + 4 + Groups().size() * kRow + 12 + 1 + 12 + 32 + kIn;
        return D2D1::SizeF(kW, h);
    }

    void Paint(Renderer& r, float width, float) override {
        ID2D1DeviceContext* dc = r.dc();
        hits_.clear();
        float y = kIn;
        Str(dc, r, T(L"Standard-App für Bilder"), D2D1::RectF(kIn, y, width - kIn, y + 26),
            r.Text(15, DWRITE_FONT_WEIGHT_SEMI_BOLD), PopupText());
        y += 26 + 6;
        r.DrawWrapped(Hint(), kIn, y, width - 2 * kIn, r.TextWrap(12), PopupDim());
        y += hintH_ + 12;
        // Alle / Keine
        {
            IDWriteTextFormat* f = r.Text(12.5f);
            float x = kIn;
            auto link = [&](int id, const std::wstring& s) {
                float w = r.MeasureText(s, f) + 20;
                D2D1_RECT_F rc = D2D1::RectF(x, y + 4, x + w, y + kRow - 4);
                hits_.push_back({rc, id, 0});
                if (hover_ == id) dc->FillRoundedRectangle(D2D1::RoundedRect(rc, 4, 4), r.Brush(PopupHover()));
                Str(dc, r, s, D2D1::RectF(rc.left + 10, rc.top, rc.right, rc.bottom), f, app_.accent_);
                x += w + 4;
            };
            link(2, T(L"Alle auswählen"));
            link(3, T(L"Keine"));
            y += kRow + 4;
        }
        // Checkliste
        for (size_t i = 0; i < Groups().size(); ++i) {
            const auto& g = Groups()[i];
            D2D1_RECT_F rc = D2D1::RectF(kPad, y, width - kPad, y + kRow);
            hits_.push_back({rc, 10, static_cast<int>(i)});
            bool hot = (hover_ == 10 && hoverIdx_ == static_cast<int>(i)) || focus_ == static_cast<int>(i);
            if (hot) dc->FillRoundedRectangle(D2D1::RoundedRect(rc, 4, 4), r.Brush(PopupHover()));
            D2D1_RECT_F cb = D2D1::RectF(rc.left + 10, rc.top + 9, rc.left + 28, rc.top + 27);
            if (checked_[i]) {
                dc->FillRoundedRectangle(D2D1::RoundedRect(cb, 4, 4), r.Brush(app_.accent_));
                wchar_t ck[2] = {0xE73E, 0};
                Str(dc, r, ck, cb, r.Icon(10), g_onAccent);
            } else {
                dc->DrawRoundedRectangle(D2D1::RoundedRect(D2D1::RectF(cb.left + 0.5f, cb.top + 0.5f, cb.right - 0.5f, cb.bottom - 0.5f), 4, 4),
                                         r.Brush(PopupDim()), 1.0f);
            }
            Str(dc, r, g.label, D2D1::RectF(rc.left + 40, rc.top, rc.left + 170, rc.bottom), r.Text(13), PopupText());
            std::wstring exts;
            for (auto e : g.exts) exts += (exts.empty() ? L"." : L"  .") + std::wstring(e);
            Str(dc, r, exts, D2D1::RectF(rc.left + 170, rc.top, rc.right - 10, rc.bottom), r.Text(12), PopupDim());
            y += kRow;
        }
        y += 12;
        float ly = std::round(y * r.scale()) / r.scale() + 0.5f;
        dc->DrawLine(D2D1::Point2F(8, ly), D2D1::Point2F(width - 8, ly), r.Brush(PopupLine()), 1.0f);
        y += 1 + 12;
        // Abbrechen / Uebernehmen (rechts)
        IDWriteTextFormat* bf = r.Text(13, DWRITE_FONT_WEIGHT_NORMAL, DWRITE_TEXT_ALIGNMENT_CENTER);
        float wOk = std::max(110.0f, r.MeasureText(T(L"Übernehmen"), bf) + 32);
        float wNo = std::max(110.0f, r.MeasureText(T(L"Abbrechen"), bf) + 32);
        D2D1_RECT_F ok = D2D1::RectF(width - kIn - wOk, y, width - kIn, y + 32);
        D2D1_RECT_F no = D2D1::RectF(ok.left - 8 - wNo, y, ok.left - 8, y + 32);
        hits_.push_back({ok, 1, 0});
        hits_.push_back({no, 4, 0});
        D2D1_COLOR_F okc = app_.accent_;
        if (hover_ == 1) okc = D2D1::ColorF(std::min(1.0f, okc.r * 1.1f), std::min(1.0f, okc.g * 1.1f), std::min(1.0f, okc.b * 1.1f), 1);
        dc->FillRoundedRectangle(D2D1::RoundedRect(ok, 5, 5), r.Brush(okc));
        Str(dc, r, T(L"Übernehmen"), ok, bf, g_onAccent);
        dc->FillRoundedRectangle(D2D1::RoundedRect(no, 5, 5), r.Brush(D2D1::ColorF(1, 1, 1, hover_ == 4 ? 0.12f : 0.06f)));
        Str(dc, r, T(L"Abbrechen"), no, bf, PopupText());
    }

    void OnMouse(UINT msg, float x, float y) override {
        int type = 0, idx = -1;
        for (auto it = hits_.rbegin(); it != hits_.rend(); ++it)
            if (x >= it->rc.left && x < it->rc.right && y >= it->rc.top && y < it->rc.bottom) { type = it->type; idx = it->a; break; }
        if (msg == WM_MOUSEMOVE) {
            if (type != hover_ || idx != hoverIdx_) { hover_ = type; hoverIdx_ = idx; dirty = true; }
            return;
        }
        if (msg != WM_LBUTTONUP) return;
        switch (type) {
        case 1: done = true; close = true; break;
        case 4: close = true; break;
        case 2: std::fill(checked_.begin(), checked_.end(), true); dirty = true; break;
        case 3: std::fill(checked_.begin(), checked_.end(), false); dirty = true; break;
        case 10:
            if (idx >= 0 && idx < static_cast<int>(checked_.size())) { checked_[idx] = !checked_[idx]; focus_ = idx; dirty = true; }
            break;
        default: break;
        }
    }

    // Tastatur: Pfeile waehlen eine Zeile, Leertaste hakt an oder ab, Eingabe uebernimmt
    void OnKey(WPARAM vk) override {
        const int n = static_cast<int>(checked_.size());
        if (vk == VK_DOWN) { focus_ = std::min(n - 1, focus_ + 1); dirty = true; }
        else if (vk == VK_UP) { focus_ = std::max(0, focus_ - 1); dirty = true; }
        else if (vk == VK_SPACE && focus_ >= 0) { checked_[focus_] = !checked_[focus_]; dirty = true; }
        else if (vk == VK_RETURN) { done = true; close = true; }
    }

private:
    static constexpr float kW = 460, kPad = 6, kIn = 18, kRow = 36;
    struct HitRc { D2D1_RECT_F rc; int type; int a; };
    static std::wstring Hint() {
        return T(L"peek meldet die angehakten Dateitypen bei Windows an und zeigt sie mit eigenem Dateisymbol. "
                 L"Als Standard-App legst du peek danach in den Windows-Einstellungen fest, die sich anschließend öffnen.");
    }
    App& app_;
    std::vector<HitRc> hits_;
    int hover_ = 0, hoverIdx_ = -1, focus_ = -1;
    float hintH_ = 0;
};

int App::FileTypeGroupCount() { return static_cast<int>(Groups().size()); }

// Anzahl der angemeldeten Gruppen (fuer die Zeile in den Einstellungen; zwischengespeichert)
int App::RegisteredTypeGroups() {
    if (assocGroups_ < 0) {
        std::vector<std::wstring> reg = RegisteredExts();
        assocGroups_ = 0;
        for (auto& g : Groups())
            if (std::any_of(g.exts.begin(), g.exts.end(), [&](const wchar_t* e) { return std::find(reg.begin(), reg.end(), e) != reg.end(); }))
                ++assocGroups_;
    }
    return assocGroups_;
}

static std::vector<AssocType> TypesFor(const std::vector<bool>& checked) {
    std::vector<AssocType> types;
    for (size_t i = 0; i < Groups().size() && i < checked.size(); ++i)
        if (checked[i])
            for (auto e : Groups()[i].exts) types.push_back({e, T(Groups()[i].typeName)});
    return types;
}

static std::vector<bool> CheckedFromRegistry() {
    std::vector<std::wstring> reg = RegisteredExts();
    std::vector<bool> checked;
    for (auto& g : Groups())
        checked.push_back(std::any_of(g.exts.begin(), g.exts.end(),
                                      [&](const wchar_t* e) { return std::find(reg.begin(), reg.end(), e) != reg.end(); }));
    return checked;
}

void App::ShowFileTypesPanel(const D2D1_RECT_F& rc) {
    const float s = r_.scale();
    POINT pt = {static_cast<LONG>(rc.left * s), static_cast<LONG>((rc.bottom + 4) * s)};
    ContentToScreen(pt);
    FileTypesPanel panel(*this, CheckedFromRegistry());
    ShowPopupPanel(hwnd_, panel, pt, accent_);
    if (panel.done) {
        std::vector<AssocType> types = TypesFor(panel.checked_);
        bool ok = ApplyFileAssociations(types, T(L"Schneller Bildbetrachter für Windows"));
        assocGroups_ = -1;
        if (!ok) SetStatus(T(L"Die Anmeldung bei Windows ist fehlgeschlagen."));
        else if (types.empty()) SetStatus(T(L"peek ist bei Windows abgemeldet."));
        else {
            SetStatus(T(L"Angemeldet. Lege peek jetzt in den Windows-Einstellungen als Standard-App fest."));
            if (!testNoSettingsApp_) OpenDefaultAppsSettings();
        }
    }
    InvalidateRect(hwnd_, nullptr, FALSE);
}

// Beim Start: angemeldet, aber von einem anderen Speicherort aus? Dann anbieten, die Anmeldung zu aktualisieren.
void App::CheckFileAssocPath() {
    std::wstring reg = RegisteredExePath();
    if (reg.empty()) return;
    wchar_t exe[MAX_PATH * 2] = {};
    GetModuleFileNameW(nullptr, exe, static_cast<DWORD>(_countof(exe)));
    if (_wcsicmp(reg.c_str(), exe) == 0 || _wcsicmp(settings_.assocIgnore.c_str(), exe) == 0) return;
    std::wstring msg = TF(L"peek ist bei Windows als Standard-App angemeldet, aber für einen anderen Speicherort:\n\n{0}\n\n"
                          L"Anmeldung auf diesen Speicherort aktualisieren?\n\n{1}",
                          {reg, std::wstring(exe)});
    int r = MessageBoxW(hwnd_, msg.c_str(), T(L"Standard-App für Bilder"), MB_YESNO | MB_ICONQUESTION);
    if (r == IDYES) {
        ApplyFileAssociations(TypesFor(CheckedFromRegistry()), T(L"Schneller Bildbetrachter für Windows"));
        assocGroups_ = -1;
    } else {
        settings_.assocIgnore = exe;   // fuer diesen Speicherort nicht mehr fragen
        settings_.Save();
    }
}

}  // namespace peek
