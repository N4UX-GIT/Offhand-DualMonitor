/*
 * Offhand Companion for Linux: frame helper (offhand-frame.exe).
 * Offhand and the Offhand Companion are designed and made by N4UX; see NOTICE.
 *
 * Runs inside WoW's Wine install, beside WoW. In plain Windowed mode WoW's window has a Windows title bar and
 * border, which Wine draws inside the Linux window (the blue bar). This program takes them off WoW's window,
 * keeping the area WoW draws in exactly where it was, the same change the Windows Companion makes on Windows.
 *
 * Once the border is gone Wine tells the desktop the window can't be resized, so desktops such as GNOME won't
 * resize it from outside. The Companion writes where WoW's window should be to place.txt next to this program
 * ("x y width height", Windows coordinates); the helper moves and sizes WoW's window there from inside Wine,
 * as the Windows Companion does on Windows. Without place.txt it never moves the window.
 *
 * What it does NOT do: it never opens WoW's process, never reads or writes its memory, never loads anything
 * into it and never touches input. It lists process names (a system snapshot), finds the top-level windows
 * that belong to WoW, and changes their window style through the ordinary window functions.
 *
 *   offhand-frame.exe                     keep WoW's window frameless; quits once WoW and Battle.net are gone
 *   offhand-frame.exe --launch PROGRAM [ARGS]  start PROGRAM (Battle.net's launcher) first, then the same.
 *       Lutris runs this as the game, so the helper is in the very same Wine session, with the same settings,
 *       as Battle.net and WoW.
 *   offhand-frame.exe --once              one pass, then quit (tests); exit code 0 if a WoW window was found
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <tlhelp32.h>
#include <stdio.h>
#include <wchar.h>

#define CHECK_MS 2000          /* how often WoW's window is checked */
#define STARTUP_GRACE_MS 180000 /* started with Wine: time allowed for Battle.net and WoW to appear */
#define GONE_MS 20000          /* quit after WoW and Battle.net have been gone this long */

static const wchar_t *GAME[] = {
    L"wow.exe", L"wowt.exe", L"wowb.exe", L"wowclassic.exe", L"wowclassict.exe", L"wowclassicb.exe",
    L"wowclassicera.exe", L"wowforever.exe", L"ascension.exe", NULL
};
static const wchar_t *LAUNCHER[] = {
    L"battle.net.exe", L"battle.net launcher.exe", L"agent.exe", NULL
};

/* Where the Companion wants WoW's window (place.txt), and what was last seen, so a desktop that won't allow
 * the place isn't asked again every 2 seconds */
typedef struct { int set; RECT r; FILETIME stamp; } Target;
static Target target;
static wchar_t place_file[MAX_PATH];
static int applied;            /* the target was asked for since place.txt last changed */
static RECT seen;              /* the window's rectangle right after that */

static void read_target(void) {
    WIN32_FILE_ATTRIBUTE_DATA a;
    FILE *f;
    int x, y, w, h;
    if (!place_file[0] || !GetFileAttributesExW(place_file, GetFileExInfoStandard, &a)) {
        target.set = 0;
        return;
    }
    if (target.set && CompareFileTime(&a.ftLastWriteTime, &target.stamp) == 0) return;
    f = _wfopen(place_file, L"rb");
    if (!f) { target.set = 0; return; }
    if (fscanf(f, "%d %d %d %d", &x, &y, &w, &h) == 4 && w > 0 && h > 0 && w < 65536 && h < 65536) {
        target.set = 1;
        SetRect(&target.r, x, y, x + w, y + h);
        target.stamp = a.ftLastWriteTime;
        applied = 0;
    } else {
        target.set = 0;
    }
    fclose(f);
}

#define MAX_PIDS 64
typedef struct { DWORD pid[MAX_PIDS]; int count; int launcher; int changed; int found; HWND window; } Scan;

static int listed(const wchar_t *name, const wchar_t **names) {
    for (int i = 0; names[i]; i++)
        if (_wcsicmp(name, names[i]) == 0) return 1;
    return 0;
}

/* Process names from a system snapshot: no handle to any of the processes is opened */
static void scan_processes(Scan *s) {
    HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    PROCESSENTRY32W e;
    if (snap == INVALID_HANDLE_VALUE) return;
    e.dwSize = sizeof(e);
    if (Process32FirstW(snap, &e)) {
        do {
            if (listed(e.szExeFile, GAME) && s->count < MAX_PIDS) s->pid[s->count++] = e.th32ProcessID;
            else if (listed(e.szExeFile, LAUNCHER)) s->launcher = 1;
        } while (Process32NextW(snap, &e));
    }
    CloseHandle(snap);
}

static int is_game(const Scan *s, DWORD pid) {
    for (int i = 0; i < s->count; i++)
        if (s->pid[i] == pid) return 1;
    return 0;
}

/* WoW's window where the Companion asked (place.txt): asked once per change of place.txt, and again only if
 * the window has since moved or changed size (WoW resizing itself after a settings change) */
static void place(HWND w) {
    RECT now;
    if (!target.set || !GetWindowRect(w, &now) || EqualRect(&now, &target.r)) return;
    if (applied && EqualRect(&now, &seen)) return;             /* the desktop kept it here: don't insist */
    SetWindowPos(w, NULL, target.r.left, target.r.top, target.r.right - target.r.left,
                 target.r.bottom - target.r.top, SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_NOACTIVATE);
    applied = 1;
    GetWindowRect(w, &seen);
}

/* WoW's main window, with its title bar and border taken off and the drawing area left where it was */
static BOOL CALLBACK find_window(HWND w, LPARAM data) {
    Scan *s = (Scan *)data;
    DWORD pid = 0;
    GetWindowThreadProcessId(w, &pid);
    if (!is_game(s, pid) || GetWindow(w, GW_OWNER) || !IsWindowVisible(w)) return TRUE;
    if (GetWindowLongW(w, GWL_STYLE) & WS_CHILD) return TRUE;
    s->window = w;
    return ++s->found < 2;
}

static BOOL strip(HWND w, Scan *s) {
    LONG style = GetWindowLongW(w, GWL_STYLE), ex;
    RECT client;
    POINT corner = {0, 0};
    if (IsIconic(w) || IsZoomed(w)) return TRUE;               /* leave minimized and maximized windows alone */
    if (!(style & (WS_CAPTION | WS_THICKFRAME))) {             /* already frameless: just the place, if asked */
        place(w);
        return TRUE;
    }
    if (!GetClientRect(w, &client) || !ClientToScreen(w, &corner)) return TRUE;
    ex = GetWindowLongW(w, GWL_EXSTYLE);
    SetWindowLongW(w, GWL_STYLE,
                   style & ~(WS_CAPTION | WS_THICKFRAME | WS_SYSMENU | WS_MINIMIZEBOX | WS_MAXIMIZEBOX));
    SetWindowLongW(w, GWL_EXSTYLE,
                   ex & ~(WS_EX_DLGMODALFRAME | WS_EX_CLIENTEDGE | WS_EX_STATICEDGE | WS_EX_WINDOWEDGE));
    SetWindowPos(w, NULL, corner.x, corner.y, client.right - client.left, client.bottom - client.top,
                 SWP_FRAMECHANGED | SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_NOACTIVATE);
    s->changed = 1;
    place(w);
    return TRUE;
}

static Scan check(void) {
    Scan s;
    ZeroMemory(&s, sizeof(s));
    read_target();
    scan_processes(&s);
    if (s.count == 1) {
        EnumWindows(find_window, (LPARAM)&s);
        if (s.found == 1 && IsWindow(s.window)) strip(s.window, &s);
    }
    return s;
}

/* Start the rest of the command line after "--launch" (as Wine passed it, quotes and all), in its own folder */
static int launch(const wchar_t *rest) {
    static wchar_t line[4096], dir[MAX_PATH];
    STARTUPINFOW si;
    PROCESS_INFORMATION pi;
    const wchar_t *end;
    wchar_t *slash;
    size_t n;
    while (*rest == L' ') rest++;
    if (!*rest) return 0;
    lstrcpynW(line, rest, 4096);
    /* the program's folder: the first argument, quoted or not, up to its last backslash */
    if (*rest == L'"') { rest++; end = wcschr(rest, L'"'); }
    else end = wcschr(rest, L' ');
    n = end ? (size_t)(end - rest) : wcslen(rest);
    if (n >= MAX_PATH) n = MAX_PATH - 1;
    wcsncpy(dir, rest, n);
    dir[n] = 0;
    slash = wcsrchr(dir, L'\\');
    if (slash && slash == dir + 2 && dir[1] == L':') slash[1] = 0;   /* "C:\\" itself */
    else if (slash) *slash = 0;
    else dir[0] = 0;
    ZeroMemory(&si, sizeof(si));
    si.cb = sizeof(si);
    ZeroMemory(&pi, sizeof(pi));
    if (!CreateProcessW(NULL, line, NULL, NULL, FALSE, 0, NULL, dir[0] ? dir : NULL, &si, &pi)) return 0;
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    return 1;
}

int WINAPI wWinMain(HINSTANCE inst, HINSTANCE prev, PWSTR cmd, int show) {
    wchar_t *slash;
    (void)inst; (void)prev; (void)show;
    if (GetModuleFileNameW(NULL, place_file, MAX_PATH) && (slash = wcsrchr(place_file, L'\\')) != NULL)
        lstrcpyW(slash + 1, L"place.txt");
    else
        place_file[0] = 0;
    const wchar_t *go = cmd ? wcsstr(cmd, L"--launch") : NULL;
    if (go) launch(go + 8);   /* the game first, whatever happens to the helper */
    if (cmd && !go && wcsstr(cmd, L"--once")) {
        Scan s = check();
        return s.found == 1 ? 0 : 1;
    }
    /* One copy per Wine install: a second start (startup list plus a manual start) just leaves */
    CreateMutexW(NULL, FALSE, L"Local\\OffhandCompanionFrameHelper");
    if (GetLastError() == ERROR_ALREADY_EXISTS) return 0;

    DWORD started = GetTickCount(), last_seen = 0;
    int game_seen = 0;   /* not the global `seen` (WoW's rectangle) */
    for (;;) {
        Scan s = check();
        DWORD now = GetTickCount();
        if (s.count || s.launcher) { game_seen = 1; last_seen = now; }
        /* Quit once WoW and Battle.net are gone, so Wine (and Lutris) can close down normally */
        if (game_seen && now - last_seen > GONE_MS) break;
        if (!game_seen && now - started > STARTUP_GRACE_MS) break;
        Sleep(CHECK_MS);
    }
    return 0;
}
