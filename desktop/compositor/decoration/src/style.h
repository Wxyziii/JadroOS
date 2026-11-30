// Look of the JadroOS window decoration, kept free of KDecoration types so it can be
// unit-tested. Every color and size comes from the design tokens (tokens.h).
#pragma once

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
};

Palette paletteFor(bool dark, bool active, bool highContrast = false);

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
