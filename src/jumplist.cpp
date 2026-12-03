#include "jumplist.h"
#include "common.h"

#include <shobjidl.h>
#include <propsys.h>

namespace peek {

namespace {

const PROPERTYKEY kTitle = {{0xF29F85E0, 0x4FF9, 0x1068, {0xAB, 0x91, 0x08, 0x00, 0x2B, 0x27, 0xB3, 0xD9}}, 2};   // PKEY_Title

// Argument fuer die Befehlszeile: in Anfuehrungszeichen; ein abschliessender \ wird verdoppelt (sonst maskiert er ")
std::wstring QuoteArg(const std::wstring& p) {
    std::wstring a = L"\"" + p;
    if (!p.empty() && p.back() == L'\\') a += L'\\';
    return a + L"\"";
}

std::wstring UnquoteArg(std::wstring a) {
    if (a.size() >= 2 && a.front() == L'"' && a.back() == L'"') a = a.substr(1, a.size() - 2);
    if (a.size() >= 2 && a[a.size() - 1] == L'\\' && a[a.size() - 2] == L'\\') a.pop_back();
    return a;
}

bool Contains(const std::vector<std::wstring>& v, const std::wstring& p) {
    for (auto& x : v)
        if (_wcsicmp(x.c_str(), p.c_str()) == 0) return true;
    return false;
}

}  // namespace

std::vector<std::wstring> WriteJumpList(const std::wstring& category,
                                        const std::vector<std::pair<std::wstring, std::wstring>>& folders,
                                        const std::vector<std::wstring>& hidden) {
    std::vector<std::wstring> removed;
    ComPtr<ICustomDestinationList> list;
    if (FAILED(CoCreateInstance(CLSID_DestinationList, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&list)))) return removed;
    UINT maxSlots = 0;
    ComPtr<IObjectArray> gone;
    if (FAILED(list->BeginList(&maxSlots, IID_PPV_ARGS(&gone)))) return removed;
    UINT n = 0;
    if (gone && SUCCEEDED(gone->GetCount(&n)))
        for (UINT i = 0; i < n; ++i) {
            ComPtr<IShellLinkW> link;
            if (FAILED(gone->GetAt(i, IID_PPV_ARGS(&link)))) continue;
            wchar_t args[2048] = {};
            if (SUCCEEDED(link->GetArguments(args, 2048)) && args[0]) removed.push_back(UnquoteArg(args));
        }

    wchar_t exe[MAX_PATH * 2] = {};
    GetModuleFileNameW(nullptr, exe, static_cast<DWORD>(_countof(exe)));
    wchar_t icon[MAX_PATH] = {};
    ExpandEnvironmentStringsW(L"%SystemRoot%\\System32\\imageres.dll", icon, MAX_PATH);   // Ordnersymbol (Index 3)

    ComPtr<IObjectCollection> items;
    if (FAILED(CoCreateInstance(CLSID_EnumerableObjectCollection, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&items)))) {
        list->AbortList();
        return removed;
    }
    int added = 0;
    for (auto& [title, path] : folders) {
        if (Contains(hidden, path) || Contains(removed, path)) continue;
        ComPtr<IShellLinkW> link;
        if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&link)))) continue;
        link->SetPath(exe);
        link->SetArguments(QuoteArg(path).c_str());
        link->SetDescription(path.c_str());   // Tooltip: voller Pfad
        link->SetIconLocation(icon, 3);
        ComPtr<IPropertyStore> props;
        if (SUCCEEDED(link.As(&props))) {
            PROPVARIANT pv;
            PropVariantInit(&pv);
            size_t bytes = (title.size() + 1) * sizeof(wchar_t);
            pv.vt = VT_LPWSTR;
            pv.pwszVal = static_cast<LPWSTR>(CoTaskMemAlloc(bytes));
            if (pv.pwszVal) {
                memcpy(pv.pwszVal, title.c_str(), bytes);
                props->SetValue(kTitle, pv);
                props->Commit();
            }
            PropVariantClear(&pv);
        }
        if (SUCCEEDED(items->AddObject(link.Get()))) ++added;
    }
    if (added > 0) {
        ComPtr<IObjectArray> arr;
        if (SUCCEEDED(items.As(&arr))) list->AppendCategory(category.c_str(), arr.Get());
    }
    list->CommitList();   // ohne Gruppe: leert die Liste
    return removed;
}

}  // namespace peek
