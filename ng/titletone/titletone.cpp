// SPDX-License-Identifier: GPL-2.0-or-later
#include "titletone.h"

#include <core/rendertarget.h>
#include <core/renderviewport.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <opengl/glframebuffer.h>
#include <opengl/gltexture.h>

#include <KDecoration3/Decoration>

#include <QImage>
#include <QVariant>

#include <epoxy/gl.h>

#include <algorithm>
#include <cmath>

namespace KWin
{

namespace
{
const int Rows = 5; // how deep the strip is, in logical pixels (shallow: what a program writes at its top starts lower)
const int Parts = 64; // how many colours across the width: enough to follow a blurred picture without a visible step
const qint64 Pause = 600; // ms between two readings of one window
const bool Chatty = qEnvironmentVariableIsSet("NG_TITLETONE_DEBUG");

int middle(QList<int> &values)
{
    std::nth_element(values.begin(), values.begin() + values.size() / 2, values.end());
    return values.at(values.size() / 2);
}
}

TitleToneEffect::TitleToneEffect()
{
    m_clock.start();
    if (Chatty) {
        qWarning() << "ng_titletone: loaded";
    }
    m_later.setSingleShot(true);
    connect(&m_later, &QTimer::timeout, this, [this] {
        const qint64 now = m_clock.elapsed();
        for (auto it = m_windows.begin(); it != m_windows.end(); ++it) {
            if (it->wanted && it->readAt >= 0 && now - it->readAt >= Pause) {
                it.key()->addRepaintFull();
            }
        }
    });
    connect(effects, &EffectsHandler::windowAdded, this, &TitleToneEffect::watch);
    connect(effects, &EffectsHandler::windowDeleted, this, [this](EffectWindow *window) {
        m_windows.remove(window);
    });
    const auto windows = effects->stackingOrder();
    for (EffectWindow *window : windows) {
        watch(window);
    }
}

bool TitleToneEffect::supported()
{
    return effects->isOpenGLCompositing();
}

void TitleToneEffect::watch(EffectWindow *window)
{
    if (m_windows.contains(window)) {
        return;
    }
    m_windows.insert(window, Watched());
    connect(window, &EffectWindow::windowDamaged, this, &TitleToneEffect::want);
    connect(window, &EffectWindow::windowFrameGeometryChanged, this, [this](EffectWindow *changed) {
        want(changed);
    });
    connect(window, &EffectWindow::windowDecorationChanged, this, [this](EffectWindow *changed) {
        auto found = m_windows.find(changed);
        if (found != m_windows.end()) {
            found->told = false; // a new decoration knows nothing yet
            found->tone.clear();
            want(changed);
        }
    });
}

void TitleToneEffect::want(EffectWindow *window)
{
    auto found = m_windows.find(window);
    if (found == m_windows.end()) {
        return;
    }
    found->wanted = true;
    if (found->readAt >= 0) {
        const qint64 wait = Pause - (m_clock.elapsed() - found->readAt);
        if (wait > 0 && (!m_later.isActive() || m_later.remainingTime() > wait)) {
            m_later.start(wait + 10);
        }
    }
}

bool TitleToneEffect::isActive() const
{
    const qint64 now = m_clock.elapsed();
    for (auto it = m_windows.constBegin(); it != m_windows.constEnd(); ++it) {
        if (it->wanted && (it->readAt < 0 || now - it->readAt >= Pause)) {
            return true;
        }
    }
    return false;
}

bool TitleToneEffect::paintScreen(const RenderTarget &renderTarget, const RenderViewport &viewport, int mask, const Region &deviceRegion, LogicalOutput *screen)
{
    if (!effects->paintScreen(renderTarget, viewport, mask, deviceRegion, screen)) {
        return false;
    }
    const qint64 now = m_clock.elapsed();
    for (auto it = m_windows.begin(); it != m_windows.end(); ++it) {
        if (it->wanted && (it->readAt < 0 || now - it->readAt >= Pause)) {
            it->wanted = false;
            it->readAt = now;
            read(it.key(), *it);
        }
    }
    return true;
}

void TitleToneEffect::read(EffectWindow *window, Watched &state)
{
    if (window->isDeleted() || !window->hasDecoration() || !window->decoration() || window->isMinimized()) {
        if (Chatty) {
            qWarning().noquote() << "ng_titletone: skipped" << window->windowClass() << "decorated" << window->hasDecoration();
        }
        return;
    }
    const RectF client = window->clientGeometry();
    if (client.width() < 48 || client.height() < Rows + 8) {
        return;
    }
    // the strip right under the title bar, one pixel in (the very first row is often a border of its own)
    const RectF strip(client.x(), client.y() + 1, client.width(), Rows);
    const QSize size(std::ceil(strip.width()), Rows);
    std::unique_ptr<GLTexture> texture = GLTexture::allocate(GL_RGBA8, size);
    if (!texture) {
        return;
    }
    GLFramebuffer target(texture.get());
    if (!target.valid()) {
        return;
    }
    RenderTarget stripTarget(&target);
    RenderViewport stripViewport(strip, 1.0, stripTarget, QPoint());
    GLFramebuffer::pushFramebuffer(&target);
    glClearColor(0, 0, 0, 0);
    glClear(GL_COLOR_BUFFER_BIT);
    WindowPaintData data;
    const bool drawn = effects->drawWindow(stripTarget, stripViewport, window, PAINT_WINDOW_TRANSFORMED | PAINT_WINDOW_TRANSLUCENT, Region::infinite(), data);
    GLFramebuffer::popFramebuffer();
    if (!drawn) {
        return;
    }
    const QImage image = texture->toImage().convertToFormat(QImage::Format_RGBA8888);
    if (image.isNull() || image.width() < Parts * 2) {
        return;
    }

    // one colour for each part of the width: the middle value of each channel, so that a letter, an icon or a
    // divider in the strip does not move it. A strip that lets the desktop through is not a colour to continue.
    QList<QColor> tone;
    qint64 alphaSum = 0;
    for (int part = 0; part < Parts; ++part) {
        const int from = image.width() * part / Parts;
        const int to = image.width() * (part + 1) / Parts;
        QList<int> red, green, blue;
        for (int y = 1; y < image.height() - 1; ++y) {
            const uchar *line = image.constScanLine(y);
            for (int x = from; x < to; ++x) {
                const uchar *pixel = line + x * 4;
                const int alpha = pixel[3];
                alphaSum += alpha;
                if (alpha == 0) {
                    continue;
                }
                // (the texture holds premultiplied colours)
                red.append(qMin(255, pixel[0] * 255 / alpha));
                green.append(qMin(255, pixel[1] * 255 / alpha));
                blue.append(qMin(255, pixel[2] * 255 / alpha));
            }
        }
        if (red.isEmpty()) {
            tone.clear();
            break;
        }
        tone.append(QColor(middle(red), middle(green), middle(blue)));
    }
    // a part that stands out from both its neighbours (a letter or an icon filled most of it) takes the middle of the
    // three: an edge in the picture stays where it is, a lone spike goes
    if (tone.size() >= 3) {
        const QList<QColor> read = tone;
        for (int i = 1; i < read.size() - 1; ++i) {
            QList<int> red{read.at(i - 1).red(), read.at(i).red(), read.at(i + 1).red()};
            QList<int> green{read.at(i - 1).green(), read.at(i).green(), read.at(i + 1).green()};
            QList<int> blue{read.at(i - 1).blue(), read.at(i).blue(), read.at(i + 1).blue()};
            tone[i] = QColor(middle(red), middle(green), middle(blue));
        }
    }
    const qint64 samples = qint64(image.height() - 2) * image.width();
    const double alpha = samples > 0 ? double(alphaSum) / (255.0 * samples) : 0;
    if (alpha < 0.97) {
        tone.clear();
    }
    if (Chatty) {
        QStringList names;
        for (const QColor &colour : std::as_const(tone)) {
            names << colour.name();
        }
        qWarning().noquote() << "ng_titletone:" << window->windowClass() << QStringLiteral("alpha %1").arg(alpha, 0, 'f', 2) << names.join(QLatin1Char(' '));
    }
    tell(window, state, tone);
}

void TitleToneEffect::tell(EffectWindow *window, Watched &state, const QList<QColor> &tone)
{
    if (state.told && state.tone == tone) {
        return;
    }
    state.told = true;
    state.tone = tone;
    QVariantList list;
    for (const QColor &colour : tone) {
        list.append(colour);
    }
    window->decoration()->setProperty("ngTopTone", list);
}

KWIN_EFFECT_FACTORY_SUPPORTED(TitleToneEffect, "metadata.json", return TitleToneEffect::supported();)

}

#include "titletone.moc"
