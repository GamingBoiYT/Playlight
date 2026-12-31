package com.limelight.binding.video;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

import java.util.Random;

import org.junit.Test;

public class FramePacerTest {

    @Test
    public void showsFramesInTheOrderTheyArrived() {
        FramePacer pacer = new FramePacer();
        pacer.offer(1);
        pacer.offer(2);
        assertEquals(1, pacer.take());
        assertEquals(2, pacer.take());
        assertEquals(FramePacer.NONE, pacer.take());
    }

    @Test
    public void pushesOutTheOldestFrameOnlyWhenFull() {
        FramePacer pacer = new FramePacer();
        for (int i = 0; i < FramePacer.CAPACITY; i++) {
            assertEquals(FramePacer.NONE, pacer.offer(i));
        }
        assertEquals(0, pacer.offer(99));
        assertEquals(FramePacer.CAPACITY, pacer.size());
    }

    @Test
    public void shortBacklogIsKeptButALongOneIsTrimmed() {
        FramePacer pacer = new FramePacer();
        for (int i = 0; i < FramePacer.CAPACITY; i++) {
            pacer.offer(i);
        }
        for (int i = 1; i < FramePacer.FULL_REFRESHES_BEFORE_SKIP; i++) {
            assertEquals(FramePacer.NONE, pacer.catchUp());
        }
        assertEquals(0, pacer.catchUp());
        assertEquals(FramePacer.CAPACITY - 1, pacer.size());
    }

    @Test
    public void spareFrameIsDroppedOnlyIfItIsNeverNeeded() {
        FramePacer pacer = new FramePacer();
        pacer.offer(0);
        pacer.offer(1);
        for (int i = 1; i < FramePacer.UNUSED_SPARE_REFRESHES_BEFORE_SKIP; i++) {
            assertEquals(FramePacer.NONE, pacer.catchUp());
        }
        assertEquals(0, pacer.catchUp());
        assertEquals(1, pacer.size());
    }

    @Test
    public void clearForgetsEverything() {
        FramePacer pacer = new FramePacer();
        pacer.offer(1);
        pacer.clear();
        assertEquals(FramePacer.NONE, pacer.take());
    }

    /** Simulates one minute of uneven frame arrival against a steady screen. */
    private static int[] run(double streamFps, double screenHz, double jitterMs, long seed) {
        Random random = new Random(seed);
        FramePacer pacer = new FramePacer();
        int frames = (int) (streamFps * 60);
        double[] arrival = new double[frames];
        double previous = 0;
        for (int i = 0; i < frames; i++) {
            double t = i * 1000.0 / streamFps + 8.0 + (random.nextDouble() * 2 - 1) * jitterMs;
            arrival[i] = previous = Math.max(previous, t);
        }
        int shown = 0, skipped = 0, repeated = 0, next = 0, last = -1;
        double waitMs = 0;
        for (int v = 1; v * 1000.0 / screenHz < 60000; v++) {
            double now = v * 1000.0 / screenHz;
            while (next < frames && arrival[next] <= now) {
                if (pacer.offer(next++) != FramePacer.NONE) skipped++;
            }
            if (pacer.catchUp() != FramePacer.NONE) skipped++;
            int frame = pacer.take();
            if (frame == FramePacer.NONE) {
                if (shown > 0) repeated++;
            } else {
                assertTrue("frames must never go backwards", frame > last);
                last = frame;
                shown++;
                waitMs += now - arrival[frame];
            }
        }
        System.out.printf("stream %.2f screen %.2f jitter +-%.0f ms: shown %d skipped %d repeated %d avg wait %.1f ms%n",
                streamFps, screenHz, jitterMs, shown, skipped, repeated, waitMs / shown);
        return new int[] {shown, skipped, repeated, (int) Math.round(waitMs / shown)};
    }

    @Test
    public void unevenArrivalStaysSmooth() {
        int[] result = run(60, 60, 7, 1);
        assertTrue("skipped " + result[1], result[1] <= 3);
        assertTrue("repeated " + result[2], result[2] <= 3);
        assertTrue("delay " + result[3], result[3] <= 30);
    }

    @Test
    public void screenSlightlySlowerThanStreamSkipsOnlyTheExtraFrames() {
        // 60 fps into a 59.94 Hz TV: about 4 frames a minute have no refresh of their own
        int[] result = run(60, 59.94, 5, 2);
        assertTrue("skipped " + result[1], result[1] <= 6);
        assertTrue("repeated " + result[2], result[2] <= 3);
        assertTrue("delay " + result[3], result[3] <= 30);
    }

    @Test
    public void heavyJitterNeverBuildsUpDelay() {
        int[] result = run(60, 60, 20, 3);
        assertTrue("delay " + result[3], result[3] <= 40);
        assertTrue("skipped " + result[1], result[1] <= 120);
    }
}
