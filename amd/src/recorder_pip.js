// This file is part of Moodle - http://moodle.org/
//
// Moodle is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// Moodle is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with Moodle.  If not, see <http://www.gnu.org/licenses/>.

/**
 * Picture-in-picture support for display-capture widgets.
 *
 * Only Chromium browsers with documentPictureInPicture support expose a launcher.
 *
 * Browsers only let a top-level page open a PiP window, so a question embedded in an iframe
 * (for example by filter_embedquestion) asks the same-origin top-level page to open it.
 *
 * @module    qtype_recordrtc/recorder_pip
 * @copyright 2025 The Open University
 * @license   http://www.gnu.org/copyleft/gpl.html GNU GPL v3 or later
 */

import Log from 'core/log';
import {getString} from 'core/str';

/**
 * Registered display-capture widgets keyed by their DOM node.
 * Each entry contains the widget's launcher buttons and its recorder bridge.
 */
const launchers = new Map();

/**
 * The widget currently allowed to control a PiP window, or null.
 */
let activeWidget = null;

/**
 * Open PiP windows keyed by their widget.
 */
const openPips = new Map();

/**
 * Get the Document Picture-in-Picture API of the top-level page.
 *
 * @return {Object|null} the top-level page's documentPictureInPicture, or null if the browser does
 *      not support it or the top-level page is on another origin.
 */
function getPipApi() {
    try {
        return window.top.documentPictureInPicture ?? null;
    } catch (error) {
        // Reading a property of a cross-origin top-level window throws a SecurityError.
        return null;
    }
}

/**
 * @return {boolean} whether a Picture-in-Picture window can be opened from this page.
 */
function isSupported() {
    return getPipApi() !== null;
}

/**
 * Enable only the active widget's PiP launcher while another widget is recording.
 */
function updateLaunchers() {
    launchers.forEach((entry, widget) => {
        const disabled = activeWidget !== null && activeWidget !== widget;
        entry.launcherButtons.forEach((launcherButton) => {
            launcherButton.disabled = disabled;
        });
    });
}

/**
 * Set the active recording widget, locking out other PiP launchers and refreshing the active
 * widget's controls.
 *
 * @param {HTMLElement} widget the widget whose recording state has changed.
 * @param {boolean} isActive whether this widget is now the one recording.
 */
function setActiveWidget(widget, isActive) {
    if (isActive) {
        activeWidget = widget;
    } else if (activeWidget === widget) {
        activeWidget = null;
    }

    updateLaunchers();

    if (isActive) {
        [...openPips.keys()].forEach((otherWidget) => {
            if (otherWidget !== widget) {
                closePip(otherWidget);
            }
        });
    }

    if (openPips.has(widget)) {
        refreshPipContent(widget);
    }
}

/**
 * Close the given widget's PiP window, if open, and re-enable its launcher buttons, without
 * touching activeWidget or stopping any capture.
 *
 * @param {HTMLElement} widget the widget whose PiP window should be closed.
 */
function closePip(widget) {
    const handle = openPips.get(widget);
    if (!handle) {
        return;
    }
    openPips.delete(widget);
    if (handle.pipWindow && !handle.pipWindow.closed) {
        handle.pipWindow.close();
    }
    updateLaunchers();
    launchers.get(widget)?.bridge.onPipClosed?.();
}

/**
 * Copy page stylesheets, theme classes, and custom styling into the PiP document.
 *
 * @param {Document} pipDocument the PiP window's own document.
 */
function copyPageStylesInto(pipDocument) {
    const sourceHtml = document.documentElement;
    pipDocument.documentElement.className = sourceHtml.className;
    if (sourceHtml.lang) {
        pipDocument.documentElement.lang = sourceHtml.lang;
    }
    if (sourceHtml.dir) {
        pipDocument.documentElement.dir = sourceHtml.dir;
    }
    pipDocument.body.className = document.body.className;
    pipDocument.documentElement.style.cssText = sourceHtml.style.cssText;

    document.querySelectorAll('link[rel="stylesheet"], style').forEach((node) => {
        pipDocument.head.appendChild(node.cloneNode(true));
    });

    const pipOnlyStyle = pipDocument.createElement('style');
    pipOnlyStyle.textContent = `html, body { margin: 0; height: 100%; }
        body { padding: 1.5rem; overflow: visible; }`;
    pipDocument.head.appendChild(pipOnlyStyle);
}

/**
 * Render or update the cloned recording controls inside the PiP window.
 *
 * @param {HTMLElement} widget the widget whose controls are being cloned.
 * @param {Object} entry this widget's {launcherButtons, bridge} registry entry.
 */
function renderPipBody(widget, entry) {
    const handle = openPips.get(widget);
    const pipWindow = handle.pipWindow;
    const mainButtonWrapper = widget.querySelector('button.qtype_recordrtc-main-button')?.parentElement;
    const controlRow = widget.querySelector('.qtype_recordrtc-control-row');
    const isRecording = !!(controlRow && !controlRow.classList.contains('hide'));

    const pipWrapper = pipWindow.document.createElement('div');
    pipWrapper.className = 'qtype-recordrtc-pip';

    let controlRowClone = null;
    if (isRecording) {
        controlRowClone = controlRow.cloneNode(true);
        pipWrapper.appendChild(controlRowClone);
    } else if (mainButtonWrapper) {
        pipWrapper.appendChild(mainButtonWrapper.cloneNode(true));
    }
    // A PiP window must not host another PiP launcher, wherever it landed in the clone.
    pipWrapper.querySelectorAll('[data-pip-launcher]').forEach((node) => node.remove());

    const pipPauseButton = controlRowClone?.querySelector('.qtype_recordrtc-pause-button button');
    pipWrapper.addEventListener('click', (clickEvent) => {
        const clickedButton = clickEvent.target.closest('button');
        if (!clickedButton) {
            return;
        }
        clickEvent.preventDefault();
        entry.bridge.performAction(clickedButton === pipPauseButton ? 'pauseresume' : 'mainbutton');
    });

    const previousWrapper = pipWindow.document.querySelector('.qtype-recordrtc-pip');
    previousWrapper?.remove();
    pipWindow.document.body.appendChild(pipWrapper);

    handle.timerNode = controlRowClone?.querySelector('.qtype_recordrtc-time-left') ?? null;
    handle.pauseButton = pipPauseButton ?? null;
    const progressBar = controlRowClone?.querySelector('.qtype_recordrtc-timer-front');
    if (progressBar) {
        entry.bridge.initProgressBarAnimation(progressBar);
    }
}

/**
 * Refresh the open PiP window's cloned controls for the given widget, if it is currently
 * controlling a PiP window. Called whenever the widget's recording state changes (e.g. 'Start
 * recording' clicked, or a capture failure reverting it to 'new'), so the PiP always mirrors
 * what the page itself would be showing.
 *
 * @param {HTMLElement} widget the widget whose PiP content (if open) should be refreshed.
 */
function refreshPipContent(widget) {
    if (!openPips.has(widget)) {
        return;
    }
    const entry = launchers.get(widget);
    if (!entry) {
        return;
    }
    renderPipBody(widget, entry);
}

/**
 * Handle a click on a widget's PiP launcher: refuse a cross-widget request while another widget
 * is recording, focus an already-open same-widget PiP window, or open a new one - leaving any
 * other widget's own open PiP window untouched.
 *
 * @param {HTMLElement} widget the widget whose launcher was clicked.
 */
function requestPip(widget) {
    const entry = launchers.get(widget);
    if (!entry) {
        return;
    }

    if (activeWidget !== null && activeWidget !== widget) {
        Log.debug('PiP launcher ignored - another widget is currently recording.');
        return;
    }

    const alreadyOpen = openPips.get(widget);
    if (alreadyOpen) {
        alreadyOpen.pipWindow?.focus();
        return;
    }

    getPipApi().requestWindow({
        width: 384,
        height: 80,
        preferInitialWindowPlacement: true,
    })
        .then((pipWindow) => {
            copyPageStylesInto(pipWindow.document);

            const handle = {
                widget: widget,
                pipWindow: pipWindow,
                timerNode: null,
                liveRegion: null,
            };
            openPips.set(widget, handle);

            const liveRegion = pipWindow.document.createElement('div');
            liveRegion.className = 'qtype_recordrtc-live-region sr-only visually-hidden';
            liveRegion.setAttribute('aria-live', 'polite');
            liveRegion.setAttribute('role', 'status');
            liveRegion.setAttribute('aria-atomic', 'true');
            pipWindow.document.body.appendChild(liveRegion);
            handle.liveRegion = liveRegion;

            renderPipBody(widget, entry);
            pipWindow.addEventListener('pagehide', () => closePip(widget));
            updatePipAnnouncement(widget, 'pipopened');
            return pipWindow;
        })
        .catch((error) => {
            Log.debug('Picture-in-Picture window failed to open.');
            Log.debug(error);
        });
}

/**
 * Close every PiP window this page opened. A PiP window opened for an embedded question belongs to
 * the top-level page, so it would outlive the question's iframe when that reloads or navigates.
 */
function closeAllPips() {
    [...openPips.keys()].forEach(closePip);
}

window.addEventListener('pagehide', closeAllPips);

/**
 * Register a display-capture widget's PiP launcher buttons.
 *
 * @param {HTMLElement} widget the widget's outer DOM node.
 * @param {Object} bridge {performAction, initProgressBarAnimation} callbacks into the widget's Recorder.
 */
function initPipLauncher(widget, bridge) {
    const launcherButtons = widget.querySelectorAll('[data-pip-launcher]');
    if (launcherButtons.length === 0) {
        return;
    }

    if (!isSupported()) {
        launcherButtons.forEach((launcherButton) => {
            launcherButton.hidden = true;
            launcherButton.disabled = true;
        });
        return;
    }

    launcherButtons.forEach((launcherButton) => {
        launcherButton.hidden = false;
        launcherButton.disabled = false;
        launcherButton.addEventListener('click', () => requestPip(widget));
    });
    launchers.set(widget, {launcherButtons, bridge});
    updateLaunchers();
}

/**
 * Update the PiP timer text for the given widget.
 *
 * @param {HTMLElement} widget the widget whose PiP timer should update.
 * @param {string} startLabel text to show for the start-time label.
 * @param {string} endLabel text to show for the end-time label.
 */
function updatePipTimer(widget, startLabel, endLabel) {
    const handle = openPips.get(widget);
    if (handle && handle.timerNode) {
        handle.timerNode.querySelectorAll('.timer-start').forEach((node) => {
            node.innerText = startLabel;
        });
        handle.timerNode.querySelectorAll('.timer-end').forEach((node) => {
            node.innerText = endLabel;
        });
    }
}

/**
 * Mirror the recorder announcement into the open PiP live region.
 *
 * @param {HTMLElement} widget the widget whose PiP live region should announce.
 * @param {string} text resolved recorder state announcement.
 * @return {boolean} true if the PiP accepted the announcement.
 */
function updatePipAnnouncement(widget, text) {
    const handle = openPips.get(widget);
    if (handle && handle.liveRegion) {
        getString(text, 'qtype_recordrtc')
            .then(str => {
                handle.liveRegion.textContent = str;
                return str;
            })
            .catch(Log.debug);
        return true;
    }
    return false;
}

/**
 * Update the PiP pause/resume control for the given widget.
 *
 * @param {HTMLElement} widget the widget whose PiP control should update.
 * @param {string} langString lang string key for the button label.
 * @param {boolean} visible whether the control should be shown.
 */
function updatePipControls(widget, langString, visible = true) {
    const handle = openPips.get(widget);
    if (handle && handle.pauseButton) {
        getString(langString, 'qtype_recordrtc')
            .then(str => {
                handle.pauseButton.innerText = str;
                return str;
            })
            .catch(Log.debug);
        handle.pauseButton.parentElement.classList.toggle('hide', !visible);
    }
}

export {
    initPipLauncher,
    setActiveWidget,
    refreshPipContent,
    closePip,
    updatePipTimer,
    updatePipControls,
};
