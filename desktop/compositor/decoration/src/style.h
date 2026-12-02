// Look of the JadroOS window decoration, kept free of KDecoration types so it can be
// unit-tested. Every color and size comes from the design tokens (tokens.h).
#pragma once

#include <QRegion>
#include <QColor>
#include <QFont>
#include <QImage>
#include <QMarginsF>
#include <QPalette>
#include <QRectF>
#include <QString>

class QFontMetricsF;
class QPainter;

namespace Jadro::Decoration
{

// Colors for one window state.
struct Palette {
    QColor titleBar;
    QColor title;
    QColor separator; // line under the title bar
    QColor outline; // 1 px outline around the window
    QColor close;
    QColor minimize;
    QColor zoom;
    QColor inactiveButton; // gray dot: inactive window or disabled button
    QColor glyph;
    QColor shadow;
    QColor menuBackground; // popover material, opaque (the menu isn't blurred)
    QColor menuText;
    QColor menuDisabledText;
    QColor selection;
    QColor selectionText;
    QColor accent; // layout icons: the target cell
    QColor iconFrame; // layout icons: the screen outline
};

// glass: the compositor blurs what is behind the title bar, so it is drawn translucent.
Palette paletteFor(bool dark, bool active, bool highContrast = false, bool glass = false);

// The title bar's area with rounded top corners, for the compositor's blur.
QRegion titleBarRegion(const QRectF &bar, qreal radius);

// Decide light/dark from the window's color scheme (the decoration follows the app's scheme).
bool isDark(const QPalette &palette);

// Fixed metrics in logical px.
qreal titleBarHeight();
qreal cornerRadius();
qreal resizeArea();
qreal buttonDiameter();
qreal buttonSpacing();
qreal buttonLeadingInset();

QFont titleFont();

// Frame shape for a window. Titled is the normal decoration. Shadow-only is what KWin asks
// for around windows that draw their own frame (client-side decorations): no title bar,
// no buttons, no outline, and square corners so the app's own corners are never clipped.
struct FrameSpec {
    qreal titleBarHeight = 0;
    qreal cornerRadius = 0;
    qreal resizeArea = 0;
    bool buttons = false;
    bool outline = false;
};
FrameSpec frameFor(bool titled, bool maximized);

// Where the title goes: centered on the whole window, but never under the buttons.
struct TitleLayout {
    QRectF rect;
    QString text; // possibly elided
};
TitleLayout layoutTitle(const QString &caption, qreal windowWidth, qreal buttonsRight, const QFontMetricsF &metrics);

enum class Glyph {
    Close,
    Minimize,
    Zoom,
};

struct ButtonState {
    bool enabled = true;
    bool windowActive = true;
    bool groupHovered = false; // pointer over the three buttons: show glyphs (and colors when inactive)
    bool pressed = false;
};

// Fill color for a traffic light in a given state.
QColor buttonFill(Glyph glyph, const ButtonState &state, const Palette &palette);
// Paint one traffic light (circle plus glyph when hovered) into rect.
void paintTrafficLight(QPainter *painter, const QRectF &rect, Glyph glyph, const ButtonState &state, const Palette &palette);

// Snap layouts offered by the green button's popup (T2.3). Each one names the KWin global
// shortcut action that performs it (KWin's own halves, the JadroOS Snap script's quarters and
// thirds, T2.2), or Fill, which toggles maximize through the decoration.
struct SnapLayout {
    QString id;
    QString label;
    QRectF cell; // the window's area as a fraction of the work area (0..1)
    QString shortcut; // action in KGlobalAccel's "kwin" component; empty for Fill
    int group = 0; // separators go between groups
};
QList<SnapLayout> snapLayouts();

// A small picture of a layout: a screen outline with the target cell filled.
void paintLayoutIcon(QPainter *painter, const QRectF &rect, const QRectF &cell, const Palette &palette);
QImage layoutIcon(const QRectF &cell, const Palette &palette, int size, qreal devicePixelRatio = 1.0);

// Qt style sheet for the snap layout menu, from the tokens (KWin's widget style otherwise).
QString snapMenuStyleSheet(const Palette &palette);

// How long the pointer rests on the green button before the popup opens (ms).
int snapPopupDelay();

// A soft rounded-rectangle shadow as KDecoration's nine-patch image.
struct ShadowImage {
    QImage image;
    QRectF windowRect; // where the window sits in the image (cut out, so translucent windows don't show it)
    // KWin skips everything inside this rect. A 1x1 point at the window's center, so the
    // corner patches keep the shadow around the rounded corners instead of leaving square notches.
    QRectF innerRect;
    QMarginsF padding; // how far the shadow reaches past each window edge
};
ShadowImage makeShadow(qreal radius, int blur, int offsetY, const QColor &color);

} // namespace Jadro::Decoration
