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
import QtQuick.Controls 2.1
import QtQuick.Window 2.1
import QtQuick.Layouts 1.3
import QtQuick.Dialogs

ApplicationWindow {
    readonly property real tabButtonPadding: 10

    readonly property int contentMargin: 16
    // What the tallest tab needs to show all of its settings.
    readonly property int fittingHeight: bar.height + tabs.implicitHeight + 2 * contentMargin

    id: settings_window
    title: qsTr("Settings")
    width: 640
    height: 520
    minimumWidth: 520
    minimumHeight: 320

    // Open tall enough for the tallest tab, where the screen allows.
    Component.onCompleted: height = Math.max(height, Math.min(fittingHeight, Screen.desktopAvailableHeight - 100))

    Item {
        anchors { fill: parent; }

        TabBar {
            id: bar
            anchors { left: parent.left; right: parent.right; top: parent.top; }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("General")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Terminal")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Effects")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Advanced")
            }
        }

        // A tab that does not fit in the window is scrolled. Squeezing it
        // makes its settings overlap.
        ScrollView {
            id: scrollView
            readonly property Item currentTab: tabs.children[tabs.currentIndex]
            // What the tab needs. Not a binding: a layout announces its
            // implicit height again while it is being resized.
            property int tabHeight: 0
            readonly property bool scrolling: tabHeight > height

            function updateTabHeight() {
                tabHeight = currentTab ? Math.ceil(currentTab.implicitHeight) : 0
            }
            onCurrentTabChanged: updateTabHeight()
            Component.onCompleted: updateTabHeight()
            Connections {
                target: scrollView.currentTab
                function onImplicitHeightChanged() { Qt.callLater(scrollView.updateTabHeight) }
            }

            anchors {
                top: bar.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: contentMargin
            }
            clip: true
            rightPadding: scrolling ? ScrollBar.vertical.width + 4 : 0
            contentWidth: availableWidth
            contentHeight: tabs.height

            StackLayout {
                id: tabs
                width: scrollView.availableWidth
                height: Math.max(scrollView.tabHeight, scrollView.height)

                currentIndex: bar.currentIndex

                SettingsGeneralTab { }
                SettingsTerminalTab { }
                SettingsEffectsTab { }
                SettingsAdvancedTab { }
            }
        }
    }
}
