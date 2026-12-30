package com.limelight.lindo;

import android.app.Activity;
import android.app.Dialog;
import android.content.Intent;
import android.content.ServiceConnection;
import android.opengl.GLSurfaceView;
import android.os.Build;
import android.os.Bundle;
import android.text.InputType;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.HorizontalScrollView;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.limelight.LimeLog;
import com.limelight.R;
import com.limelight.binding.PlatformBinding;
import com.limelight.computers.ComputerManagerService;
import com.limelight.grid.assets.DiskAssetLoader;
import com.limelight.nvstream.http.ComputerDetails;
import com.limelight.nvstream.http.NvApp;
import com.limelight.nvstream.http.NvHTTP;
import com.limelight.nvstream.http.PairingManager;
import com.limelight.preferences.GlPreferences;
import com.limelight.utils.ServerHelper;
import com.limelight.utils.UiHelper;

import java.net.URI;
import java.util.LinkedHashMap;
import java.util.Map;

import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

/** The first screen: your computers, with settings and "add" in the corner. */
public class HomeActivity extends Activity {
    private Ui ui;
    private String theme;
    private ComputerManagerService.ComputerManagerBinder binder;
    private ServiceConnection connection;
    private boolean polling, foreground, built;
    private FrameLayout root;
    private LinearLayout hosts;
    private View empty;
    private final Map<String, HostCard> cards = new LinkedHashMap<>();
    private Dialog pairing;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        Prefs.applyFirstRunDefaults(this);

        // The video decoder setup needs the GPU name; read it once and cache it
        final GlPreferences gl = GlPreferences.readPreferences(this);
        if (!gl.savedFingerprint.equals(Build.FINGERPRINT) || gl.glRenderer.isEmpty()) {
            GLSurfaceView surface = new GLSurfaceView(this);
            surface.setRenderer(new GLSurfaceView.Renderer() {
                @Override
                public void onSurfaceCreated(GL10 g, EGLConfig config) {
                    gl.glRenderer = g.glGetString(GL10.GL_RENDERER);
                    gl.savedFingerprint = Build.FINGERPRINT;
                    gl.writePreferences();
                    LimeLog.info("Fetched GL Renderer: " + gl.glRenderer);
                    runOnUiThread(HomeActivity.this::start);
                }

                @Override
                public void onSurfaceChanged(GL10 g, int w, int h) {
                }

                @Override
                public void onDrawFrame(GL10 g) {
                }
            });
            setContentView(surface);
        } else {
            start();
        }
    }

    private void start() {
        if (built || isDestroyed()) {
            return;
        }
        build();
        UiHelper.setLocale(this);
        Updater.check(this, false);
        connection = Nav.bind(this, b -> {
            binder = b;
            startPolling();
        });
    }

    private void build() {
        theme = Prefs.theme(this);
        ui = Ui.from(this);
        cards.clear();

        root = ui.frame();
        root.setBackgroundColor(ui.bg);

        TextView title = ui.text("Computers", 56, 600, ui.text);
        title.setLetterSpacing(-0.02f);
        FrameLayout.LayoutParams tp = new FrameLayout.LayoutParams(-2, -2);
        tp.setMargins(ui.px(96), ui.px(ui.compact ? 56 : 92), 0, 0);
        root.addView(title, tp);

        LinearLayout tools = ui.row();
        tools.setBackground(ui.cardShape(24));
        tools.setPadding(ui.px(8), ui.px(8), ui.px(8), ui.px(8));
        FrameLayout add = ui.tool(R.drawable.lindo_ic_plus, "Add a computer", v -> addComputer());
        FrameLayout settings = ui.tool(R.drawable.lindo_ic_gear_six, "Settings",
                v -> startActivity(new Intent(this, SettingsActivity.class)));
        tools.addView(add);
        LinearLayout.LayoutParams sp = Ui.lp(ui.px(72), ui.px(72));
        sp.leftMargin = ui.px(8);
        tools.addView(settings, sp);
        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(-2, -2, Gravity.TOP | Gravity.END);
        lp.setMargins(0, ui.px(ui.compact ? 40 : 72), ui.px(96), 0);
        root.addView(tools, lp);

        hosts = ui.row();
        hosts.setGravity(Gravity.CENTER);
        hosts.setPadding(ui.px(96), ui.px(40), ui.px(96), ui.px(40));
        HorizontalScrollView scroll = new HorizontalScrollView(this);
        scroll.setFillViewport(true);
        scroll.setHorizontalScrollBarEnabled(false);
        Ui.unclip(scroll);
        scroll.addView(hosts, new FrameLayout.LayoutParams(-2, -1, Gravity.CENTER));
        FrameLayout.LayoutParams hp = new FrameLayout.LayoutParams(-1, ui.px(520), Gravity.TOP);
        hp.topMargin = ui.px(ui.compact ? 190 : 280);
        root.addView(scroll, hp);

        LinearLayout none = ui.column();
        none.setGravity(Gravity.CENTER_HORIZONTAL);
        TextView looking = ui.text("Looking for your computer…", 36, 600, ui.text);
        looking.setGravity(Gravity.CENTER);
        none.addView(looking);
        TextView hint = ui.text("Keep the PC on and on the same network, or press + to type its address.", 26, 400, ui.text2);
        hint.setGravity(Gravity.CENTER);
        hint.setPadding(0, ui.px(20), 0, ui.px(48));
        none.addView(hint);
        LinearLayout buttons = ui.row();
        LinearLayout wake = ui.button(R.drawable.lindo_ic_power, "Wake PC", false, 80);
        wake.setOnClickListener(v -> Nav.wake(this));
        LinearLayout game = ui.button(R.drawable.lindo_ic_game_controller, "Game Mode", false, 80);
        game.setOnClickListener(v -> Nav.gameMode(this));
        buttons.addView(wake);
        buttons.addView(ui.space(24, 1));
        buttons.addView(game);
        none.addView(buttons, Ui.lp(-2, -2));
        FrameLayout.LayoutParams np = new FrameLayout.LayoutParams(-1, -2, Gravity.CENTER);
        root.addView(none, np);
        empty = none;

        built = true;
        setContentView(root);
        add.requestFocus();
    }

    /** Draw the computers we already know about (also used by screenshot tests). */
    void show(ComputerDetails details) {
        HostCard card = cards.get(details.uuid);
        boolean first = cards.isEmpty();
        if (card == null) {
            card = new HostCard(details.uuid);
            cards.put(details.uuid, card);
            LinearLayout.LayoutParams p = Ui.lp(ui.px(1024), ui.px(400));
            p.leftMargin = first ? 0 : ui.px(48);
            hosts.addView(card.view, p);
            empty.setVisibility(View.GONE);
        }
        card.update(details);
        View focus = getCurrentFocus();
        if (first && (focus == null || focus.getContentDescription() != null)) {
            card.primary.requestFocus();
        }
    }

    private class HostCard {
        final String uuid;
        final LinearLayout view;
        final TextView name, status, last;
        final View dot;
        final LinearLayout primary, secondary;
        ComputerDetails details;

        HostCard(String uuid) {
            this.uuid = uuid;
            view = ui.row();
            view.setBackground(ui.cardShape(28));
            view.setPadding(ui.px(48), ui.px(48), ui.px(48), ui.px(48));

            FrameLayout tile = ui.frame();
            tile.setBackground(ui.shape(ui.control, 32));
            ImageView icon = ui.icon(R.drawable.lindo_ic_desktop_tower, 168, ui.text);
            tile.addView(icon, new FrameLayout.LayoutParams(ui.px(168), ui.px(168), Gravity.CENTER));
            view.addView(tile, Ui.lp(ui.px(302), ui.px(302)));

            LinearLayout info = ui.column();
            LinearLayout.LayoutParams ip = new LinearLayout.LayoutParams(0, ui.px(302), 1);
            ip.leftMargin = ui.px(48);
            view.addView(info, ip);

            name = ui.text("", 56, 600, ui.text);
            name.setLetterSpacing(-0.02f);
            info.addView(name);

            LinearLayout line = ui.row();
            line.setPadding(0, ui.px(18), 0, 0);
            dot = ui.dot(ui.off, 12);
            line.addView(dot);
            status = ui.text("", 26, 500, ui.text2);
            status.setPadding(ui.px(14), 0, 0, 0);
            line.addView(status);
            info.addView(line);

            last = ui.text("", 26, 400, ui.text2);
            last.setPadding(0, ui.px(20), 0, 0);
            info.addView(last);

            View gap = new View(HomeActivity.this);
            info.addView(gap, new LinearLayout.LayoutParams(1, 0, 1));

            LinearLayout buttons = ui.row();
            primary = ui.button(R.drawable.lindo_ic_play, "Open", true, 80);
            secondary = ui.button(R.drawable.lindo_ic_squares_four, "All apps", false, 80);
            buttons.addView(primary, new LinearLayout.LayoutParams(0, ui.px(80), 1));
            LinearLayout.LayoutParams bp = new LinearLayout.LayoutParams(0, ui.px(80), 1);
            bp.leftMargin = ui.px(24);
            buttons.addView(secondary, bp);
            info.addView(buttons, Ui.lp(-1, -2));

            View.OnLongClickListener more = v -> {
                options(details);
                return true;
            };
            primary.setOnLongClickListener(more);
            secondary.setOnLongClickListener(more);
        }

        void update(ComputerDetails d) {
            details = d;
            name.setText(d.name);
            boolean online = d.state == ComputerDetails.State.ONLINE;
            boolean unknown = d.state == ComputerDetails.State.UNKNOWN;
            boolean paired = d.pairState == PairingManager.PairState.PAIRED;
            dot.getBackground().setTint(online ? ui.ok : ui.off);
            status.setText(unknown ? "Checking…" : !online ? "Offline"
                    : !paired ? "Online · not paired yet" : d.runningGameId != 0 ? "Online · running now" : "Online");

            String lastName = Prefs.lastAppName(HomeActivity.this, d.uuid);
            last.setText(lastName != null ? "Last played: " + lastName : ui.touch ? "Press and hold for more options" : "Hold Select for more options");

            if (online && paired) {
                boolean resume = lastName != null || d.runningGameId != 0;
                ui.setButton(primary, R.drawable.lindo_ic_play, resume ? "Resume" : "Open");
                primary.setOnClickListener(v -> {
                    if (resume) resume(details);
                    else openApps(details);
                });
                ui.setButton(secondary, R.drawable.lindo_ic_squares_four, "All apps");
                secondary.setOnClickListener(v -> openApps(details));
            } else if (online) {
                ui.setButton(primary, R.drawable.lindo_ic_check, "Pair");
                primary.setOnClickListener(v -> pair(details));
                ui.setButton(secondary, R.drawable.lindo_ic_x, "Remove");
                secondary.setOnClickListener(v -> remove(details));
            } else {
                ui.setButton(primary, R.drawable.lindo_ic_power, "Wake PC");
                primary.setOnClickListener(v -> Nav.wake(HomeActivity.this));
                ui.setButton(secondary, R.drawable.lindo_ic_game_controller, "Game Mode");
                secondary.setOnClickListener(v -> Nav.gameMode(HomeActivity.this));
            }
        }
    }

    private void openApps(ComputerDetails d) {
        Intent i = new Intent(this, ComputerActivity.class);
        i.putExtra(ComputerActivity.UUID, d.uuid);
        i.putExtra(ComputerActivity.NAME, d.name);
        startActivity(i);
    }

    /** Jump straight back into the game that is running, or the last one played. */
    private void resume(ComputerDetails d) {
        String list = d.rawAppList != null ? d.rawAppList : cachedApps(d.uuid);
        if (binder == null || list == null) {
            openApps(d);
            return;
        }
        try {
            NvApp target = null;
            int lastId = Prefs.lastAppId(this, d.uuid);
            for (NvApp app : NvHTTP.getAppListByReader(new java.io.StringReader(list))) {
                if (d.runningGameId != 0 ? app.getAppId() == d.runningGameId : app.getAppId() == lastId) {
                    target = app;
                    break;
                }
            }
            if (target == null) {
                openApps(d);
                return;
            }
            Prefs.setLastApp(this, d.uuid, target.getAppName(), target.getAppId());
            ServerHelper.doStart(this, target, d, binder, com.limelight.preferences.PreferenceConfiguration
                    .readPreferences(this).useVirtualDisplay);
        } catch (Exception e) {
            LimeLog.warning("Resume failed: " + e.getMessage());
            openApps(d);
        }
    }

    private String cachedApps(String uuid) {
        try (java.io.InputStreamReader in = new java.io.InputStreamReader(
                com.limelight.utils.CacheHelper.openCacheFileForInput(getCacheDir(), "applist", uuid))) {
            StringBuilder text = new StringBuilder();
            char[] part = new char[4096];
            int n;
            while ((n = in.read(part)) != -1) text.append(part, 0, n);
            return text.toString();
        } catch (java.io.IOException e) {
            return null;
        }
    }

    private void options(ComputerDetails d) {
        if (d == null) return;
        String[] labels = {"Open apps", "Wake PC", "Game Mode", "Work Mode", "Unpair", "Remove from this list"};
        ui.choose(this, d.name, labels, -1, index -> {
            if (index == 0) openApps(d);
            else if (index == 1) Nav.wake(this);
            else if (index == 2) Nav.gameMode(this);
            else if (index == 3) Nav.workMode(this);
            else if (index == 4) unpair(d);
            else remove(d);
        });
    }

    private void pair(ComputerDetails d) {
        if (binder == null || d.activeAddress == null) {
            Nav.toast(this, "The PC is not reachable yet.");
            return;
        }
        final String pin = PairingManager.generatePinString();
        pairing = ui.message(this, "Pair with " + d.name,
                "On the PC, open the Vibepollo page, go to PIN and enter:\n\n" + pin.replace("", "  ").trim()
                        + "\n\nThis window closes by itself when the PC accepts it.",
                "Hide", null, null);
        final ComputerManagerService.ComputerManagerBinder b = binder;
        new Thread(() -> {
            String error = null;
            boolean paired = false;
            try {
                stopPolling(true);
                NvHTTP http = new NvHTTP(ServerHelper.getCurrentAddressFromComputer(d), d.httpsPort,
                        b.getUniqueId(), d.serverCert, PlatformBinding.getCryptoProvider(this));
                if (http.getPairState() == PairingManager.PairState.PAIRED) {
                    paired = true;
                } else {
                    PairingManager manager = http.getPairingManager();
                    PairingManager.PairState state = manager.pair(http.getServerInfo(true), pin, null);
                    if (state == PairingManager.PairState.PAIRED) {
                        paired = true;
                        b.getComputer(d.uuid).serverCert = manager.getPairedCert();
                        b.invalidateStateForComputer(d.uuid);
                    } else if (state == PairingManager.PairState.PIN_WRONG) {
                        error = "That PIN didn't match. Try again.";
                    } else if (state == PairingManager.PairState.ALREADY_IN_PROGRESS) {
                        error = "The PC is already pairing with something else.";
                    } else {
                        error = d.runningGameId != 0
                                ? "Close the running game on the PC, then pair again."
                                : "Pairing failed. Try again.";
                    }
                }
            } catch (Exception e) {
                error = "Pairing failed: " + e.getMessage();
            }
            final String message = error;
            final boolean success = paired;
            runOnUiThread(() -> {
                if (pairing != null) {
                    pairing.dismiss();
                    pairing = null;
                }
                if (message != null) Nav.toast(this, message);
                if (success) openApps(d);
                else startPolling();
            });
        }).start();
    }

    private void unpair(ComputerDetails d) {
        if (binder == null || d.activeAddress == null) {
            Nav.toast(this, "The PC is offline.");
            return;
        }
        final String id = binder.getUniqueId();
        new Thread(() -> {
            String message;
            try {
                NvHTTP http = new NvHTTP(ServerHelper.getCurrentAddressFromComputer(d), d.httpsPort, id,
                        d.serverCert, PlatformBinding.getCryptoProvider(this));
                if (http.getPairState() == PairingManager.PairState.PAIRED) {
                    http.unpair();
                    message = "Unpaired.";
                } else {
                    message = "This TV is not paired with that PC.";
                }
            } catch (Exception e) {
                message = "Couldn't unpair: " + e.getMessage();
            }
            final String result = message;
            runOnUiThread(() -> Nav.toast(this, result));
        }).start();
    }

    private void remove(ComputerDetails d) {
        if (binder == null) return;
        ui.message(this, "Remove " + d.name + "?", "You can add it again with the + button.", "Remove", () -> {
            binder.removeComputer(d);
            new DiskAssetLoader(this).deleteAssetsForComputer(d.uuid);
            HostCard card = cards.remove(d.uuid);
            if (card != null) hosts.removeView(card.view);
            if (cards.isEmpty()) empty.setVisibility(View.VISIBLE);
        }, "Cancel");
    }

    private void addComputer() {
        ui.input(this, "Add a computer", "", "IP address, for example 192.168.1.20",
                InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI, value -> {
                    if (value.isEmpty() || binder == null) return;
                    Nav.toast(this, "Looking for " + value + "…");
                    final ComputerManagerService.ComputerManagerBinder b = binder;
                    new Thread(() -> {
                        boolean ok = false;
                        try {
                            URI uri = new URI("art://" + value);
                            if (uri.getHost() != null) {
                                ComputerDetails details = new ComputerDetails();
                                details.manualAddress = new ComputerDetails.AddressTuple(uri.getHost(),
                                        uri.getPort() == -1 ? NvHTTP.DEFAULT_HTTP_PORT : uri.getPort());
                                ok = b.addComputerBlocking(details);
                            }
                        } catch (Exception e) {
                            LimeLog.warning("Add computer failed: " + e.getMessage());
                        }
                        final boolean added = ok;
                        runOnUiThread(() -> Nav.toast(this, added ? "Computer added."
                                : "Couldn't find a computer at that address."));
                    }).start();
                });
    }

    private synchronized void startPolling() {
        if (binder == null || polling || !foreground) return;
        polling = true;
        binder.startPolling(details -> {
            ComputerDetails copy = new ComputerDetails(details);
            runOnUiThread(() -> {
                if (!isDestroyed()) show(copy);
            });
        });
    }

    private synchronized void stopPolling(boolean wait) {
        if (binder == null || !polling) return;
        binder.stopPolling();
        if (wait) binder.waitForPollingStopped();
        polling = false;
    }

    @Override
    public boolean onKeyUp(int keyCode, KeyEvent event) {
        // The remote's Menu key (or a controller's Start) opens the options of the focused computer
        if (keyCode == KeyEvent.KEYCODE_MENU || keyCode == KeyEvent.KEYCODE_BUTTON_START) {
            View focus = getCurrentFocus();
            for (HostCard card : cards.values()) {
                if (focus == card.primary || focus == card.secondary) {
                    options(card.details);
                    return true;
                }
            }
        }
        return super.onKeyUp(keyCode, event);
    }

    @Override
    protected void onResume() {
        super.onResume();
        foreground = true;
        UiHelper.showDecoderCrashDialog(this);
        if (built) Updater.check(this, false);
        if (built && !Prefs.theme(this).equals(theme)) {
            Map<String, ComputerDetails> known = new LinkedHashMap<>();
            for (HostCard card : cards.values()) known.put(card.uuid, card.details);
            build();
            for (ComputerDetails d : known.values()) show(d);
        } else if (built) {
            for (HostCard card : cards.values()) card.update(card.details);
        }
        startPolling();
    }

    @Override
    protected void onPause() {
        foreground = false;
        stopPolling(false);
        super.onPause();
    }

    @Override
    protected void onDestroy() {
        if (pairing != null) pairing.dismiss();
        if (connection != null) unbindService(connection);
        super.onDestroy();
    }
}
