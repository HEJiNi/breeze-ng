// SPDX-License-Identifier: GPL-2.0-or-later
// NG Launch inside the compositor, first trial: can a window made by a plugin be one of KWin's own windows, with the
// real frame, moved by the compositor? NG_LAUNCH_TRIAL=1 opens one at once.
#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <internalwindow.h>
#include <window.h>
#include <workspace.h>

#include <QBackingStore>
#include <QPainter>
#include <QPainterPath>
#include <QRasterWindow>
#include <QTimer>

namespace KWin
{

// the sheet with the shapes of a window's content
class PreScreen : public QRasterWindow
{
public:
    PreScreen()
    {
        setTitle(QStringLiteral("Pre-screen"));
        setFlags(Qt::Window);
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter painter(this);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.fillRect(QRect(QPoint(0, 0), size()), QColor(34, 37, 44));
        painter.setPen(Qt::NoPen);
        painter.setBrush(QColor(255, 255, 255, 28));
        painter.drawRoundedRect(QRectF(16, 16, 150, height() - 32), 10, 10);
        for (int i = 0; i < 5; ++i) {
            painter.drawRoundedRect(QRectF(186, 20 + i * 44, width() - 206, 30), 8, 8);
        }
    }
};

class LaunchEffect : public Effect
{
    Q_OBJECT

public:
    LaunchEffect()
    {
        connect(effects, &EffectsHandler::startupAdded, this, [](const QString &id, const QIcon &icon) {
            qWarning().noquote() << "ng_launch: start" << id << "icon" << icon.name();
        });
        connect(effects, &EffectsHandler::windowAdded, this, [](EffectWindow *w) {
            qWarning().noquote() << "ng_launch: window" << w->windowClass() << "internal" << (w->internalWindow() != nullptr) << "decorated" << w->hasDecoration()
                                 << "geometry" << w->frameGeometry() << "movable" << w->isMovable();
        });
        if (qEnvironmentVariableIsSet("NG_LAUNCH_TRIAL")) {
            QTimer::singleShot(1500, this, [this] {
                m_screen = new PreScreen;
                m_screen->setGeometry(120, 120, 640, 320);
                m_screen->show();
            });
        }
    }
    ~LaunchEffect() override
    {
        delete m_screen;
    }

private:
    PreScreen *m_screen = nullptr;
};

KWIN_EFFECT_FACTORY(LaunchEffect, "metadata.json")

}

#include "launch.moc"
