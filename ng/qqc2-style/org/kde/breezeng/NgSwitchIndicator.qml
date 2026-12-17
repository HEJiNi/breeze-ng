/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: LGPL-3.0-only OR GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import org.kde.kirigami as Kirigami
import org.kde.qqc2desktopstyle.private as StylePrivate

// Breeze NG Aurora: a switch is a slider of two positions (the user, 2026-12-04: "inutile avere due cose differenti
// per la stessa logica"). Not a drawing of its own: the widget style's slider, a pill with a white knob in its round
// end and the accent filling it up to the knob (Style::drawSliderComplexControl), set from 0 to 1000 by the switch's
// position. The size is the style's slider thickness (Metrics::Slider_AuroraThickness, 24, or Slider_SmallThickness, 16) and a travel of one knob.
Item {
    id: indicator

    property T.AbstractButton control

    // (small controls, SliderStyle: told by the size the style gives its check boxes, Metrics::CheckBox_SmallSize. Read
    // when the switch is made: one made before the option was changed keeps its room, and the style draws it inside)
    property bool small: false
    Component.onCompleted: small = pill.pixelMetric("exclusiveindicatorwidth") < 20
    implicitWidth: small ? 30 : 44
    implicitHeight: 24 // (a small one too: the room a label beside it is centred on)

    // where the knob is: the switch's position as it is while dragged, moved smoothly when clicked
    property real place: control ? control.position : 0
    Behavior on place {
        enabled: indicator.control && !indicator.control.pressed && Kirigami.Units.shortDuration > 0
        NumberAnimation {
            duration: Kirigami.Units.shortDuration
            easing.type: Easing.InOutQuad
        }
    }

    StylePrivate.StyleItem {
        id: pill

        anchors.fill: parent
        control: indicator.control
        elementType: "slider"
        sunken: indicator.control ? indicator.control.pressed : false
        minimum: 0
        maximum: 1000
        step: 1000
        value: Math.round(1000 * indicator.place)
        horizontal: true
        enabled: indicator.control ? indicator.control.enabled : true
        hasFocus: indicator.control ? indicator.control.visualFocus : false
        hover: indicator.control ? indicator.control.hovered : false
    }
}
