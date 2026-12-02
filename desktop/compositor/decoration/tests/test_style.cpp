// Unit tests for the decoration's style layer (colors, title layout, traffic lights, shadow).
#include "style.h"

#include <jadro/tokens.h>

#include <QFile>
#include <QFontMetricsF>
#include <QPainter>
#include <QTest>

using namespace Jadro::Decoration;
namespace T = Jadro::Tokens;

namespace
{
QColor q(const T::Rgba &c)
{
    return QColor(c.r, c.g, c.b, c.a);
}

// Renders one traffic light into a fresh transparent image.
QImage render(Glyph glyph, const ButtonState &state, const Palette &palette, int size = 48)
{
    QImage image(size, size, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    paintTrafficLight(&painter, QRectF(0, 0, size, size), glyph, state, palette);
    return image;
}
} // namespace

class TestStyle : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void paletteComesFromTokens()
    {
        const Palette light = paletteFor(false, true);
        QCOMPARE(light.titleBar, q(T::lightColors.windowBackground));
        QCOMPARE(light.title, q(T::lightColors.label));
        QCOMPARE(light.close, q(T::lightColors.trafficClose));
        QCOMPARE(light.shadow, q(T::lightColors.shadow));

        const Palette dark = paletteFor(true, true);
        QCOMPARE(dark.titleBar, q(T::darkColors.windowBackground));
        QVERIFY(dark.titleBar.lightnessF() < light.titleBar.lightnessF());
    }

    void inactiveTitleIsDimmed()
    {
        QCOMPARE(paletteFor(false, false).title, q(T::lightColors.tertiaryLabel));
        QCOMPARE(paletteFor(true, false).title, q(T::darkColors.tertiaryLabel));
    }

    void glassTitleBar()
    {
        for (bool dark : {false, true}) {
            QCOMPARE(paletteFor(dark, true).titleBar.alpha(), 255);
            QVERIFY(paletteFor(dark, true, false, true).titleBar.alpha() < 255);
            QCOMPARE(paletteFor(dark, true, true, true).titleBar.alpha(), 255); // high contrast wins
            QCOMPARE(paletteFor(dark, true, false, true).title, paletteFor(dark, true).title);
        }
        const QRegion region = titleBarRegion(QRectF(0, 0, 200, 28), 16);
        QVERIFY(!region.contains(QPoint(0, 0))); // rounded top corners
        QVERIFY(!region.contains(QPoint(199, 0)));
        QVERIFY(region.contains(QPoint(100, 0)));
        QVERIFY(region.contains(QPoint(0, 27)));
        QCOMPARE(region.boundingRect().height(), 28);
        QVERIFY(titleBarRegion(QRectF(0, 0, 200, 28), 0).contains(QPoint(0, 0))); // maximized
    }

    void highContrastPalette()
    {
        QCOMPARE(paletteFor(false, true, true).title, q(T::lightHighContrastColors.label));
    }

    void darkDetectionFromWindowPalette()
    {
        QPalette p;
        p.setColor(QPalette::Window, QColor(0x2a, 0x2a, 0x2d));
        QVERIFY(isDark(p));
        p.setColor(QPalette::Window, QColor(0xef, 0xf0, 0xf1));
        QVERIFY(!isDark(p));
    }

    void metricsComeFromTokens()
    {
        QCOMPARE(titleBarHeight(), qreal(T::Size::titleBarHeight));
        QCOMPARE(cornerRadius(), qreal(T::Radius::large));
        QCOMPARE(buttonDiameter(), qreal(T::Size::trafficLightDiameter));
        QCOMPARE(titleFont().pixelSize(), T::Text::headline.size);
        QCOMPARE(titleFont().weight(), QFont::DemiBold);
    }

    void titledFrame()
    {
        const FrameSpec f = frameFor(true, false);
        QCOMPARE(f.titleBarHeight, titleBarHeight());
        QCOMPARE(f.cornerRadius, cornerRadius());
        QCOMPARE(f.resizeArea, resizeArea());
        QVERIFY(f.buttons);
        QVERIFY(f.outline);
    }

    void maximizedFrameIsSquare()
    {
        const FrameSpec f = frameFor(true, true);
        QCOMPARE(f.titleBarHeight, titleBarHeight());
        QCOMPARE(f.cornerRadius, 0.0);
        QCOMPARE(f.resizeArea, 0.0);
        QVERIFY(f.buttons);
        QVERIFY(!f.outline);
    }

    void shadowOnlyFrameHasNoTitleBarOrButtons()
    {
        // Codex review on PR #11: KWin uses the shadow style around client-side decorated windows.
        const FrameSpec f = frameFor(false, false);
        QCOMPARE(f.titleBarHeight, 0.0);
        QVERIFY(!f.buttons);
        QVERIFY(!f.outline);
        QCOMPARE(f.cornerRadius, 0.0); // never clip the app's own corners
        QCOMPARE(f.resizeArea, resizeArea());
        const ShadowImage s = makeShadow(f.cornerRadius, T::Shadows::window.blur, T::Shadows::window.offsetY, QColor(0, 0, 0, 128));
        QVERIFY(!s.image.isNull());
        QCOMPARE(s.innerRect.size(), QSizeF(1, 1));
    }

    void titleIsCenteredOnTheWindow()
    {
        const QFontMetricsF m(titleFont());
        const TitleLayout t = layoutTitle(QStringLiteral("Documents"), 800, 60, m);
        QCOMPARE(t.text, QStringLiteral("Documents"));
        QVERIFY(qAbs(t.rect.center().x() - 400) < 0.5);
        QCOMPARE(t.rect.height(), titleBarHeight());
    }

    void longTitleNeverOverlapsButtonsAndIsElided()
    {
        const QFontMetricsF m(titleFont());
        const QString caption(200, QLatin1Char('W'));
        const qreal buttonsRight = 60;
        const TitleLayout t = layoutTitle(caption, 500, buttonsRight, m);
        QVERIFY(t.rect.left() >= buttonsRight);
        QVERIFY(t.rect.right() <= 500);
        QVERIFY(t.text.size() < caption.size());
        QVERIFY(t.text.endsWith(QChar(0x2026))); // …
    }

    void mediumTitleShiftsRightInsteadOfEliding()
    {
        // Too wide to center symmetrically, but fits right of the buttons: keep it whole.
        const QFontMetricsF m(titleFont());
        const QString caption(30, QLatin1Char('n'));
        const qreal width = m.horizontalAdvance(caption) + 2 * 60 + 2 * T::Spacing::s - 40;
        const TitleLayout t = layoutTitle(caption, width, 60, m);
        QCOMPARE(t.text, caption);
        QVERIFY(t.rect.left() >= 60 + T::Spacing::s - 0.01);
    }

    void tinyWindowHasNoTitle()
    {
        const QFontMetricsF m(titleFont());
        const TitleLayout t = layoutTitle(QStringLiteral("Hello"), 50, 60, m);
        QVERIFY(t.text.isEmpty());
        QCOMPARE(t.rect.width(), 0.0);
    }

    void buttonColors()
    {
        const Palette p = paletteFor(false, true);
        ButtonState active;
        QCOMPARE(buttonFill(Glyph::Close, active, p), p.close);
        QCOMPARE(buttonFill(Glyph::Minimize, active, p), p.minimize);
        QCOMPARE(buttonFill(Glyph::Zoom, active, p), p.zoom);

        ButtonState inactive;
        inactive.windowActive = false;
        QCOMPARE(buttonFill(Glyph::Close, inactive, p), p.inactiveButton);
        inactive.groupHovered = true;
        QCOMPARE(buttonFill(Glyph::Close, inactive, p), p.close); // hover shows color on inactive windows

        ButtonState disabled;
        disabled.enabled = false;
        disabled.groupHovered = true;
        QCOMPARE(buttonFill(Glyph::Zoom, disabled, p), p.inactiveButton);

        ButtonState pressed;
        pressed.pressed = true;
        QVERIFY(buttonFill(Glyph::Close, pressed, p).lightnessF() < p.close.lightnessF());
    }

    void glyphOnlyWhenHovered()
    {
        const Palette p = paletteFor(false, true);
        ButtonState state;
        const QImage plain = render(Glyph::Close, state, p);
        // Center pixel is the plain fill without hover...
        QCOMPARE(QColor(plain.pixel(24, 24)).rgb(), p.close.rgb());
        // ...corners stay transparent (it's a circle).
        QCOMPARE(qAlpha(plain.pixel(1, 1)), 0);

        state.groupHovered = true;
        const QImage hovered = render(Glyph::Close, state, p);
        QVERIFY2(QColor(hovered.pixel(24, 24)).lightnessF() < p.close.lightnessF() - 0.1, "X glyph darkens the center");

        // Minimize glyph is horizontal: center dark, but straight above the center is plain fill.
        const QImage minimize = render(Glyph::Minimize, state, p);
        QVERIFY(QColor(minimize.pixel(24, 24)).lightnessF() < p.minimize.lightnessF() - 0.1);
        QCOMPARE(QColor(minimize.pixel(24, 14)).rgb(), p.minimize.rgb());
    }

    void disabledButtonHasNoGlyph()
    {
        const Palette p = paletteFor(false, true);
        ButtonState state;
        state.enabled = false;
        state.groupHovered = true;
        const QImage image = render(Glyph::Close, state, p);
        // Gray translucent dot, no dark glyph stroke in the middle.
        const QColor center = QColor::fromRgba(image.pixel(24, 24));
        const QColor ring = QColor::fromRgba(image.pixel(24, 8));
        QCOMPARE(center.rgba(), ring.rgba());
    }

    void shadowGeometry()
    {
        const auto spec = T::Shadows::window;
        const ShadowImage s = makeShadow(cornerRadius(), spec.blur, spec.offsetY, QColor(0, 0, 0, 128));
        QVERIFY(!s.image.isNull());
        QCOMPARE(s.image.width(), int(s.padding.left() + s.windowRect.width() + s.padding.right()));
        QCOMPARE(s.image.height(), int(s.padding.top() + s.windowRect.height() + s.padding.bottom()));
        QVERIFY2(s.padding.bottom() > s.padding.top(), "shadow falls downwards");
        QVERIFY(s.windowRect.width() >= 2 * cornerRadius());
    }

    void shadowCornersAreNotSkipped()
    {
        // KWin draws nothing inside innerRect. It must not reach the rounded corners,
        // or the shadow gets square notches there (seen in the nested session).
        const ShadowImage s = makeShadow(cornerRadius(), 48, 16, QColor(0, 0, 0, 128));
        QCOMPARE(s.innerRect.size(), QSizeF(1, 1));
        QVERIFY(s.windowRect.contains(s.innerRect));
        QVERIFY(s.innerRect.left() - s.windowRect.left() >= cornerRadius());
        QVERIFY(s.windowRect.bottom() - s.innerRect.bottom() >= cornerRadius() - 1);
        // Just outside the rounded corner curve (inside the window's bounding box) the shadow is drawn.
        const QPoint cornerGap = s.windowRect.bottomLeft().toPoint() + QPoint(1, -2);
        QVERIFY(qAlpha(s.image.pixel(cornerGap)) > 0);
    }

    void shadowFadesOutAndSparesTheWindow()
    {
        const auto spec = T::Shadows::window;
        const ShadowImage s = makeShadow(cornerRadius(), spec.blur, spec.offsetY, QColor(0, 0, 0, 200));
        const int cx = s.image.width() / 2;
        // Under the window (inside innerRect) nothing is drawn.
        QCOMPARE(qAlpha(s.image.pixel(s.windowRect.center().toPoint())), 0);
        // Just below the window the shadow is visible; at the image edge it is gone.
        const int below = int(s.windowRect.bottom()) + 4;
        QVERIFY(qAlpha(s.image.pixel(cx, below)) > 10);
        QVERIFY(qAlpha(s.image.pixel(cx, s.image.height() - 1)) < qAlpha(s.image.pixel(cx, below)));
        QCOMPARE(qAlpha(s.image.pixel(0, 0)), 0);
    }

    void snapLayoutsCoverTheScreenSensibly()
    {
        const auto layouts = snapLayouts();
        QCOMPARE(layouts.size(), 10);
        QStringList ids;
        for (const SnapLayout &l : layouts) {
            QVERIFY2(!ids.contains(l.id), qPrintable(l.id));
            ids << l.id;
            QVERIFY(!l.label.isEmpty());
            QVERIFY(QRectF(0, 0, 1, 1).contains(l.cell.adjusted(0.001, 0.001, -0.001, -0.001)));
            QVERIFY(l.cell.width() > 0 && l.cell.height() > 0);
        }
        // Fill acts through the decoration; every other layout names a shortcut action.
        QCOMPARE(layouts.first().id, QStringLiteral("fill"));
        QVERIFY(layouts.first().shortcut.isEmpty());
        for (int i = 1; i < layouts.size(); ++i)
            QVERIFY(!layouts[i].shortcut.isEmpty());
        // Groups are in order, so separators fall between halves, quarters and thirds.
        for (int i = 1; i < layouts.size(); ++i)
            QVERIFY(layouts[i].group >= layouts[i - 1].group);
    }

    void snapLayoutShortcutsMatchTheSnapScript()
    {
        // The quarters and thirds are T2.2's actions (desktop/compositor/scripts/snap); a renamed
        // action there must fail here rather than silently doing nothing.
        QFile script(QStringLiteral(JADRO_SNAP_SCRIPT));
        QVERIFY2(script.open(QIODevice::ReadOnly), JADRO_SNAP_SCRIPT);
        const QString code = QString::fromUtf8(script.readAll());
        for (const SnapLayout &l : snapLayouts()) {
            if (!l.shortcut.startsWith(QStringLiteral("jadro-snap-")))
                continue;
            const QString name = l.shortcut.mid(QStringLiteral("jadro-snap-").size());
            QVERIFY2(code.contains(QStringLiteral("[\"%1\"").arg(name)), qPrintable(l.shortcut));
        }
    }

    void layoutIconFillsTheTargetCell()
    {
        const Palette p = paletteFor(false, true);
        const QImage left = layoutIcon(QRectF(0, 0, 0.5, 1), p, 32);
        QCOMPARE(left.size(), QSize(32, 32));
        // Middle of the left half is accent; middle of the right half is not.
        QCOMPARE(QColor(left.pixel(9, 16)).rgb(), p.accent.rgb());
        QVERIFY(QColor::fromRgba(left.pixel(23, 16)).rgba() != p.accent.rgba());
        const QImage right = layoutIcon(QRectF(0.5, 0, 0.5, 1), p, 32);
        QCOMPARE(QColor(right.pixel(23, 16)).rgb(), p.accent.rgb());
        const QImage hidpi = layoutIcon(QRectF(0, 0, 1, 1), p, 32, 2.0);
        QCOMPARE(hidpi.size(), QSize(64, 64));
    }

    void snapMenuStyleSheetUsesTokens()
    {
        const Palette light = paletteFor(false, true);
        const QString css = snapMenuStyleSheet(light);
        QVERIFY(css.contains(QStringLiteral("border-radius: %1px").arg(T::Radius::medium)));
        QVERIFY(css.contains(QStringLiteral("rgba(%1, %2, %3, 1.000)").arg(light.selection.red()).arg(light.selection.green()).arg(light.selection.blue())));
        QCOMPARE(light.menuBackground.alpha(), 255);
        const Palette dark = paletteFor(true, true);
        QVERIFY(snapMenuStyleSheet(dark) != css);
        QVERIFY(dark.menuBackground.lightnessF() < light.menuBackground.lightnessF());
        // The selected item's text stays readable on the selection color.
        QVERIFY(qAbs(light.selectionText.lightnessF() - light.selection.lightnessF()) > 0.3);
    }

    void popupDelayIsDeliberate()
    {
        QVERIFY(snapPopupDelay() >= 300 && snapPopupDelay() <= 1000);
    }

    void zeroBlurShadowDoesNotCrash()
    {
        const ShadowImage s = makeShadow(cornerRadius(), 0, 0, QColor(0, 0, 0, 100));
        QVERIFY(!s.image.isNull());
        QCOMPARE(s.padding, QMarginsF(0, 0, 0, 0));
    }
};

QTEST_MAIN(TestStyle)
#include "test_style.moc"
