#include "decoration.h"
#include "button.h"

#include <jadro/tokens.h>

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>

#include <QFontMetricsF>
#include <QHoverEvent>
#include <QPainter>
#include <QPainterPath>

namespace Jadro::Decoration
{

namespace T = Jadro::Tokens;

Decoration::Decoration(QObject *parent, const QVariantList &args)
    : KDecoration3::Decoration(parent, args)
{
}

Decoration::~Decoration() = default;

bool Decoration::init()
{
    auto *w = window();

    // macOS order, fixed: close, minimize, zoom. The user's button layout setting is ignored on purpose.
    m_buttons = new KDecoration3::DecorationButtonGroup(this);
    m_buttons->setSpacing(buttonSpacing());
    for (auto type : {KDecoration3::DecorationButtonType::Close,
                      KDecoration3::DecorationButtonType::Minimize,
                      KDecoration3::DecorationButtonType::Maximize}) {
        m_buttons->addButton(Button::create(type, this));
    }

    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::updateAll);
    connect(w, &KDecoration3::DecoratedWindow::paletteChanged, this, &Decoration::updateAll);
    connect(w, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::updateAll);
    connect(w, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::updateGeometry);
    connect(w, &KDecoration3::DecoratedWindow::captionChanged, this, [this]() {
        update(titleBar());
    });
    connect(settings().get(), &KDecoration3::DecorationSettings::reconfigured, this, &Decoration::updateAll);

    updateAll();
    return true;
}

bool Decoration::isMaximized() const
{
    return window()->isMaximized();
}

void Decoration::updateAll()
{
    updatePalette();
    updateGeometry();
    updateShadow();
    update();
}

void Decoration::updatePalette()
{
    m_dark = isDark(window()->palette());
    m_palette = paletteFor(m_dark, window()->isActive());
}

void Decoration::updateGeometry()
{
    const qreal width = window()->width();
    const qreal bar = titleBarHeight();
    const bool maximized = isMaximized();

    setBorders(QMarginsF(0, bar, 0, 0));
    const qreal resize = maximized ? 0 : resizeArea();
    setResizeOnlyBorders(QMarginsF(resize, resize, resize, resize));
    setTitleBar(QRectF(0, 0, width, bar));

    const qreal radius = maximized ? 0 : cornerRadius();
    setBorderRadius(KDecoration3::BorderRadius(radius));
    setBorderOutline(maximized ? KDecoration3::BorderOutline()
                               : KDecoration3::BorderOutline(T::Size::hairline, m_palette.outline, KDecoration3::BorderRadius(radius)));
    setOpaque(maximized);

    m_buttons->setPos(QPointF(buttonLeadingInset(), (bar - buttonDiameter()) / 2));
}

void Decoration::updateShadow()
{
    const auto spec = window()->isActive() ? T::Shadows::window : T::Shadows::popover;
    const ShadowImage shadowImage = makeShadow(cornerRadius(), spec.blur, spec.offsetY, m_palette.shadow);
    auto shadow = std::make_shared<KDecoration3::DecorationShadow>();
    shadow->setShadow(shadowImage.image);
    shadow->setPadding(shadowImage.padding);
    shadow->setInnerShadowRect(shadowImage.innerRect);
    setShadow(shadow);
}

void Decoration::setButtonsHovered(bool hovered)
{
    if (m_buttonsHovered == hovered) {
        return;
    }
    m_buttonsHovered = hovered;
    update(m_buttons->geometry());
}

void Decoration::hoverMoveEvent(QHoverEvent *event)
{
    // Hovering anywhere over the three lights shows all glyphs, like the reference.
    setButtonsHovered(m_buttons->geometry().adjusted(-2, -2, 2, 2).contains(event->position()));
    KDecoration3::Decoration::hoverMoveEvent(event);
}

void Decoration::hoverLeaveEvent(QHoverEvent *event)
{
    setButtonsHovered(false);
    KDecoration3::Decoration::hoverLeaveEvent(event);
}

void Decoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    const QRectF bar = titleBar();
    const qreal radius = isMaximized() ? 0 : cornerRadius();

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(m_palette.titleBar);
    // Rounded top corners only; the bottom of the title bar meets the window content.
    QPainterPath path;
    path.addRoundedRect(bar.adjusted(0, 0, 0, radius), radius, radius);
    painter->setClipRect(bar);
    painter->drawPath(path);
    painter->setClipping(false);

    // Hairline between title bar and content.
    painter->setBrush(m_palette.separator);
    painter->drawRect(QRectF(bar.left(), bar.bottom() - T::Size::hairline, bar.width(), T::Size::hairline));

    // Title, centered on the window.
    const QFont font = titleFont();
    const QFontMetricsF metrics(font);
    const TitleLayout title = layoutTitle(window()->caption(), bar.width(), m_buttons->geometry().right(), metrics);
    if (!title.text.isEmpty()) {
        painter->setFont(font);
        painter->setPen(m_palette.title);
        painter->drawText(title.rect, Qt::AlignCenter | Qt::TextSingleLine, title.text);
    }
    painter->restore();

    m_buttons->paint(painter, repaintArea);
}

} // namespace Jadro::Decoration
