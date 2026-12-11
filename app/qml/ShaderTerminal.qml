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

import "utils.js" as Utils

Item {
    function dynamicFragmentPath() {
        var rasterMode = appSettings.rasterization;
        // Sampling the burn-in buffer on every pixel of every frame is a large
        // part of the cost of a frame, so use the shader without it while there
        // is no trail to show.
        // Nor while the clock stands still, as the trail would never fade.
        var burnInVisible = !timeManager.frozen && (!(burnInEffect && burnInEffect.decayed) || cursorGhostActive);
        var burnInOn = appSettings.burnIn > 0 && burnInVisible ? 1 : 0;
        var frameOn = appSettings.frameEnabled ? 1 : 0;
        var chromaOn = appSettings.chromaColor > 0 ? 1 : 0;
        return "qrc:/shaders/terminal_dynamic_raster" + rasterMode +
               "_burn" + burnInOn +
               "_frame" + frameOn +
               "_chroma" + chromaOn +
               ".frag.qsb";
    }

    function staticFragmentPath() {
        var rgbShiftOn = appSettings.rgbShift > 0 ? 1 : 0;
        var bloomOn = appSettings.bloom > 0 ? 1 : 0;
        var curvatureOn = (appSettings.screenCurvature > 0 || appSettings.frameSize > 0) ? 1 : 0;
        var shineOn = appSettings.frameShininess > 0 ? 1 : 0;
        return "qrc:/shaders/terminal_static_rgb" + rgbShiftOn +
               "_bloom" + bloomOn +
               "_curve" + curvatureOn +
               "_shine" + shineOn +
               ".frag.qsb";
    }

    property ShaderEffectSource source
    property BurnInEffect burnInEffect
    property ShaderEffectSource bloomSource

    // CURSOR BLINK ////////////////////////////////////////////////////////////
    // A blink of the cursor changes one cell, but repainting it sends the whole
    // screen through the effects again, twice per second. Instead, while the
    // screen does not change, the terminal keeps the cursor painted hidden
    // (frameBuffer), a copy of the finished picture with the cursor shown is
    // kept next to it (cursorPicture), and a blink only switches between the
    // two. The trail of a cursor hidden this way is drawn from the picture that
    // still shows it.
    //
    // The copy is taken when the cursor is first hidden after the screen
    // changed; that blink and the ones before it are repainted as usual.

    // The terminal display (QMLTermWidget).
    property Item blinkTerminal

    // Only when the trail has faded before the next blink (which comes after
    // half a second at the earliest); otherwise blinks are repainted as usual.
    readonly property real _trailSeconds: appSettings.burnIn > 0 && burnInEffect
                                          ? 1 / burnInEffect.burnInFadeTime : 0
    readonly property bool blinkSwapEnabled: blinkTerminal != null && blinkTerminal.blinkingCursor === true
                                             && _trailSeconds < 0.45

    readonly property ShaderEffectSource _cursorPicture: cursorPictureLoader.item ? cursorPictureLoader.item.picture : null
    property bool _cursorPictureValid: false
    property bool _showCursorPicture: false
    property bool _snapshotPending: false
    property int _contentSerial: 0
    property int _snapshotSerial: 0

    property bool _cursorGhost: false
    property real _cursorGhostStart: 0
    readonly property bool cursorGhostActive: _cursorGhost && _cursorPicture != null && !timeManager.frozen
                                              && (timeManager.time - _cursorGhostStart) * burnInEffect.burnInFadeTime < 1

    function _syncBlink() {
        if (!blinkSwapEnabled)
            return

        var hidden = blinkTerminal.cursorBlinkHidden
        if (hidden === blinkTerminal.cursorPaintedHidden) {
            if (_showCursorPicture) {
                // The cursor is hidden by going back to the terminal's picture.
                _showCursorPicture = false
                if (appSettings.burnIn > 0 && burnInEffect.decayed && !timeManager.frozen) {
                    _cursorGhostStart = timeManager.time
                    _cursorGhost = true
                }
            }
        } else if (!hidden) {
            if (_cursorPictureValid) {
                _cursorGhost = false
                _showCursorPicture = true
            } else {
                blinkTerminal.syncCursorBlinkPaint()
            }
        } else if (!_snapshotPending && _cursorPicture) {
            // Keep the picture that shows the cursor, then have it painted hidden.
            _snapshotPending = true
            _snapshotSerial = _contentSerial
            _cursorPicture.scheduleUpdate()
        }
    }

    function _snapshotCompleted() {
        _snapshotPending = false
        if (!blinkSwapEnabled)
            return

        var valid = _snapshotSerial === _contentSerial
                    && blinkTerminal.cursorBlinkHidden && !blinkTerminal.cursorPaintedHidden
        // Repainted as usual, with its trail from the burn-in buffer.
        blinkTerminal.syncCursorBlinkPaint()
        _cursorPictureValid = valid
        _syncBlink()
    }

    // The screen changes: back to the terminal's picture, which is repainted
    // with the cursor as it should be now.
    function _invalidateCursorPicture() {
        _contentSerial += 1
        _cursorPictureValid = false
        _showCursorPicture = false
        _cursorGhost = false
    }

    onBlinkSwapEnabledChanged: {
        _invalidateCursorPicture()
        _snapshotPending = false
        _syncBlink()
    }

    Binding {
        target: blinkTerminal
        property: "deferCursorBlink"
        value: blinkSwapEnabled
        when: blinkTerminal != null
    }

    Connections {
        target: blinkTerminal
        ignoreUnknownSignals: true

        function onCursorBlinkHiddenChanged() {
            _syncBlink()
        }

        // Emitted before the repaint.
        function onContentUpdated() {
            _invalidateCursorPicture()
        }
    }

    Connections {
        target: timeManager

        function onWrapped(period) {
            _cursorGhostStart -= period
        }
    }

    property color fontColor: appSettings.fontColor
    property color backgroundColor: appSettings.backgroundColor

    property real screenCurvature: appSettings.screenCurvature * appSettings.screenCurvatureSize * terminalWindow.normalizedWindowScale
    property real frameSize: appSettings.frameSize * terminalWindow.normalizedWindowScale

    property real chromaColor: appSettings.chromaColor

    property real ambientLight: appSettings.ambientLight * 0.2

    property size virtualResolution
    property size screenResolution

    property real _screenDensity: Math.min(
        screenResolution.width / virtualResolution.width,
        screenResolution.height / virtualResolution.height
    )

    ShaderEffect {
        id: dynamicShader

        property ShaderEffectSource screenBuffer: _showCursorPicture && _cursorPicture ? _cursorPicture : frameBuffer
        property ShaderEffectSource burnInSource: cursorGhostActive ? _cursorPicture : burnInEffect.effectSource
        property real burnInFromScreen: cursorGhostActive ? 1 : 0
        // The burn-in buffer holds the picture before brightness and bloom scaling.
        property real burnInSourceScale: cursorGhostActive ? (1 + Math.max(bloom, 0)) / staticShader.screen_brightness : 1
        property ShaderEffectSource frameSource: terminalFrameLoader.item

        property color fontColor: parent.fontColor
        property color backgroundColor: parent.backgroundColor
        property real screenCurvature: parent.screenCurvature
        property real chromaColor: parent.chromaColor
        property real ambientLight: parent.ambientLight

        property real flickering: appSettings.flickering
        property real horizontalSync: appSettings.horizontalSync
        property real horizontalSyncStrength: Utils.lint(0.05, 0.35, horizontalSync)
        // A glowing line that stands still is hard to miss: fade it out
        // while the clock is stopped.
        property real glowingLineVisibility: timeManager.frozen ? 0 : 1
        Behavior on glowingLineVisibility {
            NumberAnimation { duration: 500 }
        }
        property real glowingLine: appSettings.glowingLine * 0.2 * glowingLineVisibility

        // Fast burnin properties
        property real burnIn: appSettings.burnIn
        property real burnInLastUpdate: cursorGhostActive ? _cursorGhostStart : burnInEffect.lastUpdate
        property real burnInTime: burnInEffect.burnInFadeTime

        property real jitter: appSettings.jitter
        property size jitterDisplacement: Qt.size(0.007 * jitter, 0.002 * jitter)
        property real staticNoise: appSettings.staticNoise
        property size scaleNoiseSize: Qt.size((width * 0.75) / (noiseTexture.width * appSettings.windowScaling * appSettings.totalFontScaling),
                                              (height * 0.75) / (noiseTexture.height * appSettings.windowScaling * appSettings.totalFontScaling))

        property size virtualResolution: parent.virtualResolution

        // Rasterization might display oversamping issues if virtual resolution is close to physical display resolution.
        // We progressively disable rasterization from 4x up to 2x resolution.
        property real rasterizationIntensity: Utils.smoothstep(2.0, 4.0, _screenDensity)

        property real time: timeManager ? timeManager.time : 0
        property ShaderEffectSource noiseSource: noiseShaderSource

        property real frameSize: parent.frameSize
        property real frameShininess: appSettings.frameShininess
        property real bloom: parent.bloomSource ? appSettings.bloom * 2.5 : 0

        anchors.fill: parent
        blending: false

        Image {
            id: noiseTexture
            source: "images/allNoise512.png"
            width: 512
            height: 512
            fillMode: Image.Tile
            visible: false
        }
        ShaderEffectSource {
            id: noiseShaderSource
            sourceItem: noiseTexture
            wrapMode: ShaderEffectSource.Repeat
            visible: false
            smooth: true
        }

        vertexShader: "qrc:/shaders/terminal_dynamic.vert.qsb"
        fragmentShader: dynamicFragmentPath()

        onStatusChanged: if (log) console.log(log)
    }

    Loader {
        id: terminalFrameLoader

        active: appSettings.frameEnabled

        width: staticShader.width
        height: staticShader.height

        sourceComponent: ShaderEffectSource {

            sourceItem: terminalFrame
            hideSource: true
            visible: false
            format: ShaderEffectSource.RGBA

            TerminalFrame {
                id: terminalFrame
                blending: false
                anchors.fill: parent
            }
        }
    }

    ShaderEffect {
        id: staticShader

        width: parent.width * appSettings.windowScaling
        height: parent.height * appSettings.windowScaling

        property ShaderEffectSource source: parent.source
        property ShaderEffectSource bloomSource: parent.bloomSource

        property color fontColor: parent.fontColor
        property color backgroundColor: parent.backgroundColor
        property real bloom: bloomSource ? appSettings.bloom * 2.5 : 0

        property real screenCurvature: parent.screenCurvature

        property real chromaColor: appSettings.chromaColor;

        property real rgbShift: appSettings.rgbShift * (4.0 / width) * appSettings.totalFontScaling

        property real screen_brightness: Utils.lint(0.5, 1.5, appSettings.brightness)
        property real frameShininess: appSettings.frameShininess
        property real frameSize: parent.frameSize

        // Text drawn at the resolution of the screen has lines one pixel
        // thin, which the curvature makes uneven unless the light is
        // averaged (see the shader). Fonts drawn small and scaled up are
        // sampled as before.
        property size sourceSize: appSettings.lowResolutionFont || !source
                                  ? Qt.size(0, 0) : source.textureSize

        blending: false
        visible: false

        vertexShader: "qrc:/shaders/terminal_static.vert.qsb"
        fragmentShader: staticFragmentPath()

        onStatusChanged: if (log) console.log(log)
    }

    ShaderEffectSource {
        id: frameBuffer
        visible: false
        sourceItem: staticShader
        hideSource: true
    }

    // Anything that changes the static picture other than the terminal content.
    property var _staticSignature: [staticShader.width, staticShader.height, staticShader.source,
                                    staticShader.bloomSource, staticShader.bloom, staticShader.screenCurvature,
                                    staticShader.chromaColor, staticShader.rgbShift, staticShader.screen_brightness,
                                    staticShader.frameShininess, staticShader.frameSize, staticShader.fragmentShader,
                                    staticShader.fontColor, staticShader.backgroundColor, staticShader.sourceSize,
                                    appSettings.bloomQuality, appSettings.windowScaling]
    on_StaticSignatureChanged: {
        _invalidateCursorPicture()
        _syncBlink()
    }

    Loader {
        id: cursorPictureLoader

        active: blinkSwapEnabled

        // A layer is only updated when something that is drawn uses it, which
        // is not the case while the copy is taken: keep one pixel of it in the
        // scene, under the picture.
        width: 1
        height: 1
        z: -1

        sourceComponent: Item {
            property alias picture: cursorPicture

            ShaderEffect {
                id: frameBufferCopy

                property ShaderEffectSource source: frameBuffer

                width: staticShader.width
                height: staticShader.height
                blending: false
                visible: false
            }

            ShaderEffectSource {
                id: cursorPicture

                anchors.fill: parent
                sourceItem: frameBufferCopy
                hideSource: true
                live: false

                onScheduledUpdateCompleted: _snapshotCompleted()
            }
        }
    }
}
