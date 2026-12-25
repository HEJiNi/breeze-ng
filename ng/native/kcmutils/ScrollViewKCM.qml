/*
    SPDX-FileCopyrightText: 2017 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import org.kde.kcmutils as KCMUtils

/*!
   \qmltype ScrollViewKCM
   \inqmlmodule org.kde.kcmutils
   \brief This component is intended to be used as the root item for KCMs
   that are based upon a list view or another vertical flickable.

   It contains a ScrollView as its main item.

   It is possible to specify a header and footer component.
   \code
   import org.kde.kcmutils as KCMUtils

   KCMUtils.ScrollViewKCM {
       header: Item { }
       view: ListView { }
       footer: Item { }
   }
   \endcode
 */
KCMUtils.AbstractKCM {
    id: root

    /*!
       \qmlproperty ScrollView ScrollViewKCM::view
       \brief Exposes the internal flickable.
     */
    property alias view: scroll.view

    framedView: false

    onViewChanged: {
        if (view) {
            // Deliberately don't take separators into account, because those are opaque anyway
            view.clip = Qt.binding(() => __headerContentVisible() || __footerContentVisible());
        }
    }

    // (Breeze NG: the list's card, beside the scroll view: a child of it would be laid in its content and scroll)
    NgCard {
        visible: !root.framedView
        anchors.fill: scroll
    }

    KCMUtils.ScrollView {
        id: scroll
        anchors.fill: parent
        framedView: root.framedView
        // (Breeze NG: the list on a card of the glass, its rows 6 px in from the card's edges)
        objectName: "ng-native-card"
        leftPadding: root.framedView ? undefined : 6
        rightPadding: root.framedView ? undefined : 6
        topPadding: root.framedView ? undefined : 6
        bottomPadding: root.framedView ? undefined : 6

    }

    // (Breeze NG: the list's card 12 px in from the page's sides, as the header's and the footer's)
    horizontalPadding: framedView ? margins : 12
    topPadding: framedView && !__headerContentVisible() ? margins : 4
    bottomPadding: framedView && !__footerContentVisible() ? margins : 4
}
