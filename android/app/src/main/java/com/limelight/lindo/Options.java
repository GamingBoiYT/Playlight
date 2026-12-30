package com.limelight.lindo;

import android.content.Context;
import android.content.SharedPreferences;
import android.view.Display;
import android.view.WindowManager;

import java.util.ArrayList;
import java.util.List;

/** The choices offered for each stream setting, shared by Settings and the in-stream menu. */
final class Options {
    static final int[] BITRATES_MBPS = {10, 15, 20, 30, 40, 50, 60, 80, 100, 120, 150};
    static final String[] PACING_VALUES = {"latency", "balanced", "cap-fps", "smoothness"};
    static final String[] PACING_NAMES = {"Lowest delay", "Balanced", "Capped to frame rate", "Smoothest"};
    static final String[] RESOLUTION_VALUES = {"1280x720", "1920x1080", "2560x1440", "3840x2160"};
    static final String[] RESOLUTION_NAMES = {"720p", "1080p", "1440p", "4K"};
    static final String[] AUDIO_VALUES = {"2", "51", "71"};
    static final String[] AUDIO_NAMES = {"Stereo", "5.1 surround", "7.1 surround"};
    static final String[] CODEC_VALUES = {"auto", "forceh265", "forceav1", "neverh265"};
    static final String[] CODEC_NAMES = {"Automatic", "HEVC", "AV1", "H.264"};
    static final String[] STATS_NAMES = {"Off", "Small line", "Full details"};
    static final String[] CONTROLLER_VALUES = {Prefs.CONTROLLER_AUTO, Prefs.CONTROLLER_DUALSENSE, Prefs.CONTROLLER_XBOX};
    static final String[] CONTROLLER_NAMES = {"Match my controller", "DualSense", "Xbox Series"};

    private Options() {}

    static int indexOf(String[] values, String value) {
        for (int i = 0; i < values.length; i++) {
            if (values[i].equals(value)) return i;
        }
        return 0;
    }

    static int nearestBitrate(int kbps) {
        int best = 0;
        for (int i = 1; i < BITRATES_MBPS.length; i++) {
            if (Math.abs(BITRATES_MBPS[i] * 1000 - kbps) < Math.abs(BITRATES_MBPS[best] * 1000 - kbps)) best = i;
        }
        return best;
    }

    static String[] bitrateNames() {
        String[] names = new String[BITRATES_MBPS.length];
        for (int i = 0; i < names.length; i++) names[i] = BITRATES_MBPS[i] + " Mbps";
        return names;
    }

    static int[] frameRates(Context context) {
        Display display = ((WindowManager) context.getSystemService(Context.WINDOW_SERVICE)).getDefaultDisplay();
        float max = display.getRefreshRate();
        for (Display.Mode mode : display.getSupportedModes()) max = Math.max(max, mode.getRefreshRate());
        List<Integer> rates = new ArrayList<>();
        rates.add(30);
        rates.add(60);
        if (max >= 89) rates.add(90);
        if (max >= 119) rates.add(120);
        int[] out = new int[rates.size()];
        for (int i = 0; i < out.length; i++) out[i] = rates.get(i);
        return out;
    }

    static int stats(SharedPreferences p) {
        if (!p.getBoolean("checkbox_enable_perf_overlay", false)) return 0;
        return p.getBoolean("checkbox_enable_perf_overlay_lite", false) ? 1 : 2;
    }

    static void setStats(SharedPreferences p, int index) {
        p.edit().putBoolean("checkbox_enable_perf_overlay", index != 0)
                .putBoolean("checkbox_enable_perf_overlay_lite", index == 1)
                .putBoolean("checkbox_enable_perf_overlay_lite_dialog", false)
                .apply();
    }
}
