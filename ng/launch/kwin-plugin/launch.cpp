// SPDX-License-Identifier: GPL-2.0-or-later
//
// NG Launch inside the compositor.
//
// When a program is started, a window comes up at once where that program's window was last: a window of KWin's own
// (an internal window made here), so it has the real title bar and frame and is moved, resized and stacked by the
// compositor like any other. It shows the shapes of a window's content. When the program's own window is created it is
// told that place and size before it has drawn anything, and when it is ready it takes the pre-screen's place in the
// same moment: to the eye the window was there from the start and then filled in.
//
// What a start is and whose it is: KWin tells its effects the start's token and the program's icon (startupAdded), not
// its name; the program is found from the icon among the installed ones.
// The places are kept in the same file as the first NG Launch's (~/.config/ng-launch/places.conf).
//
// NG_LAUNCH_DEBUG=1 (or a file /tmp/ng-launch-debug) tells what it does; NG_LAUNCH_TRIAL=program opens that
// program's pre-screen for a few seconds a moment after the effect is loaded.

#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/effectwindow.h>
#include <options.h>
#include <wayland_server.h>
#include <window.h>
#include <workspace.h>
#include <xdgactivationv1.h>

#include <KService>

#include <QElapsedTimer>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHash>
#include <QIcon>
#include <QPainter>
#include <QPainterPath>
#include <QPalette>
#include <QPointer>
#include <QRasterWindow>
#include <QSet>
#include <QSettings>
#include <QTimer>

namespace KWin
{

namespace
{
// ms before a pre-screen shows: a program that is there sooner shows nothing (NG_LAUNCH_DELAY sets another, for trials)
const int Delay = qEnvironmentVariableIsSet("NG_LAUNCH_DELAY") ? qEnvironmentVariableIntValue("NG_LAUNCH_DELAY") : 150;
const int Longest = 15000; // ms a pre-screen is up at most, however the start goes
const int AfterOver = 2500; // ms a pre-screen stays after a start that was told over without a window

bool chatty()
{
    static const bool byEnvironment = qEnvironmentVariableIsSet("NG_LAUNCH_DEBUG");
    return byEnvironment || QFileInfo::exists(QStringLiteral("/tmp/ng-launch-debug"));
}

void tell(const QString &text)
{
    if (chatty()) {
        static QElapsedTimer clock;
        if (!clock.isValid()) {
            clock.start();
        }
        qWarning().noquote() << "ng_launch:" << QStringLiteral("%1 ms").arg(clock.elapsed()) << text;
    }
}

QString rectText(const RectF &r)
{
    return QStringLiteral("%1,%2 %3x%4").arg(r.x()).arg(r.y()).arg(r.width()).arg(r.height());
}
}

// The sheet with the shapes of a window's content. Only the content: the title bar and the frame are the
// decoration's, as on every window.
class PreScreen : public QRasterWindow
{
public:
    PreScreen(const QString &name, const QIcon &icon)
    {
        setTitle(name);
        setIcon(icon);
        setFlags(Qt::Window | Qt::WindowTitleHint | Qt::WindowSystemMenuHint | Qt::WindowMinMaxButtonsHint | Qt::WindowCloseButtonHint);
        setMinimumSize(QSize(240, 160));
    }

protected:
    void paintEvent(QPaintEvent *) override
    {
        QPainter painter(this);
        painter.setRenderHint(QPainter::Antialiasing);
        const QPalette palette = QGuiApplication::palette();
        const QColor back = palette.color(QPalette::Window);
        const bool dark = back.lightnessF() < 0.5;
        painter.fillRect(QRect(QPoint(0, 0), size()), back);
        QColor shape = dark ? QColor(255, 255, 255) : QColor(30, 42, 66);
        shape.setAlphaF(dark ? 0.09 : 0.07);
        painter.setPen(Qt::NoPen);
        painter.setBrush(shape);
        // a side panel, a first row, then rows down the rest
        const QRectF body = QRectF(QPointF(0, 0), QSizeF(size())).adjusted(10, 10, -10, -10);
        const qreal gap = 10;
        const qreal side = qBound(150.0, body.width() * 0.22, 260.0);
        painter.drawRoundedRect(QRectF(body.left(), body.top(), side, body.height()), 10, 10);
        const qreal x = body.left() + side + gap, w = body.right() - x;
        painter.drawRoundedRect(QRectF(x, body.top(), w * 0.6, 32), 16, 16);
        for (qreal y = body.top() + 32 + gap; y + 34 <= body.bottom(); y += 34 + 6) {
            painter.drawRoundedRect(QRectF(x, y, w, 34), 17, 17);
        }
    }
};

class LaunchEffect : public Effect
{
    Q_OBJECT

public:
    LaunchEffect()
        : m_places(QStringLiteral("ng-launch"), QStringLiteral("places"))
    {
        // (the pre-screen is the sign that a program is starting: the icon bouncing by the pointer is not shown
        // beside it. It comes back when this effect goes.)
        // (not from inside the loading of this effect, nor from inside its unloading: a moment later)
        m_bouncing = effects->isEffectLoaded(QStringLiteral("startupfeedback"));
        if (m_bouncing) {
            QTimer::singleShot(0, this, [] {
                effects->unloadEffect(QStringLiteral("startupfeedback"));
            });
        }
        connect(effects, &EffectsHandler::startupAdded, this, &LaunchEffect::started);
        connect(effects, &EffectsHandler::startupRemoved, this, &LaunchEffect::over);
        connect(effects, &EffectsHandler::windowAdded, this, &LaunchEffect::arrived);
        connect(effects, &EffectsHandler::windowClosed, this, [this](EffectWindow *w) {
            remember(w);
        });
        if (waylandServer()) {
            // (a window that has just been created, before it has drawn or been told a size)
            connect(waylandServer(), &WaylandServer::windowCreated, this, &LaunchEffect::created);
        }
        const QString trial = qEnvironmentVariable("NG_LAUNCH_TRIAL");
        if (!trial.isEmpty()) {
            QTimer::singleShot(1500, this, [this, trial] {
                Start *start = begin(QStringLiteral("trial"), trial, QIcon::fromTheme(trial));
                show(start);
                QTimer::singleShot(4000, this, [this] {
                    end(QStringLiteral("trial"), QStringLiteral("the trial is over"));
                });
            });
        }
    }

    ~LaunchEffect() override
    {
        for (Start &start : m_starts) {
            delete start.screen;
        }
        if (m_bouncing) {
            QTimer::singleShot(0, effects, [] {
                effects->loadEffect(QStringLiteral("startupfeedback"));
            });
        }
    }

private:
    struct Start {
        QString token;
        QString program; // the desktop file's name, as windows tell it
        QString name;
        QIcon icon;
        QPointer<PreScreen> screen;
        bool windowCame = false;
        bool over = false; // the compositor was told the start is over (the program asked to be activated with its token)
        bool maximized = false; // the pre-screen fills the screen, as the program's window did last time
        QPointer<Window> waiting; // the program's window, there but kept unseen until the pre-screen is let go (a resize)
    };

    // ---- whose start

    // the program an icon stands for: the installed program that names it (one of those we know a place of, if several do)
    static KService::Ptr programOf(const QIcon &icon, const QSettings &places)
    {
        const QString name = icon.name();
        if (name.isEmpty()) {
            return {};
        }
        KService::Ptr found;
        const KService::List all = KService::allServices();
        for (const KService::Ptr &service : all) {
            if (service->icon() != name || service->noDisplay()) {
                continue;
            }
            if (places.contains(service->desktopEntryName())) {
                return service;
            }
            if (!found) {
                found = service;
            }
        }
        return found;
    }

    Start *find(const QString &program)
    {
        for (Start &start : m_starts) {
            if (start.program.compare(program, Qt::CaseInsensitive) == 0) {
                return &start;
            }
        }
        return nullptr;
    }

    Start *begin(const QString &token, const QString &program, const QIcon &icon, const QString &name = QString())
    {
        end(token, QString());
        Start start;
        start.token = token;
        start.program = program;
        start.name = name.isEmpty() ? program : name;
        start.icon = icon;
        m_starts.append(start);
        return &m_starts.last();
    }

    void started(const QString &token, const QIcon &icon)
    {
        const KService::Ptr service = programOf(icon, m_places);
        if (!service) {
            tell(QStringLiteral("a start with the icon \"%1\": no program found for it").arg(icon.name()));
            return;
        }
        const QString program = service->desktopEntryName();
        tell(QStringLiteral("%1 is starting").arg(program));
        // (a window of it that is open already: the start brings that one forward, or opens another beside it; a
        // pre-screen is for a program that is not there yet)
        begin(token, program, icon, service->name());
        QTimer::singleShot(Delay, this, [this, token] {
            tell(QStringLiteral("the moment has passed for %1 (%2 starts known)").arg(token).arg(m_starts.size()));
            for (Start &start : m_starts) {
                if (start.token == token && !start.windowCame && !start.screen) {
                    show(&start);
                }
            }
        });
        QTimer::singleShot(Longest, this, [this, token] {
            end(token, QStringLiteral("up for too long"));
        });
    }

    void over(const QString &token)
    {
        for (Start &start : m_starts) {
            if (start.token == token) {
                start.over = true;
            }
            if (start.token == token && !start.windowCame) {
                tell(QStringLiteral("%1: the start is told over, no window yet").arg(start.program));
                QTimer::singleShot(AfterOver, this, [this, token] {
                    end(token, QStringLiteral("the start was over and no window came"));
                });
            }
        }
    }

    void end(const QString &token, const QString &why)
    {
        for (int i = 0; i < m_starts.size(); ++i) {
            if (m_starts.at(i).token == token) {
                if (!why.isEmpty()) {
                    tell(QStringLiteral("%1: the pre-screen goes (%2)").arg(m_starts.at(i).program, why));
                }
                if (Window *waiting = m_starts.at(i).waiting) {
                    waiting->setOpacity(1.0); // (never left unseen, however the pre-screen went)
                }
                delete m_starts.at(i).screen;
                m_starts.removeAt(i);
                return;
            }
        }
    }

    // ---- the pre-screen

    void show(Start *start)
    {
        auto *screen = new PreScreen(start->name, start->icon);
        start->screen = screen;
        const QRect known = m_places.value(start->program).toRect();
        screen->resize(known.isValid() ? known.size() : QSize(900, 600));
        screen->show();
        Window *window = workspace()->findInternal(screen);
        if (!window) {
            tell(QStringLiteral("%1: the pre-screen is not a window of the compositor's").arg(start->program));
            return;
        }
        if (known.isValid()) {
            // (the place remembered is the whole frame's, title bar included)
            window->moveResize(RectF(known));
        }
        // A program whose window was maximized last time: its pre-screen is maximized too. The place kept for it is
        // the one it goes back to when it is no longer maximized; shown there, the pre-screen of a maximized Firefox
        // came up small in a corner (2026-12-14).
        // (Also a place that is as large as the room the panels leave, or larger: what some programs give as the place
        // to go back to when they are maximized, Firefox for one, is the whole screen set off to a corner. And a
        // place that hangs out of that room is brought back into it.)
        const RectF area = workspace()->clientArea(MaximizeArea, window);
        const bool fills = known.isValid() && known.width() >= area.width() - 2 && known.height() >= area.height() - 2;
        if (m_places.value(QStringLiteral("Maximized/") + start->program).toBool() || fills) {
            // (a window of the compositor's own cannot be maximized as a program's can, the request does nothing: it
            // is given the room a maximized window fills)
            start->maximized = true;
            window->moveResize(area);
        } else if (known.isValid() && area.isValid()) {
            RectF inside = window->frameGeometry();
            inside.setWidth(qMin(inside.width(), area.width()));
            inside.setHeight(qMin(inside.height(), area.height()));
            inside.moveLeft(qBound(area.left(), inside.left(), area.right() - inside.width()));
            inside.moveTop(qBound(area.top(), inside.top(), area.bottom() - inside.height()));
            if (inside != window->frameGeometry()) {
                window->moveResize(inside);
            }
        }
        workspace()->activateWindow(window);
        tell(QStringLiteral("%1: pre-screen at %2%3%4")
                 .arg(start->program, rectText(window->frameGeometry()), known.isValid() ? QString() : QStringLiteral(" (no place known)"), start->maximized ? QStringLiteral(" (filling the screen)") : QString()));
    }

    Window *windowOf(const Start &start) const
    {
        return start.screen ? workspace()->findInternal(start.screen) : nullptr;
    }

    // ---- the program's own window

    // just created, nothing drawn: once it says whose it is, it is told the pre-screen's size, so that the first
    // thing it draws is already that large
    void created(Window *window)
    {
        if (!window || window->isInternal()) {
            return;
        }
        auto early = [this, window] {
            Start *start = find(window->desktopFileName());
            Window *screen = start ? windowOf(*start) : nullptr;
            if (!screen || window->readyForPainting() || m_early.contains(window)) {
                return;
            }
            m_early.insert(window);
            connect(window, &QObject::destroyed, this, [this, window] {
                m_early.remove(window);
            });
            tell(QStringLiteral("%1: its window is being made, told %2").arg(start->program, rectText(screen->frameGeometry())));
            window->moveResize(screen->frameGeometry());
        };
        connect(window, &Window::desktopFileNameChanged, this, early);
        early();
    }

    // ready to be shown
    void arrived(EffectWindow *w)
    {
        Window *window = w->window();
        if (!window || window->isInternal() || !w->isNormalWindow()) {
            return;
        }
        tell(QStringLiteral("a window: desktop file \"%1\", class \"%2\", caption \"%3\", %4").arg(window->desktopFileName(), w->windowClass(), w->caption(), rectText(w->frameGeometry())));
        Start *start = find(window->desktopFileName());
        if (!start) {
            return;
        }
        start->windowCame = true;
        const QString token = start->token;
        Window *screen = windowOf(*start);
        if (!screen) {
            // (a quick program: there before its pre-screen)
            tell(QStringLiteral("%1: its window is there before the pre-screen").arg(start->program));
            end(token, QString());
            return;
        }
        w->setData(WindowAddedGrabRole, QVariant::fromValue(static_cast<void *>(this)));
        if (screen->isInteractiveResize()) {
            // The pre-screen is being resized by an edge or a corner. The window cannot take that up as it takes up
            // a drag: its size changes only when the program has drawn it anew, so for a moment it is not where the
            // pointer holds it, and the resize went on from the wrong place (2026-12-14). It waits unseen instead,
            // while the pre-screen goes on being resized; let go, the window is given that place and size and shown.
            start->waiting = window;
            window->setOpacity(0.0);
            tell(QStringLiteral("%1: its window is there while the pre-screen is being resized: it waits unseen").arg(start->program));
            connect(screen, &Window::interactiveMoveResizeFinished, this, [this, token] {
                for (Start &known : m_starts) {
                    if (known.token == token && known.waiting) {
                        Window *waiting = known.waiting;
                        known.waiting = nullptr;
                        tell(QStringLiteral("%1: the pre-screen was let go, its window is shown").arg(known.program));
                        take(&known, waiting); // (may end the start: nothing of it is touched after this)
                        waiting->setOpacity(1.0);
                        return;
                    }
                }
            });
            return;
        }
        take(start, window);
    }

    // The program's window takes the pre-screen's place, as it is now (it may have been moved or resized meanwhile),
    // with no animation of its own: it does not open, it is what was there
    void take(Start *start, Window *window)
    {
        const QString token = start->token;
        Window *screen = windowOf(*start);
        EffectWindow *w = window->effectWindow();
        if (!screen || !w) {
            end(token, QStringLiteral("nothing to take the place of"));
            return;
        }
        // (held by the pointer at this moment: the pre-screen is let go where it is, and the program's window is taken
        // up in its place under the same pointer, so the drag goes on with the real window. Before, the pre-screen
        // went away under the hand and the drag ended there)
        const bool dragged = screen->isInteractiveMove();
        if (dragged) {
            screen->endInteractiveMoveResize();
        }
        const RectF place = screen->frameGeometry();
        // The start is ended here when the program's own request did not end it. That request is refused while the
        // user is moving a window, the pre-screen in this case: the start then stayed open, and the task manager kept
        // a starting entry in place of the program's icon for seconds after the window was closed (2026-12-14). The
        // pre-screen has been let go just above, so the same request, made for the window with the start's own token,
        // goes through now: it makes the window the active one and ends the start.
        if (!start->over && waylandServer() && waylandServer()->xdgActivationIntegration() && window->surface()) {
            waylandServer()->xdgActivationIntegration()->activateSurface(window->surface(), token);
            tell(QStringLiteral("%1: the start had not been ended, ended here (now told over: %2)").arg(start->program).arg(find(window->desktopFileName()) && find(window->desktopFileName())->over));
        }
        // The window is made the active one here, before the drag is handed to it: a window that is being moved
        // cannot be given the focus (tried four times in a second during a drag, 2026-12-14: none took, the one at
        // the button's release did), so asked after the hand-over it stayed unfocused for as long as the drag went on.
        // Only once the start is over (by the program's request, or by the one made just above): made active
        // earlier, the program's request would find nothing to do and the start would stay open.
        if (start->over) {
            workspace()->activateWindow(window, true);
        }
        if (start->maximized && !dragged && !window->isFullScreen()) {
            // (the pre-screen fills the screen, by what was remembered or by the user's hand meanwhile: so does the window)
            if (window->maximizeMode() != MaximizeFull) {
                window->setMaximize(true, true);
            }
        } else if (window->maximizeMode() == MaximizeRestore && !window->isFullScreen()) {
            window->moveResize(place);
            if (dragged) {
                const bool taken = window->performMousePressCommand(Options::MouseUnrestrictedMove, effects->cursorPos());
                tell(QStringLiteral("%1: the pre-screen was being dragged, the drag %2").arg(start->program, taken ? QStringLiteral("goes on with the window") : QStringLiteral("could not be handed over")));
            }
        }
        tell(QStringLiteral("%1: its window is there, put at %2 (it came at %3)").arg(start->program, rectText(place), rectText(w->frameGeometry())));
        if (EffectWindow *screenEffect = screen->effectWindow()) {
            screenEffect->setData(WindowClosedGrabRole, QVariant::fromValue(static_cast<void *>(this)));
        }
        // (the pre-screen goes once the window has been drawn in its place; should the focus have gone elsewhere with
        // it, the window gets it back)
        const QPointer<Window> arrivedWindow(window);
        QTimer::singleShot(60, this, [this, token, arrivedWindow] {
            const bool over = [this, &token] {
                for (const Start &known : std::as_const(m_starts)) {
                    if (known.token == token) {
                        return known.over;
                    }
                }
                return false;
            }();
            end(token, QStringLiteral("its window took its place"));
            if (over && arrivedWindow && workspace()->activeWindow() != arrivedWindow) {
                workspace()->activateWindow(arrivedWindow, true);
                tell(QStringLiteral("the focus had gone elsewhere with the pre-screen: given to the window"));
            }
        });
    }

    // ---- where each program's window is

    void remember(EffectWindow *w)
    {
        Window *window = w ? w->window() : nullptr;
        if (!window || window->isInternal() || !w->isNormalWindow() || window->isFullScreen()) {
            return;
        }
        const QString program = window->desktopFileName();
        const RectF g = window->maximizeMode() == MaximizeRestore ? window->frameGeometry() : window->geometryRestore();
        if (program.isEmpty() || g.width() < 200 || g.height() < 150) {
            return;
        }
        m_places.setValue(program, QRect(qRound(g.x()), qRound(g.y()), qRound(g.width()), qRound(g.height())));
        m_places.setValue(QStringLiteral("Maximized/") + program, window->maximizeMode() == MaximizeFull);
        tell(QStringLiteral("%1: place remembered %2").arg(program, rectText(g)));
    }

    QList<Start> m_starts;
    QSet<Window *> m_early;
    QSettings m_places;
    bool m_bouncing = false; // KWin's own start feedback was on when this effect came
};

KWIN_EFFECT_FACTORY(LaunchEffect, "metadata.json")

}

#include "launch.moc"
