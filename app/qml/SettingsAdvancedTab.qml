/*******************************************************************************
* Copyright (c) 2013-2021 "Filippo Scognamiglio"
* https://github.com/Swordfish90/cool-retro-term
*
* This file is part of cool-retro-term.
*
* cool-retro-term is free software: you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation, either version 3 of the License, or
* (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with this program.  If not, see <http://www.gnu.org/licenses/>.
*******************************************************************************/
import QtQuick 2.2
import QtQuick.Controls 2.0
import QtQuick.Layouts 1.1
import QtQml 2.0

import "Components"

ColumnLayout {
    GroupBox {
        Layout.fillWidth: true
        Layout.fillHeight: true
        title: qsTr("Miscellaneous")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                id: useCustomCommand
                text: qsTr("Use custom command instead of shell at startup")
                checked: appSettings.useCustomCommand
                onCheckedChanged: appSettings.useCustomCommand = checked
            }
            TextField {
                id: customCommand
                Layout.fillWidth: true
                text: appSettings.customCommand
                enabled: useCustomCommand.checked
                onEditingFinished: appSettings.customCommand = text

                // Save text even if user forgets to press enter or unfocus
                function saveSetting() {
                    appSettings.customCommand = text
                }
                Component.onCompleted: settings_window.closing.connect(
                                           saveSetting)
            }
            CheckBox {
                id: blinkingCursor
                text: qsTr("Blinking Cursor")
                checked: appSettings.blinkingCursor
                onCheckedChanged: appSettings.blinkingCursor = checked
            }
            CheckBox {
                id: showMenubar
                text: qsTr("Show Menubar")
                enabled: !appSettings.isMacOS
                checked: appSettings.showMenubar
                onCheckedChanged: appSettings.showMenubar = checked
            }
        }
    }

    GroupBox {
        title: qsTr("Scrolling")
        Layout.fillWidth: true
        padding: appSettings.defaultMargin
        GridLayout {
            anchors.fill: parent
            columns: 4

            Label {
                text: qsTr("Mouse Wheel Lines")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: wheelScrollLinesSlider
                onMoved: appSettings.wheelScrollLines = Math.round(value)
                stepSize: 1
                snapMode: Slider.SnapAlways
                from: 1
                to: 15
                value: appSettings.wheelScrollLines
            }
            SizedLabel {
                text: Math.round(wheelScrollLinesSlider.value)
            }
            Label {
                text: qsTr("Touchpad Speed")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: touchpadScrollSpeedSlider
                onMoved: appSettings.touchpadScrollSpeed = Math.round(value * 10) / 10
                stepSize: 0.1
                snapMode: Slider.SnapAlways
                from: 0.1
                to: 3
                value: appSettings.touchpadScrollSpeed
            }
            SizedLabel {
                text: Math.round(touchpadScrollSpeedSlider.value * 100) + "%"
            }
        }
    }

    GroupBox {
        title: qsTr("Performance")
        Layout.fillWidth: true
        Layout.fillHeight: true
        padding: appSettings.defaultMargin
        GridLayout {
            anchors.fill: parent
            columns: 4

            Label {
                text: qsTr("Effects FPS")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: effectsFpsSlider
                onMoved: appSettings.effectsFps = Math.round(value)
                stepSize: 5
                snapMode: Slider.SnapAlways
                from: 5
                to: 120
                value: appSettings.effectsFps
            }
            SizedLabel {
                text: Math.round(effectsFpsSlider.value)
            }
            Label {
                text: qsTr("Effects FPS (Battery)")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: effectsFpsBatterySlider
                onMoved: appSettings.effectsFpsBattery = Math.round(value)
                stepSize: 5
                snapMode: Slider.SnapAlways
                from: 5
                to: 120
                value: appSettings.effectsFpsBattery
            }
            SizedLabel {
                text: Math.round(effectsFpsBatterySlider.value)
            }
            Label {
                text: qsTr("Effects FPS (Idle)")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: effectsFpsIdleSlider
                onMoved: appSettings.effectsFpsIdle = Math.round(value)
                stepSize: 1
                snapMode: Slider.SnapAlways
                from: 0
                to: 60
                value: appSettings.effectsFpsIdle
            }
            SizedLabel {
                text: Math.round(effectsFpsIdleSlider.value)
            }
            Label {
                text: qsTr("Idle After")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: idleTimeoutSlider
                onMoved: appSettings.idleTimeout = Math.round(value)
                stepSize: 10
                snapMode: Slider.SnapAlways
                from: 0
                to: 600
                value: appSettings.idleTimeout
            }
            SizedLabel {
                text: idleTimeoutSlider.value > 0 ? Math.round(idleTimeoutSlider.value) + "s" : qsTr("Off")
            }
            Label {
                text: qsTr("Texture Quality")
            }
            Slider {
                id: txtslider
                Layout.fillWidth: true
                Layout.columnSpan: 2
                onValueChanged: appSettings.windowScaling = value
                stepSize: 0.05
                enabled: true
                from: 0.25
                value: appSettings.windowScaling
            }
            SizedLabel {
                text: Math.round(txtslider.value * 100) + "%"
            }

            Label {
                text: qsTr("Bloom Quality")
            }
            Slider {
                Layout.fillWidth: true
                Layout.columnSpan: 2
                id: bloomSlider
                onValueChanged: appSettings.bloomQuality = value
                stepSize: 0.05
                enabled: true
                from: 0.25
                value: appSettings.bloomQuality
            }
            SizedLabel {
                text: Math.round(bloomSlider.value * 100) + "%"
            }

            Label {
                text: qsTr("BurnIn Quality")
            }
            Slider {
                Layout.fillWidth: true
                id: burnInSlider
                Layout.columnSpan: 2
                onValueChanged: appSettings.burnInQuality = value
                stepSize: 0.05
                enabled: true
                from: 0.25
                value: appSettings.burnInQuality
            }
            SizedLabel {
                text: Math.round(burnInSlider.value * 100) + "%"
            }
        }
    }
}
