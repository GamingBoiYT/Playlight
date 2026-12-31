package com.limelight.binding.video;

import java.util.ArrayDeque;

/**
 * Holds decoded frames until the screen is ready for them (the "Smooth" frame pacing mode).
 *
 * The decoder thread offers frames; once per screen refresh the display thread calls
 * {@link #catchUp()} and then {@link #take()}. One spare frame is allowed to wait, so a frame that
 * arrives a few milliseconds late does not leave a refresh without a new picture. That costs at
 * most about one frame of delay. The spare is dropped again if the stream stays steady enough that
 * it is never needed, and a longer backlog is trimmed so the delay cannot keep growing.
 *
 * Frames are identified by their decoder output buffer index. {@link #NONE} means "no frame".
 */
final class FramePacer {
    static final int NONE = -1;

    /** Most frames that may wait at once: the next one, a spare and room for a short burst. */
    static final int CAPACITY = 3;

    /** Refreshes in a row with a full queue before one frame is skipped to shorten the delay. */
    static final int FULL_REFRESHES_BEFORE_SKIP = 30;

    /** Refreshes in a row without needing the spare frame (10 s at 60 Hz) before it is dropped. */
    static final int UNUSED_SPARE_REFRESHES_BEFORE_SKIP = 600;

    private final ArrayDeque<Integer> waiting = new ArrayDeque<>();
    private int fullStreak;
    private int spareUnusedStreak;

    /** Adds a new frame. Returns the oldest frame if it had to be pushed out, else NONE. */
    synchronized int offer(int frame) {
        int pushedOut = waiting.size() >= CAPACITY ? waiting.removeFirst() : NONE;
        waiting.addLast(frame);
        return pushedOut;
    }

    /** Returns a frame to skip because it is only adding delay, else NONE. */
    synchronized int catchUp() {
        fullStreak = waiting.size() >= CAPACITY ? fullStreak + 1 : 0;
        spareUnusedStreak = waiting.size() >= 2 ? spareUnusedStreak + 1 : 0;
        if (fullStreak < FULL_REFRESHES_BEFORE_SKIP
                && spareUnusedStreak < UNUSED_SPARE_REFRESHES_BEFORE_SKIP) {
            return NONE;
        }
        fullStreak = 0;
        spareUnusedStreak = 0;
        return waiting.removeFirst();
    }

    /** Returns the frame to show on this refresh, or NONE if no new frame has arrived. */
    synchronized int take() {
        Integer frame = waiting.pollFirst();
        return frame == null ? NONE : frame;
    }

    synchronized int size() {
        return waiting.size();
    }

    /** Forgets all frames. Use only when the decoder has invalidated its buffers. */
    synchronized void clear() {
        waiting.clear();
        fullStreak = 0;
        spareUnusedStreak = 0;
    }
}
