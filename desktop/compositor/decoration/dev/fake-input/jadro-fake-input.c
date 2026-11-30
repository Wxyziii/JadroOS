// Dev-only pointer driver for the nested KWin session (KWin's org_kde_kwin_fake_input).
// Lets agents test hover and clicks on the window decoration without a human.
//
//   WAYLAND_DISPLAY=<session>/wayland jadro-fake-input move 300 220 sleep 300 click
//
// Commands: move X Y (absolute, logical px) | click [left|right|middle] | press | release
//           | sleep MS
// Exits 1 if the compositor doesn't offer fake input to this client.
#include "fake-input-client-protocol.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>

#define BTN_LEFT 0x110
#define BTN_RIGHT 0x111
#define BTN_MIDDLE 0x112

static struct org_kde_kwin_fake_input *fake;
static uint32_t fake_version;

static void global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version)
{
    (void)data;
    if (strcmp(interface, org_kde_kwin_fake_input_interface.name) == 0) {
        fake_version = version < 5 ? version : 5;
        fake = wl_registry_bind(registry, name, &org_kde_kwin_fake_input_interface, fake_version);
    }
}

static void global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
    (void)data;
    (void)registry;
    (void)name;
}

static const struct wl_registry_listener registry_listener = {global, global_remove};

static void sleep_ms(long ms)
{
    struct timespec ts = {ms / 1000, (ms % 1000) * 1000000L};
    nanosleep(&ts, NULL);
}

static uint32_t button_code(const char *name)
{
    if (name && strcmp(name, "right") == 0) {
        return BTN_RIGHT;
    }
    if (name && strcmp(name, "middle") == 0) {
        return BTN_MIDDLE;
    }
    return BTN_LEFT;
}

static int is_button_name(const char *s)
{
    return s && (!strcmp(s, "left") || !strcmp(s, "right") || !strcmp(s, "middle"));
}

int main(int argc, char **argv)
{
    if (argc < 2 || !strcmp(argv[1], "-h") || !strcmp(argv[1], "--help")) {
        fprintf(stderr, "usage: %s move X Y | click [left|right|middle] | press | release | sleep MS ...\n", argv[0]);
        return argc < 2 ? 2 : 0;
    }
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) {
        fprintf(stderr, "jadro-fake-input: cannot connect to WAYLAND_DISPLAY\n");
        return 1;
    }
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, NULL);
    wl_display_roundtrip(display);
    if (!fake) {
        fprintf(stderr, "jadro-fake-input: compositor does not offer org_kde_kwin_fake_input to this client\n");
        return 1;
    }
    if (fake_version < 3) {
        fprintf(stderr, "jadro-fake-input: fake input version %u lacks absolute motion\n", fake_version);
        return 1;
    }
    org_kde_kwin_fake_input_authenticate(fake, "JadroOS dev tests", "Drive the nested test session");
    wl_display_roundtrip(display);

    for (int i = 1; i < argc; ++i) {
        const char *cmd = argv[i];
        if (!strcmp(cmd, "move") && i + 2 < argc) {
            const double x = atof(argv[++i]);
            const double y = atof(argv[++i]);
            org_kde_kwin_fake_input_pointer_motion_absolute(fake, wl_fixed_from_double(x), wl_fixed_from_double(y));
        } else if (!strcmp(cmd, "click")) {
            const char *which = is_button_name(i + 1 < argc ? argv[i + 1] : NULL) ? argv[++i] : NULL;
            const uint32_t code = button_code(which);
            org_kde_kwin_fake_input_button(fake, code, WL_POINTER_BUTTON_STATE_PRESSED);
            wl_display_roundtrip(display);
            sleep_ms(60);
            org_kde_kwin_fake_input_button(fake, code, WL_POINTER_BUTTON_STATE_RELEASED);
        } else if (!strcmp(cmd, "press")) {
            org_kde_kwin_fake_input_button(fake, BTN_LEFT, WL_POINTER_BUTTON_STATE_PRESSED);
        } else if (!strcmp(cmd, "release")) {
            org_kde_kwin_fake_input_button(fake, BTN_LEFT, WL_POINTER_BUTTON_STATE_RELEASED);
        } else if (!strcmp(cmd, "sleep") && i + 1 < argc) {
            wl_display_roundtrip(display);
            sleep_ms(atol(argv[++i]));
        } else {
            fprintf(stderr, "jadro-fake-input: bad command near '%s'\n", cmd);
            return 2;
        }
        wl_display_roundtrip(display);
    }
    if (fake_version >= 5) {
        org_kde_kwin_fake_input_destroy(fake);
    }
    wl_display_roundtrip(display);
    wl_display_disconnect(display);
    return 0;
}
