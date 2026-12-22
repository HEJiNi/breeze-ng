/*
    SPDX-FileCopyrightText: 2017 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2017 The Qt Company Ltd.
    SPDX-FileCopyrightText: 2023 ivan tkachenko <me@ratijas.tk>

    SPDX-License-Identifier: LGPL-3.0-only OR GPL-2.0-or-later
*/


import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.qqc2desktopstyle.private as StylePrivate
import org.kde.desktop as Desktop // (its ScrollBar: this module has none of its own)

// Breeze NG Aurora: qqc2-desktop-style's Menu: here so that its items are this style's MenuItem, and so that a menu
// opened from a button is joined to it.
T.Menu {
    id: control

    // Joined to the button it opens from, as the menus of the widgets (Dolphin NG's) and the lists of this style's
    // ComboBox ("riusciamo ad unire i menu al pulsante anche su queste app?", 2026-12-19, the menu of System Settings'
    // sidebar): right under the button, square where the two meet, its other top corner as round as the step. The
    // Kirigami plugin tells the button, which the widget style then draws as the top of the one shape
    // (Style::drawPanelButtonToolPrimitive). "left": the menu starts at the button's left side; "right": it ends at the
    // button's right side (no room at the right). Not a submenu (its parent is an item of the menu above), nor where
    // there is no room under the button: there it opens as it did.
    property string ngJoined: ""
    readonly property real ngStep: ngJoined === "" || !parent ? 0 : Math.max(0, width - (parent.background ? parent.background.width : parent.width))

    function ngPlace() {
        ngJoined = "";
        const b = parent;
        if (!b || !(b instanceof T.AbstractButton) || b instanceof T.MenuItem) {
            return;
        }
        const overlay = b.T.Overlay.overlay;
        if (!overlay) {
            return;
        }
        const at = b.mapToItem(overlay, 0, 0);
        const w = Math.max(width, implicitWidth);
        // (the height it will have: an application may set it apart from the implicit one)
        const h = height > 0 ? height : implicitHeight;
        if (at.y + b.height + h > overlay.height) {
            return;
        }
        // (the button as it is drawn: its background, which may stand a few pixels in from the button's own sides.
        // Placed by the button's sides, the menu ran past the drawn button and the joined shape had a step on that
        // side, Discover's sort menu, 2026-12-21)
        const drawn = b.background ? b.background : b;
        const left = drawn === b ? 0 : drawn.x;
        const right = drawn === b ? b.width : drawn.x + drawn.width;
        const bottom = drawn === b ? b.height : drawn.y + drawn.height;
        // (from the button's left side, else ending at its right side; neither fits: as it was, not joined)
        const fromLeft = at.x + left + w <= overlay.width;
        const fromRight = at.x + right - w >= 0;
        if (!fromLeft && !fromRight) {
            return;
        }
        x = fromLeft ? left : right - w;
        y = bottom;
        ngJoined = fromLeft ? "left" : "right";
    }
    onAboutToShow: ngPlace()
    onClosed: ngJoined = ""

    z: Kirigami.OverlayZStacking.z

    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            contentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             contentHeight + topPadding + bottomPadding)

    margins: 0

    rightPadding: (scrollbar.visible &&  !mirrored) ? scrollbar.width : undefined
    leftPadding: (scrollbar.visible &&  mirrored) ? scrollbar.width : undefined
    horizontalPadding: style.pixelMetric("menuhmargin")
    verticalPadding: style.pixelMetric("menuvmargin")

    property Item __style: StylePrivate.StyleItem {
        id: style
    }

    delegate: MenuItem {}

    contentItem: ListView {
        id: listview
        property bool hasCheckables: false
        property bool hasIcons: false

        // Make sure the value is never 0.
        implicitWidth: Math.max(1, contentWidth, contentItem.children.reduce((maxWidth, child) => Math.max(maxWidth, child.implicitWidth), 0))
        // Some non-zero value, so the whole menu does not get stuck zero
        // sized. Otherwise ListView just refuses to update implicitHeight -- just zero.
        // `contentHeight` reports a wrong estimated height when all items are invisible.
        // Use visibleChildren instead, and set the startup value to 1, so the space available
        // is just slightly more than needed, avoiding random scrollbars.
        implicitHeight: Math.max(1, contentHeight, contentItem.visibleChildren.reduce((acc, item) => (acc += item.implicitHeight), 1))

        model: control.contentModel

        spacing: 0 // Hardcoded to the Breeze theme value

        interactive: Window.window
                        ? contentHeight + control.topPadding + control.bottomPadding > Window.window.height
                        : false
        clip: true
        currentIndex: control.currentIndex

        keyNavigationEnabled: true
        keyNavigationWraps: true

        T.ScrollBar.vertical: Desktop.ScrollBar {
            id: scrollbar
            parent: listview.parent
            anchors.top: listview.top
            anchors.left: listview.right
            anchors.bottom: listview.bottom
        }

        // mimic qtwidgets behaviour regarding menu highlighting
        Connections {
            target: control.contentItem.currentItem

            function onHoveredChanged() {
                const item = control.contentItem.currentItem;
                if (item instanceof T.MenuItem && item.highlighted
                        && !item.subMenu && !item.hovered) {
                    control.currentIndex = -1
                }
            }
        }
    }

    Connections {
        target: control.contentItem.contentItem

        function onVisibleChildrenChanged() {
            const children = control.contentItem.contentItem.visibleChildren;
            let hasCheckables = control.contentItem.hasCheckables;
            let hasIcons = control.contentItem.hasIcons;
            for (const child of children) {
                if (child.checkable) {
                    hasCheckables = true;
                }
                if (child.icon && child.icon.hasOwnProperty("name")
                        && (child.icon.name !== "" || child.icon.source.toString() !== "")) {
                    hasIcons = true;
                }
            }
            control.contentItem.hasCheckables = hasCheckables;
            control.contentItem.hasIcons = hasIcons;
        }
    }

    enter: Transition {
        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            easing.type: Easing.InOutQuad
            duration: Kirigami.Units.shortDuration
        }
    }

    exit: Transition {
        NumberAnimation {
            property: "opacity"
            from: 1
            to: 0
            easing.type: Easing.InOutQuad
            duration: Kirigami.Units.shortDuration
        }
    }

    background: Item {
        implicitWidth: Kirigami.Units.gridUnit * 8

        // a free menu: a soft shadow all round
        Kirigami.ShadowedRectangle {
            visible: control.ngJoined === ""
            anchors.fill: parent
            color: "transparent"
            radius: 12
            shadow.size: 14
            shadow.yOffset: 4
            shadow.color: Qt.rgba(0, 0, 0, Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark ? 0.45 : 0.22)
        }
        // joined to its button: one shadow round the button and the menu, as one shape (see NgJoinedShadow)
        Loader {
            anchors.fill: parent
            active: control.ngJoined !== "" && !!control.parent
            sourceComponent: NgJoinedShadow {
                // (the button as it is drawn: its background, when it has one, else the button)
                readonly property Item ngDrawn: control.parent.background ? control.parent.background : control.parent
                readonly property bool ngOwn: ngDrawn !== control.parent
                head: Qt.rect((ngOwn ? ngDrawn.x : 0) - control.x, (ngOwn ? ngDrawn.y : 0) - control.y, ngDrawn.width, ngDrawn.height)
                headRadius: Math.min(ngDrawn.height / 2, 12)
                headAbove: true
                // (into the menu only where it covers the whole button)
                headOverlap: control.width >= ngDrawn.width ? Math.min(40, control.height) : 0
                bodyTopLeft: control.ngJoined === "left" ? 0 : Math.min(12, control.ngStep)
                bodyTopRight: control.ngJoined === "right" ? 0 : Math.min(12, control.ngStep)
                bodyBottomLeft: 12
                bodyBottomRight: 12
                shadowColor: Qt.rgba(0, 0, 0, Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark ? 0.45 : 0.22)
            }
        }

        Kirigami.ShadowedRectangle {
            anchors.fill: parent
            radius: 12 // (the widgets' menus' corners; the Kirigami plugin set it from outside before)
            // (solid whatever the theme it stands in: a window of glass has a background with no alpha)
            color: Qt.rgba(Kirigami.Theme.backgroundColor.r, Kirigami.Theme.backgroundColor.g, Kirigami.Theme.backgroundColor.b, 1)
            // (joined: square where it meets the button, its other top corner as round as the step)
            corners.topLeftRadius: control.ngJoined === "left" ? 0 : control.ngJoined === "right" ? Math.min(12, control.ngStep) : -1
            corners.topRightRadius: control.ngJoined === "right" ? 0 : control.ngJoined === "left" ? Math.min(12, control.ngStep) : -1

            border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
            border.width: control.ngJoined === "" ? 1 : 0
            shadow.size: 0
        }
    }
}
