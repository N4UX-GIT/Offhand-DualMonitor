/*
 * Test stand-in for WoW in plain Windowed mode, built as Wow.exe: a 1280x720 drawing area inside a normal
 * Windows title bar and border. Every half second it writes its own state to the file given as the first
 * argument: "<captioned 0/1> <client x> <client y> <client width> <client height>".
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>

static wchar_t out[MAX_PATH];

static void report(HWND w) {
    RECT r;
    POINT p = {0, 0};
    FILE *f;
    GetClientRect(w, &r);
    ClientToScreen(w, &p);
    wchar_t tmp[MAX_PATH + 8];
    lstrcpynW(tmp, out, MAX_PATH);
    lstrcatW(tmp, L".tmp");
    f = _wfopen(tmp, L"wb");   /* binary: no Windows line ending in the numbers */
    if (!f) return;
    fprintf(f, "%d %ld %ld %ld %ld\n", (GetWindowLongW(w, GWL_STYLE) & WS_CAPTION) == WS_CAPTION ? 1 : 0,
            p.x, p.y, r.right - r.left, r.bottom - r.top);
    fclose(f);
    MoveFileExW(tmp, out, MOVEFILE_REPLACE_EXISTING);   /* whole, so a reader never sees it half written */
}

static LRESULT CALLBACK proc(HWND w, UINT m, WPARAM a, LPARAM b) {
    if (m == WM_TIMER) { report(w); return 0; }
    if (m == WM_DESTROY) { PostQuitMessage(0); return 0; }
    return DefWindowProcW(w, m, a, b);
}

#ifndef WOW_TITLE
#define WOW_TITLE L"World of Warcraft"   /* (built as "Battle.net" too, for the launcher's window) */
#endif

int WINAPI wWinMain(HINSTANCE inst, HINSTANCE prev, PWSTR cmd, int show) {
    WNDCLASSW c = {0};
    RECT r = {0, 0, 1280, 720};
    HWND w;
    MSG m;
    (void)prev;
    lstrcpynW(out, cmd && *cmd ? cmd : L"C:\\fake-wow.txt", MAX_PATH);
    c.lpfnWndProc = proc;
    c.hInstance = inst;
    c.lpszClassName = L"GxWindowClass";
    c.hbrBackground = (HBRUSH)GetStockObject(BLACK_BRUSH);
    RegisterClassW(&c);
    AdjustWindowRect(&r, WS_OVERLAPPEDWINDOW, FALSE);
    w = CreateWindowW(L"GxWindowClass", WOW_TITLE, WS_OVERLAPPEDWINDOW, 100, 100,
                      r.right - r.left, r.bottom - r.top, NULL, NULL, inst, NULL);
    ShowWindow(w, show);
    SetTimer(w, 1, 500, NULL);
    report(w);
    while (GetMessageW(&m, NULL, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
    return 0;
}
