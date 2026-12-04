#include "fileassoc.h"
#include "common.h"
#include "fs.h"
#include "core/textutil.h"

#include <shellapi.h>
#include <shlobj.h>

namespace peek {

namespace {

const wchar_t* kClasses = L"Software\\Classes";
const wchar_t* kAppKey = L"Software\\peek";
const wchar_t* kCaps = L"Software\\peek\\Capabilities";
const wchar_t* kAssocs = L"Software\\peek\\Capabilities\\FileAssociations";
const wchar_t* kAppsExe = L"Software\\Classes\\Applications\\peek.exe";

std::wstring ExePath() {
    wchar_t p[MAX_PATH * 2] = {};
    GetModuleFileNameW(nullptr, p, static_cast<DWORD>(_countof(p)));
    return p;
}

bool SetStr(const std::wstring& key, const wchar_t* name, const std::wstring& value) {
    HKEY h = nullptr;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, key.c_str(), 0, nullptr, 0, KEY_SET_VALUE, nullptr, &h, nullptr) != ERROR_SUCCESS)
        return false;
    LONG r = RegSetValueExW(h, name, 0, REG_SZ, reinterpret_cast<const BYTE*>(value.c_str()),
                            static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
    RegCloseKey(h);
    return r == ERROR_SUCCESS;
}

std::wstring GetStr(const std::wstring& key, const wchar_t* name) {
    wchar_t buf[2048] = {};
    DWORD size = sizeof(buf);
    if (RegGetValueW(HKEY_CURRENT_USER, key.c_str(), name, RRF_RT_REG_SZ, nullptr, buf, &size) != ERROR_SUCCESS) return {};
    return buf;
}

void DeleteValue(const std::wstring& key, const wchar_t* name) {
    RegDeleteKeyValueW(HKEY_CURRENT_USER, key.c_str(), name);
}

void DeleteTree(const std::wstring& key) {
    RegDeleteTreeW(HKEY_CURRENT_USER, key.c_str());
    RegDeleteKeyW(HKEY_CURRENT_USER, key.c_str());
}

// Schluessel ohne Werte und Unterschluessel entfernen (z. B. OpenWithProgids, wenn nur peek drin stand)
void DeleteIfEmpty(const std::wstring& key) {
    HKEY h = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, key.c_str(), 0, KEY_READ, &h) != ERROR_SUCCESS) return;
    DWORD subkeys = 0, values = 0;
    RegQueryInfoKeyW(h, nullptr, nullptr, nullptr, &subkeys, nullptr, nullptr, &values, nullptr, nullptr, nullptr, nullptr);
    RegCloseKey(h);
    if (subkeys == 0 && values == 0) RegDeleteKeyW(HKEY_CURRENT_USER, key.c_str());
}

std::vector<std::wstring> ValueNames(const std::wstring& key) {
    std::vector<std::wstring> out;
    HKEY h = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, key.c_str(), 0, KEY_READ, &h) != ERROR_SUCCESS) return out;
    for (DWORD i = 0;; ++i) {
        wchar_t name[256];
        DWORD len = 256;
        if (RegEnumValueW(h, i, name, &len, nullptr, nullptr, nullptr, nullptr) != ERROR_SUCCESS) break;
        out.push_back(name);
    }
    RegCloseKey(h);
    return out;
}

void Unregister(const std::wstring& ext) {
    const std::wstring dot = L"." + ext, prog = L"peek." + ext;
    DeleteTree(std::wstring(kClasses) + L"\\" + prog);
    const std::wstring owp = std::wstring(kClasses) + L"\\" + dot + L"\\OpenWithProgids";
    DeleteValue(owp, prog.c_str());
    DeleteIfEmpty(owp);
    DeleteIfEmpty(std::wstring(kClasses) + L"\\" + dot);
    DeleteValue(kAssocs, dot.c_str());
    DeleteValue(std::wstring(kAppsExe) + L"\\SupportedTypes", dot.c_str());
}

}  // namespace

std::vector<std::wstring> RegisteredExts() {
    std::vector<std::wstring> out;
    for (auto& v : ValueNames(kAssocs))
        if (v.size() > 1 && v[0] == L'.') out.push_back(ToLower(v.substr(1)));
    return out;
}

std::wstring RegisteredExePath() {
    return RegisteredExts().empty() ? std::wstring() : GetStr(kAppKey, L"ExePath");
}

bool ApplyFileAssociations(const std::vector<AssocType>& types, const std::wstring& appDescription) {
    const std::wstring exe = ExePath();
    const std::wstring icon = L"\"" + exe + L"\",1";
    const std::wstring open = L"\"" + exe + L"\" \"%1\"";
    bool ok = true;
    // nicht mehr gewaehlte Endungen abmelden
    for (auto& old : RegisteredExts()) {
        bool keep = false;
        for (auto& t : types) keep = keep || t.ext == old;
        if (!keep) Unregister(old);
    }
    if (types.empty()) {
        // ganz abmelden: Faehigkeiten, Eintrag in RegisteredApplications, eigene Werte bei Applications\peek.exe
        DeleteValue(L"Software\\RegisteredApplications", L"peek");
        DeleteTree(kCaps);
        DeleteValue(kAppKey, L"ExePath");
        DeleteIfEmpty(kAppKey);
        DeleteTree(std::wstring(kAppsExe) + L"\\SupportedTypes");
        DeleteTree(std::wstring(kAppsExe) + L"\\DefaultIcon");
        DeleteValue(kAppsExe, L"FriendlyAppName");
        DeleteIfEmpty(kAppsExe);
        SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nullptr, nullptr);
        return true;
    }
    for (auto& t : types) {
        const std::wstring dot = L"." + t.ext, prog = std::wstring(kClasses) + L"\\peek." + t.ext;
        ok &= SetStr(prog, nullptr, t.typeName);
        ok &= SetStr(prog, L"FriendlyTypeName", t.typeName);
        ok &= SetStr(prog + L"\\DefaultIcon", nullptr, icon);
        ok &= SetStr(prog + L"\\shell\\open\\command", nullptr, open);
        ok &= SetStr(std::wstring(kClasses) + L"\\" + dot + L"\\OpenWithProgids", (L"peek." + t.ext).c_str(), L"");
        ok &= SetStr(kAssocs, dot.c_str(), L"peek." + t.ext);
        ok &= SetStr(std::wstring(kAppsExe) + L"\\SupportedTypes", dot.c_str(), L"");
    }
    // Faehigkeiten fuer Einstellungen > Standard-Apps
    ok &= SetStr(kCaps, L"ApplicationName", L"peek");
    ok &= SetStr(kCaps, L"ApplicationDescription", appDescription);
    ok &= SetStr(kCaps, L"ApplicationIcon", L"\"" + exe + L"\",0");
    ok &= SetStr(L"Software\\RegisteredApplications", L"peek", kCaps);
    ok &= SetStr(kAppKey, L"ExePath", exe);
    // Eintrag, den Windows bei "Oeffnen mit" anlegt: Name, Befehl und Dateisymbol
    ok &= SetStr(kAppsExe, L"FriendlyAppName", L"peek");
    ok &= SetStr(std::wstring(kAppsExe) + L"\\DefaultIcon", nullptr, icon);
    ok &= SetStr(std::wstring(kAppsExe) + L"\\shell\\open\\command", nullptr, open);
    SHChangeNotify(SHCNE_ASSOCCHANGED, SHCNF_IDLIST, nullptr, nullptr);
    return ok;
}

void OpenDefaultAppsSettings() {
    // Windows 11: direkt die Seite von peek; sonst die allgemeine Seite der Standard-Apps
    if (reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", L"ms-settings:defaultapps?registeredAppUser=peek", nullptr,
                                                nullptr, SW_SHOWNORMAL)) <= 32)
        ShellExecuteW(nullptr, L"open", L"ms-settings:defaultapps", nullptr, nullptr, SW_SHOWNORMAL);
}

}  // namespace peek
