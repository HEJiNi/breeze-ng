/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: LGPL-3.0-only OR GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami

// Breeze NG: the soft shadow of a menu joined to its button, or of a select's list joined to its select: one shadow
// round the two as one shape (the head, the button or the select, and the body, the menu or the list), taken away
// inside that shape. It follows the head's round corners and the step where the body runs past the head, and never
// darkens either ("si può mettere l'ombra anche sul pulsante? nell'angolo in alto a sx è rettangolare e non segue la
// curva", 2026-12-21). In the body's coordinates: the body is this item's own rectangle.
Item {
    id: root

    property rect head
    property real headRadius: 12
    property bool headAbove: true // (the head over the body; false: under it, a list that opens upwards)
    property real bodyTopLeft: 0
    property real bodyTopRight: 0
    property real bodyBottomLeft: 0
    property real bodyBottomRight: 0
    property color shadowColor: Qt.rgba(0, 0, 0, 0.22)
    readonly property real ngReach: 28

    // the two shapes' bounds, and the shadow's reach round them
    readonly property rect ngArea: {
        const l = Math.min(0, head.x) - ngReach;
        const t = Math.min(0, head.y) - ngReach;
        const r = Math.max(width, head.x + head.width) + ngReach;
        const b = Math.max(height, head.y + head.height) + ngReach;
        return Qt.rect(l, t, r - l, b - t);
    }

    component Shape: Kirigami.ShadowedRectangle {
        property bool isHead: false
        x: (isHead ? root.head.x : 0) - root.ngArea.x
        y: (isHead ? root.head.y : 0) - root.ngArea.y
        width: isHead ? root.head.width : root.width
        height: isHead ? root.head.height : root.height
        radius: 0
        corners.topLeftRadius: isHead ? (root.headAbove ? root.headRadius : 0) : root.bodyTopLeft
        corners.topRightRadius: isHead ? (root.headAbove ? root.headRadius : 0) : root.bodyTopRight
        corners.bottomLeftRadius: isHead ? (root.headAbove ? 0 : root.headRadius) : root.bodyBottomLeft
        corners.bottomRightRadius: isHead ? (root.headAbove ? 0 : root.headRadius) : root.bodyBottomRight
    }

    Item {
        id: shadows
        x: root.ngArea.x
        y: root.ngArea.y
        width: root.ngArea.width
        height: root.ngArea.height
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        Shape {
            isHead: true
            color: "transparent"
            shadow.size: 14
            shadow.yOffset: 4
            shadow.color: root.shadowColor
        }
        Shape {
            color: "transparent"
            shadow.size: 14
            shadow.yOffset: 4
            shadow.color: root.shadowColor
        }
    }

    // the shape itself, taken away from the shadow
    Item {
        id: mask
        x: root.ngArea.x
        y: root.ngArea.y
        width: root.ngArea.width
        height: root.ngArea.height
        visible: false
        layer.enabled: true
        Shape {
            isHead: true
            color: "white"
        }
        Shape {
            color: "white"
        }
    }
}
