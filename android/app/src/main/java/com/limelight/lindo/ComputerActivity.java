package com.limelight.lindo;

import android.app.Activity;
import android.content.Intent;
import android.content.ServiceConnection;
import android.graphics.Bitmap;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.limelight.LimeLog;
import com.limelight.R;
import com.limelight.computers.ComputerManagerService;
import com.limelight.nvstream.http.ComputerDetails;
import com.limelight.nvstream.http.NvApp;
import com.limelight.nvstream.http.NvHTTP;
import com.limelight.preferences.PreferenceConfiguration;
import com.limelight.utils.ServerHelper;
import com.limelight.utils.UiHelper;

import java.io.StringReader;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/** One computer: its apps, and the Wake / Game Mode / Work Mode bar. */
public class ComputerActivity extends Activity {
    static final String UUID = "uuid";
    static final String NAME = "name";

    private Ui ui;
    private String uuid;
    private ComputerManagerService.ComputerManagerBinder binder;
    private ServiceConnection connection;
    private ComputerManagerService.ApplistPoller poller;
    private ComputerDetails computer;
    private boolean polling, foreground;
    private String lastList;
    private int lastRunning = -1;

    private TextView title, status, message;
    private View dot;
    private LinearLayout apps;
    private HorizontalScrollView scroll;
    private LinearLayout wakeButton;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        uuid = getIntent().getStringExtra(UUID);
        themeShown = Prefs.theme(this);
        ui = Ui.from(this);
        UiHelper.setLocale(this);
        build(getIntent().getStringExtra(NAME));
        connection = Nav.bind(this, b -> {
            binder = b;
            ComputerDetails d = b.getComputer(uuid);
            if (d == null) {
                finish();
                return;
            }
            update(new ComputerDetails(d));
            startPolling();
        });
    }

    private void build(String name) {
        FrameLayout root = ui.frame();
        root.setBackgroundColor(ui.bg);

        LinearLayout header = ui.row();
        FrameLayout back = ui.tool(R.drawable.lindo_ic_caret_left, "Back", v -> finish());
        back.setBackground(ui.cardShape(18).ring(ui.focus, 4 * ui.unit, 4 * ui.unit));
        header.addView(back);
        LinearLayout names = ui.column();
        LinearLayout.LayoutParams np = Ui.lp(-2, -2);
        np.leftMargin = ui.px(32);
        title = ui.text(name == null ? "" : name, 48, 600, ui.text);
        title.setLetterSpacing(-0.02f);
        names.addView(title);
        LinearLayout line = ui.row();
        line.setPadding(0, ui.px(12), 0, 0);
        dot = ui.dot(ui.off, 12);
        line.addView(dot);
        status = ui.text("Checking…", 24, 500, ui.text2);
        status.setPadding(ui.px(12), 0, 0, 0);
        line.addView(status);
        names.addView(line);
        header.addView(names, np);
        FrameLayout.LayoutParams hp = new FrameLayout.LayoutParams(-2, -2, Gravity.TOP | Gravity.START);
        hp.setMargins(ui.px(96), ui.px(ui.compact ? 40 : 72), 0, 0);
        root.addView(header, hp);

        FrameLayout settings = ui.tool(R.drawable.lindo_ic_gear_six, "Settings",
                v -> startActivity(new Intent(this, SettingsActivity.class)));
        settings.setBackground(ui.cardShape(18).ring(ui.focus, 4 * ui.unit, 4 * ui.unit));
        FrameLayout.LayoutParams sp = new FrameLayout.LayoutParams(ui.px(72), ui.px(72), Gravity.TOP | Gravity.END);
        sp.setMargins(0, ui.px(ui.compact ? 40 : 72), ui.px(96), 0);
        root.addView(settings, sp);

        apps = ui.row();
        apps.setGravity(Gravity.CENTER);
        apps.setPadding(ui.px(96), ui.px(40), ui.px(96), ui.px(48));
        scroll = new HorizontalScrollView(this);
        scroll.setFillViewport(true);
        scroll.setHorizontalScrollBarEnabled(false);
        Ui.unclip(scroll);
        scroll.addView(apps, new FrameLayout.LayoutParams(-2, -1, Gravity.CENTER));
        FrameLayout.LayoutParams ap = new FrameLayout.LayoutParams(-1, ui.px(440), Gravity.TOP);
        ap.topMargin = ui.px(ui.compact ? 156 : 280);
        root.addView(scroll, ap);

        message = ui.text("Loading apps…", 32, 500, ui.text2);
        message.setGravity(Gravity.CENTER);
        FrameLayout.LayoutParams mp = new FrameLayout.LayoutParams(-1, -2, Gravity.CENTER);
        root.addView(message, mp);

        LinearLayout bar = ui.row();
        bar.setBackground(ui.cardShape(28));
        bar.setPadding(ui.px(16), ui.px(16), ui.px(16), ui.px(16));
        wakeButton = ui.button(R.drawable.lindo_ic_power, "Wake PC", false, 80);
        wakeButton.setOnClickListener(v -> Nav.wake(this));
        LinearLayout game = ui.button(R.drawable.lindo_ic_game_controller, "Game Mode", false, 80);
        game.setOnClickListener(v -> Nav.gameMode(this));
        LinearLayout work = ui.button(R.drawable.lindo_ic_briefcase, "Work Mode", false, 80);
        work.setOnClickListener(v -> Nav.workMode(this));
        bar.addView(wakeButton, new LinearLayout.LayoutParams(0, ui.px(80), 1));
        LinearLayout.LayoutParams gp = new LinearLayout.LayoutParams(0, ui.px(80), 1);
        gp.leftMargin = ui.px(16);
        bar.addView(game, gp);
        LinearLayout.LayoutParams wp = new LinearLayout.LayoutParams(0, ui.px(80), 1);
        wp.leftMargin = ui.px(16);
        bar.addView(work, wp);
        FrameLayout.LayoutParams bp = new FrameLayout.LayoutParams(ui.px(1024), -2,
                Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
        bp.bottomMargin = ui.px(ui.compact ? 32 : 96);
        root.addView(bar, bp);

        setContentView(root);
        wakeButton.requestFocus();
    }

    private void update(ComputerDetails d) {
        computer = d;
        title.setText(d.name);
        boolean online = d.state == ComputerDetails.State.ONLINE;
        dot.getBackground().setTint(online ? ui.ok : ui.off);
        status.setText(online ? "Online" : d.state == ComputerDetails.State.UNKNOWN ? "Checking…" : "Offline");

        if (d.rawAppList != null && (!d.rawAppList.equals(lastList) || d.runningGameId != lastRunning)) {
            try {
                showApps(NvHTTP.getAppListByReader(new StringReader(d.rawAppList)), d.runningGameId);
                lastList = d.rawAppList;
                lastRunning = d.runningGameId;
            } catch (Exception e) {
                LimeLog.warning("App list: " + e.getMessage());
            }
        }
        if (apps.getChildCount() == 0) {
            message.setText(online ? "Loading apps…" : "The PC is off or asleep. Press Wake PC.");
            message.setVisibility(View.VISIBLE);
        }
    }

    /** Also used by screenshot tests. */
    void showApps(List<NvApp> list, int running) {
        View focus = getCurrentFocus();
        int focusedId = focus != null && focus.getTag() instanceof Integer ? (Integer) focus.getTag() : 0;
        int wanted = focusedId != 0 ? focusedId
                : running != 0 ? running : Prefs.lastAppId(this, uuid);
        boolean moveFocus = apps.getChildCount() == 0 || focusedId != 0;

        apps.removeAllViews();
        View target = null;
        for (NvApp app : new ArrayList<>(list)) {
            View card = card(app, app.getAppId() == running);
            LinearLayout.LayoutParams p = Ui.lp(ui.px(400), ui.px(336));
            p.leftMargin = apps.getChildCount() == 0 ? 0 : ui.px(48);
            apps.addView(card, p);
            if (target == null || app.getAppId() == wanted) target = card;
        }
        message.setVisibility(list.isEmpty() ? View.VISIBLE : View.GONE);
        if (list.isEmpty()) message.setText("This PC has no apps to show.");
        if (moveFocus && target != null) target.requestFocus();
    }

    private View card(NvApp app, boolean running) {
        LinearLayout card = ui.column();
        card.setBackground(ui.cardShape(28).ring(ui.focus, 4 * ui.unit, 4 * ui.unit));
        card.setPadding(ui.px(32), ui.px(32), ui.px(32), ui.px(32));
        card.setGravity(Gravity.CENTER_HORIZONTAL);
        card.setFocusable(true);
        card.setClickable(true);
        card.setTag(app.getAppId());

        FrameLayout mark = ui.frame();
        mark.setBackground(ui.shape(ui.control, 24));
        ImageView icon = ui.icon(iconFor(app.getAppName()), 64, ui.text);
        mark.addView(icon, new FrameLayout.LayoutParams(ui.px(64), ui.px(64), Gravity.CENTER));
        card.addView(mark, Ui.lp(ui.px(112), ui.px(112)));

        TextView name = ui.text(app.getAppName(), 36, 600, ui.text);
        name.setGravity(Gravity.CENTER);
        name.setPadding(0, ui.px(40), 0, 0);
        card.addView(name, Ui.lp(-1, -2));
        TextView sub = ui.text(running ? "Running now" : " ", 24, 500, ui.ok);
        sub.setGravity(Gravity.CENTER);
        sub.setPadding(0, ui.px(16), 0, 0);
        card.addView(sub, Ui.lp(-1, -2));

        card.setOnFocusChangeListener((v, has) -> {
            v.animate().scaleX(has ? 1.04f : 1f).scaleY(has ? 1.04f : 1f).setDuration(180).start();
            mark.setBackground(ui.shape(has ? ui.accent : ui.control, 24));
            icon.setImageTintList(android.content.res.ColorStateList.valueOf(has ? ui.onAccent : ui.text));
        });
        card.setOnClickListener(v -> start(app));
        card.setOnLongClickListener(v -> {
            options(app);
            return true;
        });
        return card;
    }

    private static int iconFor(String name) {
        String n = name.toLowerCase(Locale.ROOT);
        if (n.contains("desktop")) return R.drawable.lindo_ic_monitor;
        if (n.contains("xbox") || n.contains("steam") || n.contains("playnite") || n.contains("game"))
            return R.drawable.lindo_ic_game_controller;
        return R.drawable.lindo_ic_squares_four;
    }

    private void start(NvApp app) {
        if (binder == null || computer == null) return;
        final ComputerDetails d = computer;
        Runnable go = () -> {
            Prefs.setLastApp(this, uuid, app.getAppName(), app.getAppId());
            ServerHelper.doStart(this, app, d, binder,
                    PreferenceConfiguration.readPreferences(this).useVirtualDisplay);
        };
        if (d.runningGameId != 0 && d.runningGameId != app.getAppId()) {
            ui.message(this, "Quit what's running and start " + app.getAppName() + "?",
                    "Anything unsaved in the running game will be lost.", "Quit and start",
                    () -> ServerHelper.doQuit(this, d, new NvApp("the running game", "", d.runningGameId, false), binder,
                            () -> runOnUiThread(go)), "Cancel");
        } else {
            go.run();
        }
    }

    private void options(NvApp app) {
        if (binder == null || computer == null) return;
        boolean running = computer.runningGameId == app.getAppId();
        String[] labels = running ? new String[]{"Resume", "Quit game"} : new String[]{"Start"};
        ui.choose(this, app.getAppName(), labels, -1, index -> {
            if (index == 0) start(app);
            else ui.message(this, "Quit " + app.getAppName() + "?", "Anything unsaved will be lost.", "Quit",
                    () -> ServerHelper.doQuit(this, computer, app, binder, () -> {
                        if (poller != null) poller.pollNow();
                    }), "Cancel");
        });
    }

    private synchronized void startPolling() {
        if (binder == null || polling || !foreground || computer == null) return;
        polling = true;
        binder.startPolling(details -> {
            if (!details.uuid.equalsIgnoreCase(uuid)) return;
            ComputerDetails copy = new ComputerDetails(details);
            runOnUiThread(() -> {
                if (!isDestroyed()) update(copy);
            });
        });
        poller = binder.createAppListPoller(binder.getComputer(uuid));
        poller.start();
    }

    private synchronized void stopPolling() {
        if (binder == null || !polling) return;
        if (poller != null) poller.stop();
        binder.stopPolling();
        polling = false;
    }

    @Override
    protected void onResume() {
        super.onResume();
        foreground = true;
        lastRunning = -1;
        if (!Prefs.theme(this).equals(themeShown)) {
            themeShown = Prefs.theme(this);
            ui = Ui.from(this);
            apps = null;
            build(computer == null ? getIntent().getStringExtra(NAME) : computer.name);
            lastList = null;
            if (computer != null) update(computer);
        }
        startPolling();
    }

    private String themeShown;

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
