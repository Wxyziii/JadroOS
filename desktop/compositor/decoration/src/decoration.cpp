#include "decoration.h"
#include "button.h"

#include <jadro/tokens.h>

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>

#include <QAction>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QFontMetricsF>
#include <QIcon>
#include <QMenu>
#include <QPixmap>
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

    // Shadow-only decorations (around client-side decorated windows) get no buttons.
    if (isTitled()) {
        // macOS order, fixed: close, minimize, zoom. The user's button layout setting is ignored on purpose.
        m_buttons = new KDecoration3::DecorationButtonGroup(this);
        m_buttons->setSpacing(buttonSpacing());
        for (auto type : {KDecoration3::DecorationButtonType::Close,
                          KDecoration3::DecorationButtonType::Minimize,
                          KDecoration3::DecorationButtonType::Maximize}) {
            m_buttons->addButton(Button::create(type, this));
        }
        for (auto *button : m_buttons->buttons()) {
            if (button->type() == KDecoration3::DecorationButtonType::Maximize)
                m_zoomButton = button;
        }
        m_snapTimer.setSingleShot(true);
        m_snapTimer.setInterval(snapPopupDelay());
        connect(&m_snapTimer, &QTimer::timeout, this, &Decoration::showSnapMenu);
        if (m_zoomButton) {
            connect(m_zoomButton, &KDecoration3::DecorationButton::hoveredChanged, this, &Decoration::zoomHoverChanged);
            // Clicking zooms as before; it never also opens the popup.
            connect(m_zoomButton, &KDecoration3::DecorationButton::pressedChanged, this, [this](bool pressed) {
                if (pressed)
                    m_snapTimer.stop();
            });
        }
    }

    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, &Decoration::updateAll);
    connect(w, &KDecoration3::DecoratedWindow::paletteChanged, this, &Decoration::updateAll);
    connect(w, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::updateAll);
    connect(w, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::updateGeometry);
    connect(w, &KDecoration3::DecoratedWindow::captionChanged, this, [this]() {
        update(titleBar());
    });
    connect(settings().get(), &KDecoration3::DecorationSettings::reconfigured, this, &Decoration::updateAll);
    // The shell reconfigures KWin after it switched blur on or off.
    connect(settings().get(), &KDecoration3::DecorationSettings::reconfigured, this, &Decoration::checkBlur);

    updateAll();
    checkBlur();
    return true;
}

bool Decoration::isMaximized() const
{
    return window()->isMaximized();
}

bool Decoration::isTitled() const
{
    return style() != KDecoration3::Style::Shadow;
}

FrameSpec Decoration::frame() const
{
    return frameFor(isTitled(), isMaximized());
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
    m_palette = paletteFor(m_dark, window()->isActive(), false, m_glass);
}

void Decoration::updateGeometry()
{
    const FrameSpec f = frame();
    const qreal width = window()->width();

    setBorders(QMarginsF(0, f.titleBarHeight, 0, 0));
    setResizeOnlyBorders(QMarginsF(f.resizeArea, f.resizeArea, f.resizeArea, f.resizeArea));
    setTitleBar(QRectF(0, 0, width, f.titleBarHeight));
    setBorderRadius(KDecoration3::BorderRadius(f.cornerRadius));
    setBorderOutline(f.outline ? KDecoration3::BorderOutline(T::Size::hairline, m_palette.outline, KDecoration3::BorderRadius(f.cornerRadius))
                               : KDecoration3::BorderOutline());
    setOpaque(isTitled() && isMaximized() && !m_glass);
    setBlurRegion(isTitled() && m_glass ? titleBarRegion(titleBar(), f.cornerRadius) : QRegion());

    if (m_buttons) {
        m_buttons->setPos(QPointF(buttonLeadingInset(), (f.titleBarHeight - buttonDiameter()) / 2));
    }
}

void Decoration::checkBlur()
{
    if (!isTitled())
        return;
    // The Effects object lives inside KWin: a blocking call from here would wait on ourselves.
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"),
                                                          QStringLiteral("org.kde.kwin.Effects"), QStringLiteral("isEffectLoaded"));
    message << QStringLiteral("blur");
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *done) {
        const QDBusPendingReply<bool> reply = *done;
        const bool glass = reply.isValid() && reply.value();
        done->deleteLater();
        if (glass != m_glass) {
            m_glass = glass;
            updateAll();
        }
    });
}

void Decoration::updateShadow()
{
    const auto spec = window()->isActive() ? T::Shadows::window : T::Shadows::popover;
    const ShadowImage shadowImage = makeShadow(frame().cornerRadius, spec.blur, spec.offsetY, m_palette.shadow);
    auto shadow = std::make_shared<KDecoration3::DecorationShadow>();
    shadow->setShadow(shadowImage.image);
    shadow->setPadding(shadowImage.padding);
    shadow->setInnerShadowRect(shadowImage.innerRect);
    setShadow(shadow);
}

void Decoration::setButtonsHovered(bool hovered)
{
    if (!m_buttons || m_buttonsHovered == hovered) {
        return;
    }
    m_buttonsHovered = hovered;
    update(m_buttons->geometry());
}

// The popup's layouts act on the active window (KWin's and the JadroOS Snap script's shortcut
// actions), and a decoration can't activate its own window, so it's offered on the active
// window only. Clicking the green button still zooms any window.
void Decoration::zoomHoverChanged(bool hovered)
{
    if (hovered && window()->isActive() && window()->isMaximizeable() && !m_snapMenu)
        m_snapTimer.start();
    else
        m_snapTimer.stop();
}

void Decoration::showSnapMenu()
{
    if (!m_zoomButton || !m_zoomButton->isHovered() || m_zoomButton->isPressed() || !window()->isActive())
        return;
    // The button's own tooltip ("Maximize") would sit on top of the menu's first item.
    requestHideToolTip();
    auto *menu = new QMenu();
    menu->setAttribute(Qt::WA_DeleteOnClose);
    menu->setAttribute(Qt::WA_TranslucentBackground); // rounded corners
    menu->setStyleSheet(snapMenuStyleSheet(m_palette));
    menu->setTitle(QStringLiteral("Snap layouts"));
    const qreal dpr = window()->scale() > 0 ? window()->scale() : 1.0;
    int group = -1;
    for (const SnapLayout &layout : snapLayouts()) {
        if (group >= 0 && layout.group != group)
            menu->addSeparator();
        group = layout.group;
        // The highlighted item sits on the selection color: draw its diagram in the selection's text color.
        Palette onSelection = m_palette;
        onSelection.accent = m_palette.selectionText;
        onSelection.iconFrame = m_palette.selectionText;
        QIcon icon(QPixmap::fromImage(layoutIcon(layout.cell, m_palette, 24, dpr)));
        const QPixmap highlighted = QPixmap::fromImage(layoutIcon(layout.cell, onSelection, 24, dpr));
        icon.addPixmap(highlighted, QIcon::Active);
        icon.addPixmap(highlighted, QIcon::Selected);
        QAction *action = menu->addAction(icon, layout.label);
        action->setObjectName(layout.id);
        connect(action, &QAction::triggered, this, [this, layout]() {
            applySnapLayout(layout);
        });
    }
    m_snapMenu = menu;
    KDecoration3::Positioner positioner;
    positioner.setAnchorRect(m_zoomButton->geometry());
    popup(positioner, menu);
}

void Decoration::applySnapLayout(const SnapLayout &layout)
{
    if (layout.shortcut.isEmpty()) {
        requestToggleMaximization(Qt::LeftButton);
        return;
    }
    // KGlobalAccel lives inside KWin: a blocking call from here would wait on ourselves.
    QDBusMessage message = QDBusMessage::createMethodCall(QStringLiteral("org.kde.kglobalaccel"),
                                                          QStringLiteral("/component/kwin"),
                                                          QStringLiteral("org.kde.kglobalaccel.Component"),
                                                          QStringLiteral("invokeShortcut"));
    message << layout.shortcut;
    QDBusConnection::sessionBus().send(message); // fire and forget, never blocks
}

void Decoration::hoverMoveEvent(QHoverEvent *event)
{
    // Hovering anywhere over the three lights shows all glyphs, like the reference.
    setButtonsHovered(m_buttons && m_buttons->geometry().adjusted(-2, -2, 2, 2).contains(event->position()));
    KDecoration3::Decoration::hoverMoveEvent(event);
}

void Decoration::hoverLeaveEvent(QHoverEvent *event)
{
    setButtonsHovered(false);
    KDecoration3::Decoration::hoverLeaveEvent(event);
}

void Decoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    if (!isTitled()) {
        return; // shadow only: the app draws its own frame
    }
    const QRectF bar = titleBar();
    const qreal radius = frame().cornerRadius;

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
