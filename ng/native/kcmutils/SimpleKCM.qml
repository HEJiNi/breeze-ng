/*
    SPDX-FileCopyrightText: 2017 Marco Martin <mart@kde.org>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami

/*!
   \qmltype SimpleKCM
   \inqmlmodule org.kde.kcmutils
   \brief This component is intended to be used as root item for
   KCMs with arbitrary content.

   Often a Kirigami.FormLayout is used as main element.

   It is possible to specify a header and footer component.
   \qml
   import org.kde.kcmutils as KCMUtils
   import org.kde.kirigami as Kirigami

   KCMUtils.SimpleKCM {
       Kirigami.FormLayout {
          TextField {
             Kirigami.FormData.label: "Label:"
          }
          TextField {
             Kirigami.FormData.label: "Label:"
          }
       }
       footer: Item {...}
   }
   \endqml
 */
Kirigami.ScrollablePage {
    id: root

    /*!
       \internal
       \brief Breeze NG: the page's forms (FormLayout, the groups of the newer Kirigami forms) each on a card of the
       glass, as wide as the page less 12 px each side, two cards one over the other 8 px apart. Read by Breeze NG's
       Kirigami plugin, which then leaves the page's forms to it.
    */
    readonly property bool ngNativeCards: true
    readonly property bool ngNativeForms: true
    property var __ngCards: []

    Component {
        id: __ngCardComponent
        NgCard {
            z: -1
        }
    }

    function __ngForms(item, depth, out) {
        if (!item || depth > 6 || !item.visible || item.width <= 0) {
            return;
        }
        const name = String(item);
        if (name.startsWith("FormLayout") || name.startsWith("FormGroup") || name.startsWith("GridFormGroup")) {
            out.push(item);
            return;
        }
        for (const child of item.children) {
            __ngForms(child, depth + 1, out);
        }
    }
    function __ngFitCards(): void {
        const host = flickable ? flickable.contentItem : null;
        if (!host) {
            return;
        }
        const forms = [];
        for (const child of host.children) {
            if (!__ngCards.includes(child)) {
                __ngForms(child, 0, forms);
            }
        }
        // the forms' own rectangles, in the content's coordinates, top to bottom
        const rects = forms.map(form => {
            const r = form.mapToItem(host, 0, 0, form.width, form.height);
            return { top: r.y, bottom: r.y + r.height };
        }).sort((a, b) => a.top - b.top);
        while (__ngCards.length > rects.length) {
            const card = __ngCards[__ngCards.length - 1];
            __ngCards.pop();
            card.destroy();
        }
        while (__ngCards.length < rects.length) {
            __ngCards.push(__ngCardComponent.createObject(host));
        }
        for (let i = 0; i < rects.length; ++i) {
            // 12 px round the form, less where a neighbour is nearer: the middle of what lies between, 4 px short
            const above = i > 0 ? rects[i - 1].bottom : -Infinity;
            const below = i + 1 < rects.length ? rects[i + 1].top : Infinity;
            const top = Math.max(rects[i].top - 12, (above + rects[i].top) / 2 + 4, 1);
            const bottom = Math.min(rects[i].bottom + 12, (rects[i].bottom + below) / 2 - 4);
            const card = __ngCards[i];
            card.x = 12 - root.leftPadding;
            card.width = host.width - 24 + root.leftPadding + root.rightPadding;
            card.y = top;
            card.height = Math.max(0, bottom - top);
        }
    }
    Connections {
        target: root.flickable ? root.flickable.contentItem : null
        function onChildrenRectChanged(): void { Qt.callLater(root.__ngFitCards); }
        function onWidthChanged(): void { Qt.callLater(root.__ngFitCards); }
    }

    /*!
     */
    readonly property int margins: 6 // Layout_ChildMarginWidth from Breeze

    /*!
       \deprecated Unused.
       \default false
     */
    property bool extraFooterTopPadding: false

    /*!
       \brief Whether the contents of the header will have automatic padding around it.

       Should be disabled when using an InlineMessage or custom content item in
       the header that's intended to touch the window edges.
       \default false
     */
    property bool headerPaddingEnabled: false

    function __itemVisible(item: Item): bool {
        return item !== null && item.visible && item.implicitHeight > 0;
    }

    function __headerContentVisible(): bool {
        return __itemVisible(headerParent.contentItem);
    }

    property bool __flickableOverflows: flickable.contentHeight + flickable.topMargin + flickable.bottomMargin > flickable.height

    // Context properties are not reliable
    title: (typeof kcm !== "undefined" && kcm !== null) ? kcm.name : ""

    // Make pages fill the whole view by default
    Kirigami.ColumnView.fillWidth: true

    property bool sidebarMode: false

    topPadding: margins
    leftPadding: margins
    rightPadding: margins
    bottomPadding: margins

    header: Column {
        Kirigami.Padding {
            id: headerParent

            anchors {
                left: parent.left
                right: parent.right
            }

            height: root.__headerContentVisible() ? undefined : 0
            padding: root.headerPaddingEnabled ? root.margins : 0
        }

        // When the header is visible, we need to add a line below to separate
        // it from the view
        Kirigami.Separator {
            anchors {
                left: parent.left
                right: parent.right
            }

            visible: root.__headerContentVisible()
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
        __adoptOverlaySheets();
        Qt.callLater(__ngFitCards);
    }
}
