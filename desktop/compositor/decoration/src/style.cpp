#include "style.h"

#include <jadro/tokens.h>

#include <QFontMetricsF>
#include <QPainter>
#include <QPainterPath>

#include <algorithm>
#include <cmath>
#include <vector>

namespace Jadro::Decoration
{

namespace T = Jadro::Tokens;

namespace
{
QColor toQColor(const T::Rgba &c)
{
    return QColor(c.r, c.g, c.b, c.a);
}

// Separable box blur on the alpha channel; three passes approximate a gaussian.
void blurAlpha(QImage &image, int radius)
{
    if (radius < 1) {
        return;
    }
    const int w = image.width();
    const int h = image.height();
    std::vector<int> alpha(size_t(w) * h);
    for (int y = 0; y < h; ++y) {
        const auto *line = reinterpret_cast<const QRgb *>(image.constScanLine(y));
        for (int x = 0; x < w; ++x) {
            alpha[size_t(y) * w + x] = qAlpha(line[x]);
        }
    }
    std::vector<int> tmp(alpha.size());
    const int window = 2 * radius + 1;
    auto pass = [&](bool horizontal) {
        const int outer = horizontal ? h : w;
        const int inner = horizontal ? w : h;
        for (int o = 0; o < outer; ++o) {
            auto at = [&](int i) -> int & {
                const int x = horizontal ? i : o;
                const int y = horizontal ? o : i;
                return alpha[size_t(y) * w + x];
            };
            int sum = 0;
            for (int i = -radius; i <= radius; ++i) {
                sum += at(std::clamp(i, 0, inner - 1));
            }
            for (int i = 0; i < inner; ++i) {
                const int x = horizontal ? i : o;
                const int y = horizontal ? o : i;
                tmp[size_t(y) * w + x] = sum / window;
                sum += at(std::min(i + radius + 1, inner - 1)) - at(std::max(i - radius, 0));
            }
        }
        alpha.swap(tmp);
    };
    for (int i = 0; i < 3; ++i) {
        pass(true);
        pass(false);
    }
    for (int y = 0; y < h; ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < w; ++x) {
            line[x] = qRgba(0, 0, 0, alpha[size_t(y) * w + x]);
        }
    }
}
} // namespace

Palette paletteFor(bool dark, bool active, bool highContrast, bool glass)
{
    const T::ColorSet &c = T::colors(dark, highContrast);
    Palette p;
    p.titleBar = toQColor(c.windowBackground);
    if (glass && !highContrast) {
        const T::Rgba &sidebar = dark ? T::darkMaterials.sidebar : T::lightMaterials.sidebar;
        p.titleBar = QColor(sidebar.r, sidebar.g, sidebar.b, sidebar.a);
    }
    p.title = toQColor(active ? c.label : c.tertiaryLabel);
    p.separator = toQColor(c.separator);
    p.outline = toQColor(c.separator);
    p.close = toQColor(c.trafficClose);
    p.minimize = toQColor(c.trafficMinimize);
    p.zoom = toQColor(c.trafficZoom);
    p.inactiveButton = toQColor(c.trafficInactive);
    p.glyph = toQColor(c.trafficGlyph);
    p.shadow = toQColor(c.shadow);
    const T::Rgba &popover = dark ? T::darkMaterials.popover : T::lightMaterials.popover;
    p.menuBackground = QColor(popover.r, popover.g, popover.b); // opaque
    p.menuText = toQColor(c.label);
    p.menuDisabledText = toQColor(c.tertiaryLabel);
    p.selection = toQColor(c.selection);
    p.selectionText = toQColor(c.accentForeground);
    p.accent = toQColor(c.accent);
    p.iconFrame = toQColor(c.secondaryLabel);
    return p;
}

QRegion titleBarRegion(const QRectF &bar, qreal radius)
{
    QPainterPath path;
    path.addRoundedRect(bar.adjusted(0, 0, 0, radius), radius, radius);
    return QRegion(path.toFillPolygon().toPolygon()).intersected(bar.toAlignedRect());
}

bool isDark(const QPalette &palette)
{
    return palette.color(QPalette::Window).lightnessF() < 0.5;
}

qreal titleBarHeight()
{
    return T::Size::titleBarHeight;
}
qreal cornerRadius()
{
    return T::Radius::large;
}
qreal resizeArea()
{
    return T::Size::windowResizeArea;
}
qreal buttonDiameter()
{
    return T::Size::trafficLightDiameter;
}
qreal buttonSpacing()
{
    return T::Size::trafficLightSpacing;
}
qreal buttonLeadingInset()
{
    return T::Spacing::s;
}

QFont titleFont()
{
    QFont font(QString::fromLatin1(T::fontFamily));
    font.setPixelSize(T::Text::headline.size);
    font.setWeight(QFont::Weight(T::Text::headline.weight));
    font.setLetterSpacing(QFont::AbsoluteSpacing, T::Text::headline.letterSpacing);
    return font;
}

FrameSpec frameFor(bool titled, bool maximized)
{
    FrameSpec spec;
    spec.resizeArea = maximized ? 0 : resizeArea();
    if (!titled) {
        return spec; // shadow only
    }
    spec.titleBarHeight = titleBarHeight();
    spec.cornerRadius = maximized ? 0 : cornerRadius();
    spec.buttons = true;
    spec.outline = !maximized;
    return spec;
}

TitleLayout layoutTitle(const QString &caption, qreal windowWidth, qreal buttonsRight, const QFontMetricsF &metrics)
{
    const qreal gap = T::Spacing::s;
    const qreal height = titleBarHeight();
    const qreal left = buttonsRight + gap;
    const qreal right = windowWidth - gap;
    if (right <= left) {
        return {QRectF(left, 0, 0, height), QString()};
    }
    const qreal textWidth = metrics.horizontalAdvance(caption);
    // Centered on the whole window when it fits symmetrically.
    const qreal symmetricWidth = windowWidth - 2 * left;
    if (textWidth <= symmetricWidth) {
        const qreal x = (windowWidth - textWidth) / 2;
        return {QRectF(x, 0, textWidth, height), caption};
    }
    // Otherwise use all space right of the buttons, then elide.
    const qreal available = right - left;
    const QString text = metrics.elidedText(caption, Qt::ElideRight, available);
    const qreal width = std::min(metrics.horizontalAdvance(text), available);
    const qreal x = std::clamp((windowWidth - width) / 2, left, right - width);
    return {QRectF(x, 0, width, height), text};
}

QColor buttonFill(Glyph glyph, const ButtonState &state, const Palette &palette)
{
    if (!state.enabled || !(state.windowActive || state.groupHovered)) {
        return palette.inactiveButton;
    }
    QColor fill;
    switch (glyph) {
    case Glyph::Close:
        fill = palette.close;
        break;
    case Glyph::Minimize:
        fill = palette.minimize;
        break;
    case Glyph::Zoom:
        fill = palette.zoom;
        break;
    }
    return state.pressed ? fill.darker(125) : fill;
}

void paintTrafficLight(QPainter *painter, const QRectF &rect, Glyph glyph, const ButtonState &state, const Palette &palette)
{
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    const qreal d = std::min(rect.width(), rect.height());
    const QRectF circle(rect.center().x() - d / 2, rect.center().y() - d / 2, d, d);

    painter->setPen(Qt::NoPen);
    painter->setBrush(buttonFill(glyph, state, palette));
    painter->drawEllipse(circle);

    if (state.enabled && state.groupHovered) {
        QPen pen(palette.glyph, std::max<qreal>(1.0, d * 0.11), Qt::SolidLine, Qt::RoundCap);
        painter->setPen(pen);
        const QPointF c = circle.center();
        const qreal a = d * 0.22; // half-length of glyph strokes
        switch (glyph) {
        case Glyph::Close:
            painter->drawLine(QPointF(c.x() - a, c.y() - a), QPointF(c.x() + a, c.y() + a));
            painter->drawLine(QPointF(c.x() - a, c.y() + a), QPointF(c.x() + a, c.y() - a));
            break;
        case Glyph::Minimize:
            painter->drawLine(QPointF(c.x() - a * 1.2, c.y()), QPointF(c.x() + a * 1.2, c.y()));
            break;
        case Glyph::Zoom:
            painter->drawLine(QPointF(c.x() - a * 1.2, c.y()), QPointF(c.x() + a * 1.2, c.y()));
            painter->drawLine(QPointF(c.x(), c.y() - a * 1.2), QPointF(c.x(), c.y() + a * 1.2));
            break;
        }
    }
    painter->restore();
}

QList<SnapLayout> snapLayouts()
{
    auto tr = [](const char *text) {
        return QString::fromUtf8(text);
    };
    return {
        {QStringLiteral("fill"), tr("Fill"), QRectF(0, 0, 1, 1), QString(), 0},
        {QStringLiteral("left-half"), tr("Left Half"), QRectF(0, 0, 0.5, 1), QStringLiteral("Window Quick Tile Left"), 1},
        {QStringLiteral("right-half"), tr("Right Half"), QRectF(0.5, 0, 0.5, 1), QStringLiteral("Window Quick Tile Right"), 1},
        {QStringLiteral("top-left"), tr("Top Left Quarter"), QRectF(0, 0, 0.5, 0.5), QStringLiteral("jadro-snap-top-left"), 2},
        {QStringLiteral("top-right"), tr("Top Right Quarter"), QRectF(0.5, 0, 0.5, 0.5), QStringLiteral("jadro-snap-top-right"), 2},
        {QStringLiteral("bottom-left"), tr("Bottom Left Quarter"), QRectF(0, 0.5, 0.5, 0.5), QStringLiteral("jadro-snap-bottom-left"), 2},
        {QStringLiteral("bottom-right"), tr("Bottom Right Quarter"), QRectF(0.5, 0.5, 0.5, 0.5), QStringLiteral("jadro-snap-bottom-right"), 2},
        {QStringLiteral("left-third"), tr("Left Third"), QRectF(0, 0, 1.0 / 3, 1), QStringLiteral("jadro-snap-left-third"), 3},
        {QStringLiteral("center-third"), tr("Center Third"), QRectF(1.0 / 3, 0, 1.0 / 3, 1), QStringLiteral("jadro-snap-center-third"), 3},
        {QStringLiteral("right-third"), tr("Right Third"), QRectF(2.0 / 3, 0, 1.0 / 3, 1), QStringLiteral("jadro-snap-right-third"), 3},
    };
}

void paintLayoutIcon(QPainter *painter, const QRectF &rect, const QRectF &cell, const Palette &palette)
{
    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    // A landscape "screen" centered in rect.
    const qreal w = rect.width();
    const qreal h = std::min(rect.height(), w * 0.7);
    const QRectF screen(rect.x(), rect.center().y() - h / 2, w, h);
    const qreal r = std::max<qreal>(1.5, w * 0.1);
    const qreal gap = std::max<qreal>(1.0, w * 0.06);

    painter->setPen(QPen(palette.iconFrame, std::max<qreal>(1.0, w * 0.05)));
    painter->setBrush(Qt::NoBrush);
    painter->drawRoundedRect(screen.adjusted(0.5, 0.5, -0.5, -0.5), r, r);

    const QRectF inner = screen.adjusted(gap, gap, -gap, -gap);
    const QRectF target(inner.x() + cell.x() * inner.width(), inner.y() + cell.y() * inner.height(),
                        cell.width() * inner.width(), cell.height() * inner.height());
    painter->setPen(Qt::NoPen);
    painter->setBrush(palette.accent);
    painter->drawRoundedRect(target.adjusted(gap / 4, gap / 4, -gap / 4, -gap / 4), r / 2, r / 2);
    painter->restore();
}

QImage layoutIcon(const QRectF &cell, const Palette &palette, int size, qreal devicePixelRatio)
{
    QImage image(QSize(size, size) * devicePixelRatio, QImage::Format_ARGB32_Premultiplied);
    image.setDevicePixelRatio(devicePixelRatio);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    paintLayoutIcon(&painter, QRectF(0, 0, size, size), cell, palette);
    return image;
}

QString snapMenuStyleSheet(const Palette &palette)
{
    auto css = [](const QColor &c) {
        return QStringLiteral("rgba(%1, %2, %3, %4)").arg(c.red()).arg(c.green()).arg(c.blue()).arg(c.alphaF(), 0, 'f', 3);
    };
    return QStringLiteral(
               "QMenu { background-color: %1; color: %2; border: 1px solid %3; border-radius: %4px; padding: %5px; }"
               "QMenu::item { padding: %6px %7px %6px %8px; border-radius: %9px; background: transparent; }"
               "QMenu::item:selected { background-color: %10; color: %11; }"
               "QMenu::item:disabled { color: %12; }"
               "QMenu::icon { padding-left: %8px; }"
               "QMenu::separator { height: 1px; background: %3; margin: %8px %6px; }")
        .arg(css(palette.menuBackground), css(palette.menuText), css(palette.separator))
        .arg(T::Radius::medium)
        .arg(T::Spacing::xxs + 1)
        .arg(T::Spacing::xxs)
        .arg(T::Spacing::l)
        .arg(T::Spacing::xs)
        .arg(T::Radius::small)
        .arg(css(palette.selection), css(palette.selectionText), css(palette.menuDisabledText));
}

int snapPopupDelay()
{
    return T::Motion::slow * 2; // 500 ms: long enough that passing over the button doesn't open it
}

ShadowImage makeShadow(qreal radius, int blur, int offsetY, const QColor &color)
{
    // Nine-patch: corners hold the rounded shadow, the middle stretches.
    const int spread = 3 * blur / 2; // box blur x3 reaches about 1.5 * radius
    const int corner = int(std::ceil(radius));
    const int inner = 2 * corner + 1; // smallest window the patch describes
    const QMarginsF padding(spread, std::max(0, spread - offsetY), spread, spread + offsetY);
    const QSize size(int(padding.left() + inner + padding.right()), int(padding.top() + inner + padding.bottom()));

    QImage image(size, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    {
        QPainter p(&image);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::black);
        p.drawRoundedRect(QRectF(padding.left(), padding.top() + offsetY, inner, inner), radius, radius);
    }
    blurAlpha(image, blur / 2);

    // Tint with the shadow color and cut out the window area so translucent windows don't show it.
    {
        QPainter p(&image);
        p.setCompositionMode(QPainter::CompositionMode_SourceIn);
        p.fillRect(image.rect(), color);
        p.setCompositionMode(QPainter::CompositionMode_DestinationOut);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen);
        p.setBrush(Qt::black);
        p.drawRoundedRect(QRectF(padding.left(), padding.top(), inner, inner), radius, radius);
    }
    const QRectF windowRect(padding.left(), padding.top(), inner, inner);
    const QRectF innerRect(QPointF(windowRect.left() + corner, windowRect.top() + corner), QSizeF(1, 1));
    return {image, windowRect, innerRect, padding};
}

} // namespace Jadro::Decoration
