// GENERATED FILE. Do not edit by hand.
// Source: desktop/design-system/tokens.json
// Regenerate: python3 desktop/design-system/generate_tokens.py
#pragma once

#include <cstdint>

namespace Jadro::Tokens
{

// 8-bit RGBA, straight (not premultiplied) alpha.
struct Rgba {
    std::uint8_t r, g, b, a;
};

struct ColorSet {
    Rgba windowBackground;
    Rgba contentBackground;
    Rgba underPageBackground;
    Rgba label;
    Rgba secondaryLabel;
    Rgba tertiaryLabel;
    Rgba separator;
    Rgba controlFill;
    Rgba controlFillHover;
    Rgba controlFillPressed;
    Rgba accent;
    Rgba accentForeground;
    Rgba focusRing;
    Rgba selection;
    Rgba selectionInactive;
    Rgba destructive;
    Rgba warning;
    Rgba success;
    Rgba trafficClose;
    Rgba trafficMinimize;
    Rgba trafficZoom;
    Rgba trafficInactive;
    Rgba trafficGlyph;
    Rgba shadow;
    Rgba glassRim;
    Rgba glassSheen;
    Rgba glassOutline;
    Rgba wallpaperBase;
    Rgba wallpaperDeep;
    Rgba wallpaperGlowWarm;
    Rgba wallpaperGlowCool;
    Rgba wallpaperRibbon;
};

inline constexpr ColorSet lightColors{
    {236, 236, 238, 255}, // windowBackground
    {255, 255, 255, 255}, // contentBackground
    {226, 226, 229, 255}, // underPageBackground
    {28, 28, 30, 255}, // label
    {92, 92, 98, 255}, // secondaryLabel
    {142, 142, 148, 255}, // tertiaryLabel
    {0, 0, 0, 31}, // separator
    {0, 0, 0, 13}, // controlFill
    {0, 0, 0, 23}, // controlFillHover
    {0, 0, 0, 36}, // controlFillPressed
    {31, 106, 224, 255}, // accent
    {255, 255, 255, 255}, // accentForeground
    {31, 106, 224, 217}, // focusRing
    {31, 106, 224, 255}, // selection
    {220, 220, 224, 255}, // selectionInactive
    {217, 58, 48, 255}, // destructive
    {201, 106, 0, 255}, // warning
    {46, 138, 62, 255}, // success
    {242, 96, 90, 255}, // trafficClose
    {245, 190, 79, 255}, // trafficMinimize
    {91, 198, 87, 255}, // trafficZoom
    {0, 0, 0, 46}, // trafficInactive
    {0, 0, 0, 153}, // trafficGlyph
    {0, 0, 0, 64}, // shadow
    {255, 255, 255, 217}, // glassRim
    {255, 255, 255, 51}, // glassSheen
    {0, 0, 0, 36}, // glassOutline
    {220, 230, 242, 255}, // wallpaperBase
    {157, 184, 220, 255}, // wallpaperDeep
    {246, 201, 168, 255}, // wallpaperGlowWarm
    {183, 217, 232, 255}, // wallpaperGlowCool
    {255, 255, 255, 255}, // wallpaperRibbon
};
inline constexpr ColorSet darkColors{
    {42, 42, 45, 255}, // windowBackground
    {30, 30, 32, 255}, // contentBackground
    {24, 24, 26, 255}, // underPageBackground
    {242, 242, 244, 255}, // label
    {166, 166, 173, 255}, // secondaryLabel
    {118, 118, 124, 255}, // tertiaryLabel
    {255, 255, 255, 31}, // separator
    {255, 255, 255, 23}, // controlFill
    {255, 255, 255, 36}, // controlFillHover
    {255, 255, 255, 51}, // controlFillPressed
    {42, 112, 224, 255}, // accent
    {255, 255, 255, 255}, // accentForeground
    {92, 155, 255, 179}, // focusRing
    {47, 111, 214, 255}, // selection
    {58, 58, 62, 255}, // selectionInactive
    {255, 90, 78, 255}, // destructive
    {255, 164, 58, 255}, // warning
    {76, 200, 96, 255}, // success
    {242, 96, 90, 255}, // trafficClose
    {245, 190, 79, 255}, // trafficMinimize
    {91, 198, 87, 255}, // trafficZoom
    {255, 255, 255, 46}, // trafficInactive
    {0, 0, 0, 153}, // trafficGlyph
    {0, 0, 0, 128}, // shadow
    {255, 255, 255, 89}, // glassRim
    {255, 255, 255, 20}, // glassSheen
    {0, 0, 0, 115}, // glassOutline
    {14, 20, 36, 255}, // wallpaperBase
    {27, 37, 71, 255}, // wallpaperDeep
    {106, 58, 92, 255}, // wallpaperGlowWarm
    {29, 90, 115, 255}, // wallpaperGlowCool
    {106, 134, 200, 255}, // wallpaperRibbon
};
inline constexpr ColorSet lightHighContrastColors{
    {236, 236, 238, 255}, // windowBackground
    {255, 255, 255, 255}, // contentBackground
    {226, 226, 229, 255}, // underPageBackground
    {0, 0, 0, 255}, // label
    {46, 46, 50, 255}, // secondaryLabel
    {85, 85, 90, 255}, // tertiaryLabel
    {0, 0, 0, 128}, // separator
    {0, 0, 0, 38}, // controlFill
    {0, 0, 0, 23}, // controlFillHover
    {0, 0, 0, 36}, // controlFillPressed
    {10, 76, 184, 255}, // accent
    {255, 255, 255, 255}, // accentForeground
    {10, 76, 184, 255}, // focusRing
    {31, 106, 224, 255}, // selection
    {220, 220, 224, 255}, // selectionInactive
    {217, 58, 48, 255}, // destructive
    {201, 106, 0, 255}, // warning
    {46, 138, 62, 255}, // success
    {242, 96, 90, 255}, // trafficClose
    {245, 190, 79, 255}, // trafficMinimize
    {91, 198, 87, 255}, // trafficZoom
    {0, 0, 0, 46}, // trafficInactive
    {0, 0, 0, 153}, // trafficGlyph
    {0, 0, 0, 64}, // shadow
    {255, 255, 255, 217}, // glassRim
    {255, 255, 255, 51}, // glassSheen
    {0, 0, 0, 36}, // glassOutline
    {220, 230, 242, 255}, // wallpaperBase
    {157, 184, 220, 255}, // wallpaperDeep
    {246, 201, 168, 255}, // wallpaperGlowWarm
    {183, 217, 232, 255}, // wallpaperGlowCool
    {255, 255, 255, 255}, // wallpaperRibbon
};
inline constexpr ColorSet darkHighContrastColors{
    {42, 42, 45, 255}, // windowBackground
    {30, 30, 32, 255}, // contentBackground
    {24, 24, 26, 255}, // underPageBackground
    {255, 255, 255, 255}, // label
    {216, 216, 222, 255}, // secondaryLabel
    {180, 180, 186, 255}, // tertiaryLabel
    {255, 255, 255, 128}, // separator
    {255, 255, 255, 51}, // controlFill
    {255, 255, 255, 36}, // controlFillHover
    {255, 255, 255, 51}, // controlFillPressed
    {111, 166, 255, 255}, // accent
    {0, 0, 0, 255}, // accentForeground
    {156, 194, 255, 255}, // focusRing
    {47, 111, 214, 255}, // selection
    {58, 58, 62, 255}, // selectionInactive
    {255, 90, 78, 255}, // destructive
    {255, 164, 58, 255}, // warning
    {76, 200, 96, 255}, // success
    {242, 96, 90, 255}, // trafficClose
    {245, 190, 79, 255}, // trafficMinimize
    {91, 198, 87, 255}, // trafficZoom
    {255, 255, 255, 46}, // trafficInactive
    {0, 0, 0, 153}, // trafficGlyph
    {0, 0, 0, 128}, // shadow
    {255, 255, 255, 89}, // glassRim
    {255, 255, 255, 20}, // glassSheen
    {0, 0, 0, 115}, // glassOutline
    {14, 20, 36, 255}, // wallpaperBase
    {27, 37, 71, 255}, // wallpaperDeep
    {106, 58, 92, 255}, // wallpaperGlowWarm
    {29, 90, 115, 255}, // wallpaperGlowCool
    {106, 134, 200, 255}, // wallpaperRibbon
};

// Colors for one appearance; high contrast falls back to the normal value where none is set.
constexpr const ColorSet &colors(bool dark, bool highContrast = false)
{
    if (highContrast) {
        return dark ? darkHighContrastColors : lightHighContrastColors;
    }
    return dark ? darkColors : lightColors;
}

// Translucent material tints; make them opaque (a = 255) for reduce transparency.
struct MaterialSet {
    Rgba bar;
    Rgba dock;
    Rgba popover;
    Rgba sidebar;
};
inline constexpr MaterialSet lightMaterials{
    {246, 246, 248, 184}, // bar
    {246, 246, 248, 153}, // dock
    {248, 248, 250, 224}, // popover
    {234, 234, 237, 204}, // sidebar
};
inline constexpr MaterialSet darkMaterials{
    {30, 30, 32, 184}, // bar
    {42, 42, 45, 153}, // dock
    {44, 44, 48, 224}, // popover
    {35, 35, 38, 204}, // sidebar
};

namespace Radius
{
inline constexpr int small = 6;
inline constexpr int medium = 10;
inline constexpr int large = 16;
inline constexpr int xlarge = 24;
}

namespace Spacing
{
inline constexpr int xxs = 4;
inline constexpr int xs = 8;
inline constexpr int s = 12;
inline constexpr int m = 16;
inline constexpr int l = 24;
inline constexpr int xl = 32;
}

namespace Size
{
inline constexpr int menuBarHeight = 24;
inline constexpr int titleBarHeight = 28;
inline constexpr int windowResizeArea = 6;
inline constexpr int targetMinimum = 24;
inline constexpr int targetLarge = 44;
inline constexpr int focusRingWidth = 3;
inline constexpr int hairline = 1;
inline constexpr int trafficLightDiameter = 12;
inline constexpr int trafficLightSpacing = 8;
inline constexpr int dockIcon = 56;
inline constexpr int dockIconMagnified = 96;
}

struct Shadow {
    int offsetY;
    int blur;
};
namespace Shadows
{
inline constexpr Shadow small{1, 3};
inline constexpr Shadow popover{8, 24};
inline constexpr Shadow window{16, 48};
}

namespace Motion
{
// Durations in ms; use 0 when reduce motion is on.
inline constexpr int fast = 150;
inline constexpr int normal = 200;
inline constexpr int slow = 250;
inline constexpr int window = 400;
}

struct TextStyle {
    int size; // logical px
    int weight; // 100..900
    int lineHeight; // logical px
    double letterSpacing; // logical px
};
inline constexpr const char *fontFamily = "Inter";
inline constexpr const char *monoFontFamily = "JetBrains Mono";
namespace Text
{
inline constexpr TextStyle largeTitle{26, 700, 32, -0.53};
inline constexpr TextStyle title1{22, 600, 26, -0.4};
inline constexpr TextStyle title2{17, 600, 22, -0.22};
inline constexpr TextStyle title3{15, 600, 20, -0.13};
inline constexpr TextStyle headline{13, 600, 16, -0.04};
inline constexpr TextStyle body{13, 400, 16, -0.04};
inline constexpr TextStyle callout{12, 400, 15, 0.01};
inline constexpr TextStyle subheadline{11, 400, 14, 0.05};
inline constexpr TextStyle footnote{10, 400, 13, 0.1};
inline constexpr TextStyle caption{10, 500, 13, 0.1};
}

} // namespace Jadro::Tokens
