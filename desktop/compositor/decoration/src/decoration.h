// JadroOS window decoration: traffic lights on the left, centered title, rounded corners,
// soft shadow, light/dark from the window's color scheme.
#pragma once

#include "style.h"

#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButtonGroup>

#include <QPointer>
#include <QTimer>
#include <QVariantList>

class QMenu;

namespace Jadro::Decoration
{

class Decoration : public KDecoration3::Decoration
{
    Q_OBJECT

public:
    explicit Decoration(QObject *parent = nullptr, const QVariantList &args = QVariantList());
    ~Decoration() override;

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    const Palette &palette() const
    {
        return m_palette;
    }
    bool buttonsHovered() const
    {
        return m_buttonsHovered;
    }

protected:
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

private:
    void updateAll();
    void updatePalette();
    void updateGeometry();
    void updateShadow();
    // Glass while KWin's blur effect runs (the shell loads or unloads it).
    void checkBlur();
    void setButtonsHovered(bool hovered);
    // Snap layout popup on the green button (T2.3).
    void zoomHoverChanged(bool hovered);
    void showSnapMenu();
    void applySnapLayout(const SnapLayout &layout);
    bool isMaximized() const;
    bool isTitled() const;
    FrameSpec frame() const;

    KDecoration3::DecorationButtonGroup *m_buttons = nullptr;
    Palette m_palette;
    bool m_dark = false;
    bool m_glass = false;
    bool m_buttonsHovered = false;
    KDecoration3::DecorationButton *m_zoomButton = nullptr;
    QTimer m_snapTimer;
    QPointer<QMenu> m_snapMenu;
};

} // namespace Jadro::Decoration
