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
    property var __ngWatched: []
    property var __ngTextCards: []
    property var __ngPaddedLabels: []
    property var __ngTextWatched: []
    // (an object the handlers keep themselves: while the page is taken down its functions can no longer be asked for,
    // not even to see whether they are there, and each try logged an error)
    readonly property var __ngLife: ({ closing: false })
    Component.onDestruction: __ngLife.closing = true

    Component {
        id: __ngCardComponent
        NgCard {
            z: -1
        }
    }

    function __ngForms(item, depth, out) {
        // (an item of no width is still looked into: the page's content can sit in a wrapper that has none, the
        // mouse area of a page that loads its content later, Info Center's pages of a command's output)
        if (!item || depth > 8 || !item.visible) {
            return;
        }
        const name = String(item);
        if ((name.startsWith("FormLayout") || name.startsWith("FormGroup") || name.startsWith("GridFormGroup")) && item.width > 0) {
            out.push(item);
            return;
        }
        // (a page of text, as Info Center's pages of a command's output: on a card too, not loose on the glass against
        // the window's edge, 2026-12-21)
        if (name.startsWith("SelectableLabel") && item.height > 150 && item.width > 0) {
            out.push(item);
            return;
        }
        for (const child of item.children) {
            __ngForms(child, depth + 1, out);
        }
    }
    function __ngFitCards(): void {
        if (__ngLife.closing) {
            return; // (asked for just before the page was closed)
        }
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
        // (each form refits the cards when it moves or changes size: a form grows after the page is shown, rows made
        // by a Repeater come later, and the page's content as a whole may not change with it. On Animations the
        // cards were measured before and cut the last rows off, 2026-12-21)
        for (const form of forms) {
            if (!__ngWatched.includes(form)) {
                __ngWatched.push(form);
                form.heightChanged.connect(() => Qt.callLater(root.__ngFitCards));
                form.yChanged.connect(() => Qt.callLater(root.__ngFitCards));
            }
        }
        // the forms' own rectangles, in the content's coordinates, top to bottom
        const rects = forms.map((form, index) => {
            const r = form.mapToItem(host, 0, 0, form.width, form.height);
            return { top: r.y, bottom: r.y + r.height, index: index };
        }).sort((a, b) => a.top - b.top);
        while (__ngCards.length > rects.length) {
            const card = __ngCards[__ngCards.length - 1];
            __ngCards.pop();
            card.destroy();
        }
        while (__ngCards.length < rects.length) {
            __ngCards.push(__ngCardComponent.createObject(host));
        }
        __ngFitTextCards(host);
        // where the page's own left edge is in the content (the page's padding is inside the content or outside it,
        // as the page has it: System Information's 18 px put the card 6 px past the edge, cut square, 2026-12-21)
        const origin = host.mapFromItem(root, 0, 0);
        for (let i = 0; i < rects.length; ++i) {
            // 12 px round the form, less where something else is nearer, another form or any other content of the
            // page (the logo over System Information's first group, the avatar over a user's form): the middle of
            // what lies between, 4 px short
            const near = __ngNeighbours(forms[rects[i].index], host);
            const above = Math.max(i > 0 ? rects[i - 1].bottom : -Infinity, near.above);
            const below = Math.min(i + 1 < rects.length ? rects[i + 1].top : Infinity, near.below);
            // (never closer than 6 px to the top of the content, under the header's line)
            const top = Math.max(rects[i].top - 12, (above + rects[i].top) / 2 + 4, 6);
            const bottom = Math.min(rects[i].bottom + 12, (rects[i].bottom + below) / 2 - 4);
            const card = __ngCards[i];
            card.x = origin.x + 12;
            card.width = root.width - 24;
            card.y = top;
            card.height = Math.max(0, bottom - top);
        }
    }
    // A page of text with a scrolling area of its own (Info Center's pages of a command's output: the page's content
    // is a Loader with a ScrollView, outside the page's own flickable): its card is a child of the text itself, under
    // its letters (z -1), and scrolls with it. Not beside the text: a ScrollView measures its content only when it
    // holds one item, and with the card beside the text it no longer scrolled (2026-12-22)
    function __ngTextLabels(item, depth, host, out) {
        if (!item || depth > 10 || item === host || __ngCards.includes(item) || __ngTextCards.includes(item)) {
            return;
        }
        // (the cards are fitted again when the text comes, goes or grows: Info Center makes it anew after each filter
        // without a match, and a slow command gives it late)
        const isLabel = String(item).startsWith("SelectableLabel");
        if (!__ngTextWatched.includes(item)) {
            __ngTextWatched.push(item);
            const life = __ngLife;
            const refit = () => {
                if (!life.closing) {
                    Qt.callLater(root.__ngFitCards);
                }
            };
            item.visibleChanged.connect(refit);
            if (isLabel) {
                item.heightChanged.connect(refit);
                item.widthChanged.connect(refit);
            } else {
                item.childrenChanged.connect(refit);
            }
        }
        if (!item.visible) {
            return;
        }
        if (isLabel && item.height > 150 && item.width > 0) {
            out.push(item);
            return;
        }
        for (const child of item.children) {
            __ngTextLabels(child, depth + 1, host, out);
        }
    }
    function __ngFitTextCards(host) {
        // (a text that is gone took its card with it, and what is left of the two here is dead: a deleted item has no
        // parent. Kept, destroy() on it threw and no card was fitted any more)
        __ngTextCards = __ngTextCards.filter(card => card && card.parent);
        __ngPaddedLabels = __ngPaddedLabels.filter(label => label && label.parent);
        __ngTextWatched = __ngTextWatched.filter(item => item && item.parent);
        const labels = [];
        for (const child of root.children) {
            __ngTextLabels(child, 0, host, labels);
        }
        while (__ngTextCards.length > labels.length) {
            __ngTextCards.pop().destroy();
        }
        for (let i = 0; i < labels.length; ++i) {
            const label = labels[i];
            let card = __ngTextCards[i];
            if (!card || card.parent !== label) {
                if (card) {
                    card.destroy();
                }
                card = __ngCardComponent.createObject(label);
                __ngTextCards[i] = card;
            }
            // (more room round the text, once, so that the card stands off the header's line and the text off the
            // card's edge: "c'è un hr attaccato alla card", 2026-12-22)
            if (!__ngPaddedLabels.includes(label)) {
                __ngPaddedLabels.push(label);
                label.topPadding = 20;
                label.bottomPadding = 20;
                label.leftPadding = 22;
                label.rightPadding = 22;
            }
            card.x = 8;
            card.y = 8;
            card.width = Math.max(0, label.width - 16);
            card.height = Math.max(0, label.height - 16);
        }
    }

    // the nearest content above and below a form, among the items beside it and beside each of its holders up to the
    // page's content, in the content's coordinates
    function __ngNeighbours(form, host) {
        const r = form.mapToItem(host, 0, 0, form.width, form.height);
        let above = -Infinity;
        let below = Infinity;
        for (let node = form; node && node !== host && node.parent; node = node.parent) {
            for (const other of node.parent.children) {
                if (other === node || __ngCards.includes(other) || !other.visible || other.width <= 0 || other.height <= 0) {
                    continue;
                }
                const o = other.mapToItem(host, 0, 0, other.width, other.height);
                if (o.x + o.width <= r.x || o.x >= r.x + r.width) {
                    continue; // (beside it, not above or under it)
                }
                if (o.y + o.height <= r.y + 1) {
                    above = Math.max(above, o.y + o.height);
                } else if (o.y >= r.y + r.height - 1) {
                    below = Math.min(below, o.y);
                }
            }
        }
        return { above: above, below: below };
    }
    Connections {
        target: root.flickable ? root.flickable.contentItem : null
        function onChildrenRectChanged(): void { Qt.callLater(root.__ngFitCards); }
        function onWidthChanged(): void { Qt.callLater(root.__ngFitCards); }
    }
    // (and again a moment after the page is shown: a page that loads its content later, as Info Center's pages of a
    // command's output, had no form when it was first measured and nothing told the cards of its content after)
    Timer {
        id: __ngLater
        interval: 400
        repeat: true
        property int left: 3
        running: true
        onTriggered: {
            root.__ngFitCards();
            if (--left <= 0) {
                stop();
            }
        }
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
