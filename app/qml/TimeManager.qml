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
import QtQuick

// Clock driving the animated effects (noise, glowing line, sync, jitter,
// flickering and burn-in decay) of one window.
//
// A plain timer advances time at the requested rate, so the window is only
// redrawn when time (or the terminal content) actually changes. A per-frame
// animation would make Qt Quick render and present the window on every display
// refresh, even on the frames where nothing changed.
QtObject {
    id: timeManager

    property real time: 0

    // Whether the window showing the effects is on screen.
    property bool exposed: true

    // Effects per second.
    readonly property int fps: appSettings.effectsFps

    // Without any animated effect nothing depends on time, so the clock stops
    // and an idle terminal is not redrawn at all.
    readonly property bool animatedEffects: appSettings.staticNoise > 0
                                            || appSettings.glowingLine > 0
                                            || appSettings.horizontalSync > 0
                                            || appSettings.jitter > 0
                                            || appSettings.flickering > 0
                                            || appSettings.burnIn > 0

    // Time reaches the shaders as a 32 bit float, whose resolution degrades as
    // the value grows (after a few days steps would be longer than a frame).
    // Wrapping keeps it precise. The period is a multiple of the glowing line
    // period (1 / 0.15 s) so that it does not jump; the other effects only use
    // time to pick noise. Listeners holding timestamps must shift them back.
    readonly property real wrapPeriod: 2000
    signal wrapped(real period)

    property real _epochMs: Date.now()

    function _advance() {
        var seconds = (Date.now() - _epochMs) / 1000

        // The wall clock was set back: keep time monotonic.
        if (seconds < time) {
            _epochMs = Date.now() - time * 1000
            return
        }

        if (seconds >= wrapPeriod) {
            var shift = Math.floor(seconds / wrapPeriod) * wrapPeriod
            _epochMs += shift * 1000
            seconds -= shift
            wrapped(shift)
        }

        time = seconds
    }

    property var driver: Timer {
        interval: Math.max(1, Math.round(1000 / Math.max(1, timeManager.fps)))
        repeat: true
        running: timeManager.exposed && timeManager.animatedEffects
        onRunningChanged: if (running) timeManager._advance()
        onTriggered: timeManager._advance()
    }
}
