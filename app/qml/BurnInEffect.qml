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
import QtQuick 2.0

import "utils.js" as Utils

Loader {
    id: burnInEffect

    property ShaderEffectSource effectSource: item ? item.source : null
    property bool resizing: false

    property real lastUpdate: 0
    property real prevLastUpdate: 0
    property bool _updatePending: false

    property real burnIn: appSettings.burnIn
    property real burnInFadeTime: 1 / Utils.lint(_minBurnInFadeTime, _maxBurnInFadeTime, burnIn)
    property real _minBurnInFadeTime: appSettings.minBurnInFadeTime
    property real _maxBurnInFadeTime: appSettings.maxBurnInFadeTime

    active: appSettings.burnIn !== 0

    // Once the trail has completely faded the burn-in buffer contributes
    // nothing to the picture until the terminal changes again.
    readonly property bool decayed: (timeManager.time - lastUpdate) * burnInFadeTime >= 1

    anchors.fill: parent

    function completelyUpdate() {
        // An update decays the trail by the time between prevLastUpdate and
        // lastUpdate. That interval starts where the previous update that was
        // drawn ended: updates that arrive before it is drawn extend its
        // interval, and one that arrives within the same step of the clock
        // decays nothing, instead of the same interval once more.
        if (!_updatePending) {
            prevLastUpdate = lastUpdate
            _updatePending = true
        }
        let newTime = timeManager.time
        if (newTime > lastUpdate)
            lastUpdate = newTime

        item.source.scheduleUpdate()
    }

    // Keep the timestamps relative to the clock when it wraps around.
    Connections {
        target: timeManager

        function onWrapped(period) {
            lastUpdate -= period
            prevLastUpdate -= period
        }
    }

    function restartBlurSource() {
        prevLastUpdate = timeManager.time
        lastUpdate = prevLastUpdate
        _updatePending = true
        completelyUpdate()
    }

    sourceComponent: Item {
        property alias source: burnInEffectSource

        ShaderEffectSource {
            id: burnInEffectSource

            anchors.fill: parent

            sourceItem: burnInShaderEffect
            live: false
            recursive: !resizing
            hideSource: true
            wrapMode: ShaderEffectSource.ClampToEdge

            format: ShaderEffectSource.RGBA
            smooth: true

            visible: false

            onScheduledUpdateCompleted: burnInEffect._updatePending = false

            Connections {
                target: kterminal

                onImagePainted: {
                    completelyUpdate()
                }
            }
            // Restart blurred source settings change.
            Connections {
                target: appSettings.fontManager

                onTerminalFontChanged: {
                    burnInEffect.restartBlurSource()
                }
            }

            Connections {
                target: appSettings

                onBurnInChanged: {
                    burnInEffect.restartBlurSource()
                }

                onRasterizationChanged: {
                    burnInEffect.restartBlurSource()
                }

                onBurnInQualityChanged: {
                    burnInEffect.restartBlurSource()
                }
            }
        }

        ShaderEffect {
            id: burnInShaderEffect

            property variant txt_source: kterminalSource
            property variant burnInSource: burnInEffectSource
            property real burnInTime: burnInFadeTime
            property real burnInLastUpdate: burnInEffect.lastUpdate
            property real prevLastUpdate: burnInEffect.prevLastUpdate

            anchors.fill: parent
            blending: false

            fragmentShader: "qrc:/shaders/burn_in.frag.qsb"
            vertexShader: "qrc:/shaders/burn_in.vert.qsb"

            onStatusChanged: if (log) console.log(log) //Print warning messages
        }
    }

    onWidthChanged: {
        resizing = true
        resizeTimer.restart()
    }

    onHeightChanged: {
        resizing = true
        resizeTimer.restart()
    }

    Timer {
        id: resizeTimer
        interval: 300
        onTriggered: resizing = false
    }
}
