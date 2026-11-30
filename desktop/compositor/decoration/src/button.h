#pragma once

#include "style.h"

#include <KDecoration3/DecorationButton>

namespace Jadro::Decoration
{

class Decoration;

// One traffic light: close, minimize or zoom (maximize).
class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT

public:
    Button(KDecoration3::DecorationButtonType type, Decoration *decoration);

    void paint(QPainter *painter, const QRectF &repaintArea) override;

    // Nullptr for button types JadroOS doesn't show.
    static Button *create(KDecoration3::DecorationButtonType type, Decoration *decoration);

private:
    Glyph m_glyph;
};

} // namespace Jadro::Decoration
