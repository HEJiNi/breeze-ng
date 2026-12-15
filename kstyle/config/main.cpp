//////////////////////////////////////////////////////////////////////////////
// breezeanimationconfigitem.h
// animation configuration item
// -------------------
//
// SPDX-FileCopyrightText: 2010 Hugo Pereira Da Costa <hugo.pereira@free.fr>
//
// SPDX-License-Identifier: MIT
//////////////////////////////////////////////////////////////////////////////

#include <QAbstractScrollArea>
#include <QApplication>
#include <QIcon>

#include <KCMultiDialog>
#include <KLocalizedString>
#include <KPluginMetaData>

//__________________________________________
int main(int argc, char *argv[])
{
    KLocalizedString::setApplicationDomain("breeze_style_config");

    QApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("Breeze NG"));
    app.setWindowIcon(QIcon::fromTheme(QStringLiteral("breeze-settings")));

    KCMultiDialog dialog;
    dialog.setWindowTitle(QStringLiteral("Breeze NG"));
    dialog.addModule(KPluginMetaData(QStringLiteral("kstyle_config/breezengstyleconfig")));
    // (Breeze NG: the window decoration's options are on the Windows page, which opens the decoration's own settings
    // for the per-window exceptions. As a second module here it saved its own, older, values over that page's when
    // both had changes.)
    dialog.show();

    const auto children = dialog.findChildren<QAbstractScrollArea *>();
    for (auto child : children) {
        // (the dialog's own scroll areas only, not the ones inside a page: the pages of Breeze NG's settings scroll
        // each on its own, and adjusted here they shrank to their size hint, 648x432 in a space of 760x600: the
        // lower half of the window stayed empty, 2026-12-15)
        bool inside = false;
        for (QWidget *up = child->parentWidget(); up && up != &dialog && !inside; up = up->parentWidget()) {
            inside = qobject_cast<QAbstractScrollArea *>(up) != nullptr;
        }
        if (inside) {
            continue;
        }
        child->adjustSize();
        child->viewport()->adjustSize();
    }

    return app.exec();
}
