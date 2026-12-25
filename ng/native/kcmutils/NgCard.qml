/*
    SPDX-FileCopyrightText: 2026 Morzilla

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import org.kde.qqc2desktopstyle.private as StylePrivate

// Breeze NG: a card of a settings page, drawn by the widget style (a style item of the group box kind with the
// property ngPageCard: Style::drawGroupBoxComplexControl, Helper::renderAuroraPageCard), so that the cards of Qt Quick
// pages and of the forms of widget pages are one and the same
StylePrivate.StyleItem {
    elementType: "groupbox"
    text: ""
    properties: { "ngPageCard": true }
}
