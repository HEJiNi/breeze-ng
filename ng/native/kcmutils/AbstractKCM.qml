/*
    SPDX-FileCopyrightText: 2020 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

/*!
   \qmltype AbstractKCM
   \inqmlmodule org.kde.kcmutils
   \brief This component is intended to be used as root item for KCMs with arbitrary content.

   Unlike SimpleKCM this does NOT provide a scrollable view,
   the developer will have to manage their own scrollviews.

   Most of the times SimpleKCM should be used instead.

   \qml
   import QtQuick
   import QtQuick.Controls as QQC2
   import QtQuick.Layouts
   import org.kde.kcmutils as KCMUtils

   KCMUtils.AbstractKCM {
       RowLayout {
           QQC2.ScrollView { }
           QQC2.ScrollView { }
       }
       footer: QQC2.ToolBar { }
   }
   \endqml
   \since 6.0
 */
Kirigami.Page {
    id: root

    /*!
       \internal
       \brief Breeze NG: the header's and the footer's forms on cards of the glass (NgCard), the separators gone; the
       pages of a list put their list on a card too (ScrollViewKCM, GridViewKCM). Read by Breeze NG's Kirigami plugin,
       which then leaves the page to it.
    */
    readonly property bool ngNativeCards: true
    property bool __ngHeaderCard: false
    property bool __ngFooterCard: false

    // (a form, or a layout that holds one: the header of the keyboard's page, File Search's choices above its list)
    function __ngHoldsForm(item: Item, depth: int): bool {
        if (!item || depth > 3 || !item.visible) {
            return false;
        }
        const name = String(item);
        if (name.startsWith("FormLayout") || name.startsWith("FormGroup") || name.startsWith("Form_")) {
            return true;
        }
        for (const child of item.children) {
            if (__ngHoldsForm(child, depth + 1)) {
                return true;
            }
        }
        return false;
    }
    function __ngFitCards(): void {
        __ngHeaderCard = __headerContentVisible() && __ngHoldsForm(headerParent.contentItem, 0);
        __ngFooterCard = __footerContentVisible() && __ngHoldsForm(footerParent.contentItem, 0);
    }

    /*!
     */
    readonly property int margins: 6 // Layout_ChildMarginWidth from Breeze

    /*!
       \brief Whether to use this component as the base of a "framed" KCM with an
       inner scrollview that draws its own frame.
       \default true
     */
    property bool framedView: true

    /*!
       \deprecated Use forceFooterSeparator and/or footerPaddingEnabled instead
       \brief Whether the footer should have extra space and a separator line drawn
       above it.

       Set this to true in a KCM with a custom footer and a ListView
       immediately above it.
       \default false
     */
    property bool extraFooterTopPadding: false

    /*!
       \brief Whether the contents of the header will have automatic padding around it.

       Should be disabled when using an InlineMessage or custom content item in
       the header that's intended to touch the window edges.
       \default true
     */
    property bool headerPaddingEnabled: true

    /*!
       \brief Whether the contents of the footer will have automatic padding around it.

       Should be disabled when using an InlineMessage or custom content item in
       the footer that's intended to touch the window edges.
       \default true
     */
    property bool footerPaddingEnabled: true

    /*!
       \brief Whether to always draw a separator line between header and main content.

       Usually, a separator  will only be inserted if extra content is added to
       the header, as it would be redundant with the header that Kirigami.PageRow
       draws, and if framedView is false as otherwise the view provides the
       separator. Enable this to have AbstractKCM always draw a separator line.
     */
    property bool forceHeaderSeparator: false

    /*!
       \brief Whether to always draw a separator line between main content and footer.

       AbstractKCM usually does not draw a separator line above the footer. Enable
       this to draw a separator line; this is generally recommended if you have
       a custom footer, in plaricular in a ScrollViewKCM or GridViewKCM.
     */
    property bool forceFooterSeparator: false

    /*!
     */
    property bool sidebarMode: false

    function __itemVisible(item: Item): bool {
        return item !== null && item.visible && item.implicitHeight > 0;
    }

    function __headerContentVisible(): bool {
        return __itemVisible(headerParent.contentItem);
    }
    function __footerContentVisible(): bool {
        return __itemVisible(footerParent.contentItem);
    }

    // Deliberately not checking for __footerContentVisible because
    // we always want the footer line to be visible when the scrollview
    // doesn't have a frame of its own, because System Settings always
    // adds its own footer for the Apply, Help, and Defaults buttons
    function __headerSeparatorVisible(): bool {
        return (!framedView && __headerContentVisible()) || forceHeaderSeparator;
    }
    function __footerSeparatorVisible(): bool {
        return (!framedView && extraFooterTopPadding) || forceFooterSeparator;
    }

    title: (typeof kcm !== "undefined" && kcm !== null) ? kcm.name : ""

    // Make pages fill the whole view by default
    Kirigami.ColumnView.fillWidth: sidebarMode
                                   ? Kirigami.ColumnView.view
                                         && (Kirigami.ColumnView.view.width < Kirigami.Units.gridUnit * 36
                                             || Kirigami.ColumnView.index >= Kirigami.ColumnView.view.count - 1)
                                   : true

    padding: 0
    topPadding: framedView && !__headerContentVisible() ? margins : 0
    leftPadding: undefined
    rightPadding: undefined
    bottomPadding: framedView && !__footerContentVisible() ? margins : 0
    verticalPadding: undefined
    horizontalPadding: framedView ? margins : 0

    header: Column {
        Kirigami.Padding {
            id: headerParent

            anchors {
                left: parent.left
                right: parent.right
            }

            height: root.__headerContentVisible() ? undefined : 0
            padding: root.headerPaddingEnabled ? root.margins : 0
            // (Breeze NG: on its card, 12 px in from the page's sides, 18 more inside it)
            leftPadding: root.__ngHeaderCard ? 30 : padding
            rightPadding: root.__ngHeaderCard ? 30 : padding
            topPadding: root.__ngHeaderCard ? 16 : padding
            bottomPadding: root.__ngHeaderCard ? 16 : padding

            NgCard {
                visible: root.__ngHeaderCard
                z: -1
                x: 12
                y: 4
                width: parent.width - 24
                height: parent.height - 8
            }
        }

        // When the scrollview isn't drawing its own frame, we need to add a
        // line below the header (when visible) to separate it from the view
        Kirigami.Separator {
            anchors {
                left: parent.left
                right: parent.right
            }

            visible: root.__headerSeparatorVisible() && !root.__ngHeaderCard
        }
    }

    // View background, shown when the scrollview isn't drawing its own frame
    Rectangle {
        anchors.fill: parent
        // (Breeze NG: no veil of the View colours under the whole content: its parts stand on cards of their own)
        visible: false
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false
        color: Kirigami.Theme.backgroundColor
    }

    footer: Column {
        // When the scrollview isn't drawing its own frame, we need to add a
        // line above the footer ourselves to separate it from the view
        Kirigami.Separator {
            anchors {
                left: parent.left
                right: parent.right
            }

            visible: root.__footerSeparatorVisible() && !root.__ngFooterCard
        }

        Kirigami.Padding {
            id: footerParent

            anchors {
                left: parent.left
                right: parent.right
            }

            height: root.__footerContentVisible() ? undefined : 0
            padding: root.footerPaddingEnabled ? root.margins : 0
            // (Breeze NG: on its card, 12 px in from the page's sides, 18 more inside it)
            leftPadding: root.__ngFooterCard ? 30 : padding
            rightPadding: root.__ngFooterCard ? 30 : padding
            topPadding: root.__ngFooterCard ? 16 : padding
            bottomPadding: root.__ngFooterCard ? 16 : padding

            NgCard {
                visible: root.__ngFooterCard
                z: -1
                x: 12
                y: 4
                width: parent.width - 24
                height: parent.height - 8
            }
        }
    }

    function __swapContentIntoContainer(property: string, container: Item): void {
        const content = this[property];
        const rootContainer = container.parent;

        if (content && content !== rootContainer) {
            // Revert the effect of repeated onHeaderChanged invocations
            // during initialization in Page super-type.
            content.anchors.top = undefined;

            this[property] = rootContainer;
            container.contentItem = content;
        }
    }

    function __adoptOverlaySheets(): void {
        // Search overlaysheets in contentItem, parent to root if found
        for (const object of contentItem.data) {
            if (object instanceof Kirigami.OverlaySheet) {
                if (object.parent === null) {
                    object.parent = this;
                }
                data.push(object);
            }
        }
    }

    Component.onCompleted: {
        __swapContentIntoContainer("header", headerParent);
        __swapContentIntoContainer("footer", footerParent);
        __adoptOverlaySheets();
        __ngFitCards();
        Qt.callLater(__ngFitCards); // (content that comes a moment later: a Loader in the header)
    }
    Connections {
        target: headerParent.contentItem
        ignoreUnknownSignals: true
        function onImplicitHeightChanged(): void { root.__ngFitCards(); }
        function onVisibleChanged(): void { root.__ngFitCards(); }
    }
    Connections {
        target: footerParent.contentItem
        ignoreUnknownSignals: true
        function onImplicitHeightChanged(): void { root.__ngFitCards(); }
        function onVisibleChanged(): void { root.__ngFitCards(); }
    }
}
