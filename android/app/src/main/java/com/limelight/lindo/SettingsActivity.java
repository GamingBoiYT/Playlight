package com.limelight.lindo;

import android.app.Activity;
import android.app.Dialog;
import android.content.ServiceConnection;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import com.limelight.LimeLog;
import com.limelight.R;
import com.limelight.binding.PlatformBinding;
import com.limelight.computers.ComputerManagerService;
import com.limelight.nvstream.http.ComputerDetails;
import com.limelight.nvstream.http.NvHTTP;
import com.limelight.nvstream.http.PairingManager;
import com.limelight.preferences.PreferenceConfiguration;
import com.limelight.utils.ServerHelper;

/** Every setting on one page, with the System / Dark / Light switch in the corner. */
public class SettingsActivity extends Activity {
    private Ui ui;
    private SharedPreferences prefs;
    private ComputerManagerService.ComputerManagerBinder binder;
    private ServiceConnection connection;
    private ComputerDetails pc;
    private boolean polling, foreground;
    private LinearLayout bitrateRow;
    private int themeFocus = -1;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        Prefs.applyFirstRunDefaults(this);
        prefs = Prefs.of(this);
        if (state != null) themeFocus = state.getInt("themeFocus", -1);
        build();
        connection = Nav.bind(this, b -> {
            binder = b;
            startPolling();
        });
    }

    private void build() {
        ui = Ui.from(this);
        FrameLayout root = ui.frame();
        root.setBackgroundColor(ui.bg);

        LinearLayout header = ui.row();
        FrameLayout back = ui.tool(R.drawable.lindo_ic_caret_left, "Back", v -> finish());
        back.setBackground(ui.cardShape(18).ring(ui.focus, 4 * ui.unit, 4 * ui.unit));
        header.addView(back);
        TextView title = ui.text("Settings", 48, 600, ui.text);
        title.setLetterSpacing(-0.02f);
        title.setPadding(ui.px(32), 0, 0, 0);
        header.addView(title);
        FrameLayout.LayoutParams hp = new FrameLayout.LayoutParams(-2, -2, Gravity.TOP | Gravity.START);
        hp.setMargins(ui.px(96), ui.px(72), 0, 0);
        root.addView(header, hp);

        FrameLayout.LayoutParams tp = new FrameLayout.LayoutParams(-2, ui.px(72), Gravity.TOP | Gravity.END);
        tp.setMargins(0, ui.px(72), ui.px(96), 0);
        View themes = themeSwitch();
        root.addView(themes, tp);

        LinearLayout columns = ui.row();
        columns.setGravity(Gravity.TOP);
        columns.setPadding(ui.px(96), ui.px(24), ui.px(96), ui.px(64));
        LinearLayout left = ui.column();
        LinearLayout right = ui.column();
        columns.addView(left, new LinearLayout.LayoutParams(0, -2, 1));
        LinearLayout.LayoutParams rp = new LinearLayout.LayoutParams(0, -2, 1);
        rp.leftMargin = ui.px(48);
        columns.addView(right, rp);

        Section picture = section(left, "Picture");
        View first = picture.addViewReturn(resolution());
        picture.add(frameRate());
        bitrateRow = bitrate();
        picture.add(bitrateRow);
        picture.add(pacing());
        picture.add(codec());
        picture.add(toggle("HDR", "checkbox_enable_hdr", false));
        picture.add(toggle("Ultra low delay mode", "checkbox_ultra_low_latency", false));
        picture.add(stats());
        if (ui.touch) {
            Section touch = section(left, "Touch");
            touch.add(toggle("On-screen controller", "checkbox_show_onscreen_controls", false));
            touch.add(toggle("Menu button during a stream", "checkbox_enable_floating_button", false));
        }

        LinearLayout sound = section(right, "Controller and sound");
        sound.addView(controller());
        sound.addView(audio());
        sound.addView(toggle("Reconnect if the stream drops", Prefs.RECONNECT, true));
        LinearLayout speed = ui.listRow("Network speed test", "Picks a bitrate");
        speed.setOnClickListener(v -> speedTest());
        sound.addView(speed);

        LinearLayout links = section(right, "PC buttons");
        links.addView(link("Wake PC", Prefs.WAKE_URL));
        links.addView(link("Game Mode", Prefs.GAME_URL));
        links.addView(link("Work Mode", Prefs.WORK_URL));
        LinearLayout reset = ui.listRow("Clear the three links", "");
        reset.setOnClickListener(v -> {
            prefs.edit().putString(Prefs.WAKE_URL, "").putString(Prefs.GAME_URL, "")
                    .putString(Prefs.WORK_URL, "").apply();
            Nav.toast(this, "Links cleared.");
            recreate();
        });
        links.addView(reset);

        Section about = section(right, "About");
        LinearLayout update = ui.listRow("Version " + Updater.installedVersion(this), "Check for updates");
        update.setOnClickListener(v -> Updater.check(this, true));
        about.add(update);

        ScrollView scroll = new ScrollView(this);
        scroll.setVerticalScrollBarEnabled(false);
        scroll.setClipToPadding(false);
        scroll.addView(columns);
        FrameLayout.LayoutParams sp = new FrameLayout.LayoutParams(-1, -1);
        sp.topMargin = ui.px(176);
        root.addView(scroll, sp);

        setContentView(root);
        if (themeFocus >= 0) ((LinearLayout) themes).getChildAt(themeFocus).requestFocus();
        else first.requestFocus();
    }

    /** A titled card; {@code add} is the same as addView. */
    private Section section(LinearLayout column, String name) {
        TextView label = ui.text(name, 26, 600, ui.text2);
        label.setPadding(ui.px(32), column.getChildCount() == 0 ? 0 : ui.px(40), 0, ui.px(16));
        column.addView(label);
        Section card = new Section();
        card.setBackground(ui.cardShape(28));
        card.setPadding(ui.px(12), ui.px(12), ui.px(12), ui.px(12));
        column.addView(card, Ui.lp(-1, -2));
        return card;
    }

    private class Section extends LinearLayout {
        Section() {
            super(SettingsActivity.this);
            setOrientation(VERTICAL);
            Ui.unclip(this);
        }

        void add(View v) {
            addView(v, Ui.lp(-1, -2));
        }

        View addViewReturn(View v) {
            add(v);
            return v;
        }
    }

    private View themeSwitch() {
        LinearLayout bar = ui.row();
        bar.setBackground(ui.cardShape(22));
        bar.setPadding(ui.px(6), ui.px(6), ui.px(6), ui.px(6));
        String[] values = {"system", "dark", "light"};
        String[] names = {"System", "Dark", "Light"};
        String current = Prefs.theme(this);
        for (int i = 0; i < values.length; i++) {
            boolean on = values[i].equals(current);
            TextView t = ui.text(names[i], 24, 600, on ? ui.onAccent : ui.text2);
            t.setGravity(Gravity.CENTER);
            t.setBackground(ui.shape(on ? ui.accent : 0, 16).ring(ui.focus, 3 * ui.unit, 3 * ui.unit));
            t.setFocusable(true);
            t.setClickable(true);
            Ui.lift(t, 1.04f);
            final int index = i;
            t.setOnClickListener(v -> {
                prefs.edit().putString(Prefs.THEME, values[index]).apply();
                themeFocus = index;
                recreate();
            });
            bar.addView(t, Ui.lp(ui.px(140), ui.px(60)));
        }
        return bar;
    }

    private LinearLayout picker(String label, String title, String[] names, int selected, Ui.Pick pick) {
        LinearLayout row = ui.listRow(label, names[selected]);
        final int[] current = {selected};
        row.setOnClickListener(v -> ui.choose(this, title, names, current[0], index -> {
            current[0] = index;
            Ui.setRowValue(row, names[index]);
            pick.on(index);
        }));
        return row;
    }

    private LinearLayout resolution() {
        int i = Options.indexOf(Options.RESOLUTION_VALUES, prefs.getString("list_resolution", "1920x1080"));
        return picker("Resolution", "Resolution", Options.RESOLUTION_NAMES, i,
                n -> prefs.edit().putString("list_resolution", Options.RESOLUTION_VALUES[n]).apply());
    }

    private LinearLayout frameRate() {
        int[] rates = Options.frameRates(this);
        String[] names = new String[rates.length];
        int selected = 0;
        for (int i = 0; i < rates.length; i++) {
            names[i] = rates[i] + " fps";
            if (String.valueOf(rates[i]).equals(prefs.getString("list_fps", "60"))) selected = i;
        }
        return picker("Frame rate", "Frame rate", names, selected,
                n -> prefs.edit().putString("list_fps", String.valueOf(rates[n])).apply());
    }

    private LinearLayout bitrate() {
        int kbps = prefs.getInt("seekbar_bitrate_kbps", 40000);
        return picker("Bitrate", "Bitrate", Options.bitrateNames(), Options.nearestBitrate(kbps),
                n -> prefs.edit().putInt("seekbar_bitrate_kbps", Options.BITRATES_MBPS[n] * 1000).apply());
    }

    private LinearLayout pacing() {
        int i = Options.indexOf(Options.PACING_VALUES, prefs.getString("frame_pacing", "balanced"));
        return picker("Frame pacing", "Frame pacing", Options.PACING_NAMES, i,
                n -> prefs.edit().putString("frame_pacing", Options.PACING_VALUES[n]).apply());
    }

    private LinearLayout codec() {
        int i = Options.indexOf(Options.CODEC_VALUES, prefs.getString("video_format", "auto"));
        return picker("Video codec", "Video codec", Options.CODEC_NAMES, i,
                n -> prefs.edit().putString("video_format", Options.CODEC_VALUES[n]).apply());
    }

    private LinearLayout stats() {
        return picker("Statistics overlay", "Statistics overlay", Options.STATS_NAMES, Options.stats(prefs),
                n -> Options.setStats(prefs, n));
    }

    private LinearLayout controller() {
        int i = Options.indexOf(Options.CONTROLLER_VALUES, Prefs.controller(this));
        return picker("Controller the PC sees", "Controller the PC sees", Options.CONTROLLER_NAMES, i,
                n -> prefs.edit().putString(Prefs.CONTROLLER, Options.CONTROLLER_VALUES[n]).apply());
    }

    private LinearLayout audio() {
        int i = Options.indexOf(Options.AUDIO_VALUES, prefs.getString("list_audio_config", "2"));
        return picker("Audio", "Audio", Options.AUDIO_NAMES, i,
                n -> prefs.edit().putString("list_audio_config", Options.AUDIO_VALUES[n]).apply());
    }

    private LinearLayout toggle(String label, String key, boolean fallback) {
        LinearLayout row = ui.listRow(label, prefs.getBoolean(key, fallback) ? "On" : "Off");
        row.setOnClickListener(v -> {
            boolean now = !prefs.getBoolean(key, fallback);
            prefs.edit().putBoolean(key, now).apply();
            Ui.setRowValue(row, now ? "On" : "Off");
        });
        return row;
    }

    private static String host(String url) {
        String h = url == null ? null : Uri.parse(url).getHost();
        return h == null ? "Not set" : h;
    }

    private LinearLayout link(String label, String key) {
        LinearLayout row = ui.listRow(label + " link", host(Prefs.url(this, key)));
        row.setOnClickListener(v -> ui.input(this, label + " link", Prefs.url(this, key), "http://…",
                InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI, value -> {
                    prefs.edit().putString(key, value).apply();
                    Ui.setRowValue(row, host(value));
                }));
        return row;
    }

    private void speedTest() {
        if (binder == null || pc == null) {
            Nav.toast(this, "The speed test needs a paired PC that is online.");
            return;
        }
        final ComputerDetails target = pc;
        final String id = binder.getUniqueId();
        Dialog wait = ui.message(this, "Testing your network…",
                "Pulling 32 MB from " + target.name + ". This takes a few seconds.", "Hide", null, null);
        new Thread(() -> {
            double mbps = 0;
            String error = null;
            try {
                NvHTTP http = new NvHTTP(ServerHelper.getCurrentAddressFromComputer(target), target.httpsPort,
                        id, target.serverCert, PlatformBinding.getCryptoProvider(this));
                mbps = http.measureBandwidthMbps();
            } catch (Exception e) {
                LimeLog.warning("Speed test: " + e.getMessage());
                error = "The test failed. It needs Vibepollo on the PC and this TV paired with it.";
            }
            final double speed = mbps;
            final String problem = error;
            runOnUiThread(() -> {
                if (isFinishing() || isDestroyed()) return;
                wait.dismiss();
                if (problem != null) {
                    Nav.toast(this, problem);
                    return;
                }
                // Leave headroom for Wi-Fi ups and downs
                int pick = 0;
                for (int i = 0; i < Options.BITRATES_MBPS.length; i++) {
                    if (Options.BITRATES_MBPS[i] <= speed * 0.6) pick = i;
                }
                final int chosen = Options.BITRATES_MBPS[pick];
                ui.message(this, "About " + Math.round(speed) + " Mbps",
                        "For a steady picture, " + chosen + " Mbps is a safe bitrate.", "Use " + chosen + " Mbps",
                        () -> {
                            prefs.edit().putInt("seekbar_bitrate_kbps", chosen * 1000).apply();
                            Ui.setRowValue(bitrateRow, chosen + " Mbps");
                        }, "Keep mine");
            });
        }).start();
    }

    private synchronized void startPolling() {
        if (binder == null || polling || !foreground) return;
        polling = true;
        binder.startPolling(details -> {
            if (details.state == ComputerDetails.State.ONLINE
                    && details.pairState == PairingManager.PairState.PAIRED) {
                pc = new ComputerDetails(details);
            }
        });
    }

    private synchronized void stopPolling() {
        if (binder == null || !polling) return;
        binder.stopPolling();
        polling = false;
    }

    @Override
    protected void onSaveInstanceState(Bundle state) {
        super.onSaveInstanceState(state);
        state.putInt("themeFocus", themeFocus);
    }

    @Override
    protected void onResume() {
        super.onResume();
        foreground = true;
        startPolling();
    }

    @Override
    protected void onPause() {
        foreground = false;
        stopPolling();
        super.onPause();
    }

    @Override
    protected void onDestroy() {
        if (connection != null) unbindService(connection);
        super.onDestroy();
    }
}
