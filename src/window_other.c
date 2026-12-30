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
#else
// See Picker.ask_theme in src/pick.blood.
bool transfuse_window_light(void) { return false; }
#endif
