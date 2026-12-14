// SPDX-License-Identifier: GPL-2.0-or-later
#pragma once

#include <effect/effect.h>

#include <QColor>
#include <QElapsedTimer>
#include <QHash>
#include <QList>
#include <QTimer>

namespace KWin
{

// Reads a thin strip at the top of each decorated window's content and sets it on the window's decoration as the
// dynamic property "ngTopTone": a list of colours from left to right, or an empty list when the content there is
// translucent (a window that already blends with the desktop is left alone). The decoration decides what to draw.
class TitleToneEffect : public Effect
{
    Q_OBJECT

public:
    TitleToneEffect();

    static bool supported();

    bool paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &deviceRegion, LogicalOutput *screen) override;
    bool isActive() const override;
    int requestedEffectChainPosition() const override
    {
        return 99; // after the others: the strip is read as the window is shown
    }

private:
    struct Watched {
        bool wanted = true; // to be read at the next paint
        qint64 readAt = -1; // when it was last read (ms of m_clock)
        QList<QColor> tone;
        bool told = false;
    };
    void watch(EffectWindow *window);
    void want(EffectWindow *window);
    void read(EffectWindow *window, Watched &state);
    void tell(EffectWindow *window, Watched &state, const QList<QColor> &tone);

    QHash<EffectWindow *, Watched> m_windows;
    QElapsedTimer m_clock;
    QTimer m_later; // a change that came too soon after a reading is read when the pause is over
};

}
