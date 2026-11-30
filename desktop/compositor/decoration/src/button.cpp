#include "button.h"
#include "decoration.h"

#include <KDecoration3/DecoratedWindow>

namespace Jadro::Decoration
{

namespace
{
Glyph glyphFor(KDecoration3::DecorationButtonType type)
{
    switch (type) {
    case KDecoration3::DecorationButtonType::Minimize:
        return Glyph::Minimize;
    case KDecoration3::DecorationButtonType::Maximize:
        return Glyph::Zoom;
    default:
        return Glyph::Close;
    }
}
} // namespace

Button::Button(KDecoration3::DecorationButtonType type, Decoration *decoration)
    : KDecoration3::DecorationButton(type, decoration, decoration)
    , m_glyph(glyphFor(type))
{
    const qreal d = buttonDiameter();
    setGeometry(QRectF(0, 0, d, d));
    if (type == KDecoration3::DecorationButtonType::Maximize) {
        // Left click maximizes; middle/right click maximize in one direction (KWin's convention).
        setAcceptedButtons(Qt::LeftButton | Qt::MiddleButton | Qt::RightButton);
    }

    auto *window = decoration->window();
    auto syncEnabled = [this, window, type]() {
        switch (type) {
        case KDecoration3::DecorationButtonType::Close:
            setEnabled(window->isCloseable());
            break;
        case KDecoration3::DecorationButtonType::Minimize:
            setEnabled(window->isMinimizeable());
            break;
        case KDecoration3::DecorationButtonType::Maximize:
            setEnabled(window->isMaximizeable());
            break;
        default:
            break;
        }
    };
    syncEnabled();
    connect(window, &KDecoration3::DecoratedWindow::closeableChanged, this, syncEnabled);
    connect(window, &KDecoration3::DecoratedWindow::minimizeableChanged, this, syncEnabled);
    connect(window, &KDecoration3::DecoratedWindow::maximizeableChanged, this, syncEnabled);
    connect(this, &DecorationButton::pressedChanged, this, [this]() {
        update();
    });
}

Button *Button::create(KDecoration3::DecorationButtonType type, Decoration *decoration)
{
    switch (type) {
    case KDecoration3::DecorationButtonType::Close:
    case KDecoration3::DecorationButtonType::Minimize:
    case KDecoration3::DecorationButtonType::Maximize:
        return new Button(type, decoration);
    default:
        return nullptr;
    }
}

void Button::paint(QPainter *painter, const QRectF &repaintArea)
{
    Q_UNUSED(repaintArea)
    const auto *deco = static_cast<const Decoration *>(decoration());
    ButtonState state;
    state.enabled = isEnabled();
    state.windowActive = deco->window()->isActive();
    state.groupHovered = deco->buttonsHovered();
    state.pressed = isPressed();
    paintTrafficLight(painter, geometry(), m_glyph, state, deco->palette());
}

} // namespace Jadro::Decoration
