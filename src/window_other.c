// Windows and Linux have a title bar of their own, and no menu bar. See src/window_mac.m.
#include <stdbool.h>

void transfuse_window_zoom(void) {}
void transfuse_window_start(void) {}
bool transfuse_window_doubled(float *x, float *y, float *w) { return false; }
bool transfuse_window_settings(void) { return false; }

#ifdef _WIN32
#include <windows.h>
#pragma comment(lib, "advapi32")

// Blood's ui package wakes the app when this changes.
bool transfuse_window_light(void) {
    DWORD light = 0, size = sizeof light;
    return !RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
        L"AppsUseLightTheme", RRF_RT_REG_DWORD, NULL, &light, &size) && light;
}

// Windows gives an app with a window no terminal, so this joins the one that started it. If the output goes to a
// file or another program, it stays that way.
void transfuse_window_console(void) {
    const DWORD ids[2] = { STD_OUTPUT_HANDLE, STD_ERROR_HANDLE };
    HANDLE had[2];
    for (int i = 0; i < 2; i++) {
        had[i] = GetStdHandle(ids[i]);
        if (had[i] == INVALID_HANDLE_VALUE || GetFileType(had[i]) == FILE_TYPE_UNKNOWN) had[i] = NULL;
    }
    AttachConsole(ATTACH_PARENT_PROCESS);
    for (int i = 0; i < 2; i++) {
        HANDLE h = had[i] ? had[i] : CreateFileW(L"CONOUT$", GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
        if (h != INVALID_HANDLE_VALUE) SetStdHandle(ids[i], h);
    }
}
#else
void transfuse_window_console(void) {}
// See Picker.ask_theme in src/pick.blood.
bool transfuse_window_light(void) { return false; }
#endif
