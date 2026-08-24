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
 * Composites a screen-share stream and a webcam stream into a single output stream,
 * drawing the webcam as an inset in the bottom-right corner of the screen frame.
 *
 * Frame production deliberately uses canvas.captureStream(0) (manual mode) plus an explicit
 * videoTrack.requestFrame() call on every draw tick, rather than canvas.captureStream(fps)'s
 * automatic capture. The auto-capture mode is suspected of being throttled or paused when the
 * tab is backgrounded, which is believed to be the root cause of the "recording freezes" defect
 * this feature exists to avoid, so we push frames explicitly instead of relying on it.
 *
 * @module    qtype_recordrtc/screen_video_compositor
 * @copyright 2026 The Open University
 * @license   http://www.gnu.org/copyleft/gpl.html GNU GPL v3 or later
 */

const FALLBACK_WIDTH = 1280;
const FALLBACK_HEIGHT = 720;
const DRAW_INTERVAL_MS = 1000 / 30;

/**
 * Wait until a video element actually has playable frames.
 *
 * @param {HTMLVideoElement} videoEl the (not-attached-to-DOM) video element playing a stream.
 * @param {number} timeoutMs how long to wait before giving up.
 * @return {Promise<void>} resolves once frames are available, rejects with an AbortError-shaped
 *                          error (so it maps onto the existing gumabort lang strings) on timeout.
 */
function waitUntilPlayable(videoEl, timeoutMs) {
    return videoEl.play().then(() => new Promise((resolve, reject) => {
        const start = performance.now();
        /**
         * Poll videoWidth/videoHeight until non-zero, or give up after the timeout.
         */
        function poll() {
            if (videoEl.videoWidth > 0 && videoEl.videoHeight > 0) {
                resolve();
                return;
            }
            if (performance.now() - start > timeoutMs) {
                const error = new Error('Timed out waiting for video to become playable');
                error.name = 'AbortError';
                reject(error);
                return;
            }
            requestAnimationFrame(poll);
        }
        poll();
    }));
}

/**
 * Build the audio track for the composited output, mixing microphone audio into the screen
 * share's own audio (if any) via a single AudioContext, or just passing one straight through
 * if there is only one audio source, or producing a silent track if there is none.
 *
 * @param {MediaStream} screenStream the screen-share stream (may or may not carry audio).
 * @param {MediaStream|null} micStream the microphone stream, or null if the user declined it.
 * @return {{track: MediaStreamTrack|null, audioContext: AudioContext|null}}
 */
function buildAudioTrack(screenStream, micStream) {
    const screenAudioTracks = screenStream.getAudioTracks();
    const micAudioTracks = micStream ? micStream.getAudioTracks() : [];

    const sourceCount = (screenAudioTracks.length > 0 ? 1 : 0) + (micAudioTracks.length > 0 ? 1 : 0);

    if (sourceCount === 0) {
        return {track: null, audioContext: null};
    }

    if (sourceCount === 1) {
        const onlyTrack = screenAudioTracks.length > 0 ? screenAudioTracks[0] : micAudioTracks[0];
        return {track: onlyTrack, audioContext: null};
    }

    // Two sources: mix them via a single AudioContext.
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    const audioContext = new AudioCtx();
    const destination = audioContext.createMediaStreamDestination();

    audioContext.createMediaStreamSource(new MediaStream([screenAudioTracks[0]])).connect(destination);
    audioContext.createMediaStreamSource(new MediaStream([micAudioTracks[0]])).connect(destination);

    return {track: destination.stream.getAudioTracks()[0], audioContext};
}

/**
 * Composite a screen stream and a camera stream into one output stream with the camera shown
 * as an inset in the bottom-right corner.
 *
 * @param {MediaStream} screenStream the screen-share video (and maybe audio) stream.
 * @param {MediaStream} cameraStream the webcam video stream.
 * @param {MediaStream|null} micStream the microphone audio stream, or null if not granted.
 * @param {Object} options
 * @param {number} [options.width] fallback canvas width, if the screen track exposes none.
 * @param {number} [options.height] fallback canvas height, if the screen track exposes none.
 * @return {Promise<{stream: MediaStream, stop: Function}>} the composited stream, and a function
 *         to stop everything the compositor itself created (draw loop, AudioContext, output
 *         track). This does not stop the source streams - the caller owns those.
 */
export function composite(screenStream, cameraStream, micStream, options = {}) {
    const screenVideoEl = document.createElement('video');
    screenVideoEl.srcObject = screenStream;
    screenVideoEl.muted = true;
    screenVideoEl.playsInline = true;

    const cameraVideoEl = document.createElement('video');
    cameraVideoEl.srcObject = cameraStream;
    cameraVideoEl.muted = true;
    cameraVideoEl.playsInline = true;

    return Promise.all([
        waitUntilPlayable(screenVideoEl, 8000),
        waitUntilPlayable(cameraVideoEl, 8000),
    ]).then(() => {
        const screenTrack = screenStream.getVideoTracks()[0];
        const trackSettings = screenTrack.getSettings ? screenTrack.getSettings() : {};
        const canvas = document.createElement('canvas');
        canvas.width = trackSettings.width || options.width || FALLBACK_WIDTH;
        canvas.height = trackSettings.height || options.height || FALLBACK_HEIGHT;
        const ctx = canvas.getContext('2d');

        const insetWidth = canvas.width / 5;

        /**
         * Draw one composited frame: the screen share, with the camera as a bottom-right inset.
         */
        function drawFrame() {
            ctx.drawImage(screenVideoEl, 0, 0, canvas.width, canvas.height);

            const cameraAspect = cameraVideoEl.videoWidth / cameraVideoEl.videoHeight;
            const insetHeight = insetWidth / cameraAspect;
            const insetX = canvas.width - insetWidth;
            const insetY = canvas.height - insetHeight;
            ctx.drawImage(cameraVideoEl, insetX, insetY, insetWidth, insetHeight);
        }

        // Manual mode: we push frames ourselves, rather than trusting captureStream(fps)'s
        // implicit auto-capture (see module doc comment for why).
        const canvasStream = canvas.captureStream(0);
        const canvasVideoTrack = canvasStream.getVideoTracks()[0];

        const drawInterval = setInterval(() => {
            drawFrame();
            canvasVideoTrack.requestFrame();
        }, DRAW_INTERVAL_MS);

        const {track: audioTrack, audioContext} = buildAudioTrack(screenStream, micStream);
        if (audioTrack) {
            canvasStream.addTrack(audioTrack);
        }

        let stopped = false;
        /**
         * Tear down everything the compositor itself created (idempotent).
         */
        function stop() {
            if (stopped) {
                return;
            }
            stopped = true;
            clearInterval(drawInterval);
            canvasStream.getTracks().forEach(track => track.stop());
            if (audioContext) {
                audioContext.close();
            }
        }

        return {stream: canvasStream, stop};
    });
}
