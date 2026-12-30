package com.limelight.lindo;

import android.content.Context;
import android.content.SharedPreferences;
import android.preference.PreferenceManager;

/** App settings. Stream settings reuse Artemis' own keys so the streaming code reads them unchanged. */
public final class Prefs {
    public static final String THEME = "lindo_theme";
    public static final String WAKE_URL = "lindo_wake_url";
    public static final String GAME_URL = "lindo_game_url";
    public static final String WORK_URL = "lindo_work_url";
    public static final String CONTROLLER = "lindo_controller_type";
    public static final String RECONNECT = "lindo_auto_reconnect";

    public static final String CONTROLLER_AUTO = "auto";
    public static final String CONTROLLER_DUALSENSE = "ps";
    public static final String CONTROLLER_XBOX = "xbox";

    private Prefs() {}

    public static SharedPreferences of(Context c) {
        return PreferenceManager.getDefaultSharedPreferences(c);
    }

    /** First run: write defaults that suit a Fire TV Stick 4K Max on a home network. */
    public static void applyFirstRunDefaults(Context c) {
        SharedPreferences p = of(c);
        seedLinks(c, p);
        if (p.getBoolean("lindo_defaults_done", false)) {
            return;
        }
        androidx.preference.PreferenceManager.setDefaultValues(c, com.limelight.R.xml.preferences, false);
        p.edit()
                .putString("list_resolution", "1920x1080")
                .putString("list_fps", "60")
                .putInt("seekbar_bitrate_kbps", 40000)
                .putString("frame_pacing", "balanced")
                .putString("video_format", "auto")
                .putBoolean("checkbox_enable_perf_overlay", false)
                // Without a remote or controller, this is how the menu is opened
                .putBoolean("checkbox_enable_floating_button",
                        c.getPackageManager().hasSystemFeature("android.hardware.touchscreen"))
                .putBoolean("lindo_defaults_done", true)
                .apply();
    }

    /**
     * Personal builds can carry their owner's PC links (see private.properties in build.gradle).
     * They are copied into the settings once, so later public updates keep them.
     * Public builds contain none.
     */
    private static void seedLinks(Context c, SharedPreferences p) {
        String[] keys = {WAKE_URL, GAME_URL, WORK_URL};
        int[] ids = {com.limelight.R.string.pl_seed_wake, com.limelight.R.string.pl_seed_game,
                com.limelight.R.string.pl_seed_work};
        for (int i = 0; i < keys.length; i++) {
            String value = c.getString(ids[i]);
            if (!value.isEmpty() && !p.contains(keys[i])) {
                p.edit().putString(keys[i], value).apply();
            }
        }
    }

    public static String theme(Context c) {
        return of(c).getString(THEME, "dark");
    }

    public static String url(Context c, String key) {
        return of(c).getString(key, "");
    }

    public static String controller(Context c) {
        return of(c).getString(CONTROLLER, CONTROLLER_AUTO);
    }

    public static String controllerName(String value) {
        if (CONTROLLER_DUALSENSE.equals(value)) return "DualSense";
        if (CONTROLLER_XBOX.equals(value)) return "Xbox Series";
        return "Automatic";
    }

    public static void setLastApp(Context c, String pc, String appName, int appId) {
        of(c).edit().putString("lindo_last_name_" + pc, appName).putInt("lindo_last_id_" + pc, appId).apply();
    }

    public static String lastAppName(Context c, String pc) {
        return of(c).getString("lindo_last_name_" + pc, null);
    }

    public static int lastAppId(Context c, String pc) {
        return of(c).getInt("lindo_last_id_" + pc, 0);
    }
}
