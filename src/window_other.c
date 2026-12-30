// Windows and Linux have a title bar of their own, and no menu bar. See src/window_mac.m.
#include <stdbool.h>

void transfuse_window_zoom(void) {}
void transfuse_window_start(void) {}
bool transfuse_window_doubled(float *x, float *y, float *w) { return false; }
bool transfuse_window_settings(void) { return false; }
