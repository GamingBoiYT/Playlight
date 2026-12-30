package com.limelight.lindo;

import android.app.Dialog;
import android.graphics.drawable.ColorDrawable;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.view.Window;
import android.view.WindowManager;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.limelight.Game;
import com.limelight.LimeLog;
import com.limelight.R;
import com.limelight.binding.input.GameInputDevice;
import com.limelight.binding.input.KeyboardTranslator;
import com.limelight.nvstream.jni.MoonBridge;

/** The in-stream menu: hold Start + Select on a controller, or press Back on the remote. */
public class StreamMenu implements Game.GameMenuCallbacks {
    private final Game game;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private Ui ui;
    private Dialog dialog;
    private TextView fps, delay, codec;
    private StreamKeyboard keyboard;

    private final Runnable refresh = new Runnable() {
        @Override
        public void run() {
            if (dialog == null || !dialog.isShowing()) return;
            updateStats();
            handler.postDelayed(this, 500);
        }
    };

    public StreamMenu(Game game) {
        this.game = game;
    }

    @Override
    public boolean isMenuOpen() {
        return dialog != null && dialog.isShowing();
    }

    @Override
    public void hideMenu() {
        handler.removeCallbacks(refresh);
        if (dialog != null) {
            try {
                dialog.dismiss();
            } catch (IllegalArgumentException ignored) {
                // The activity window is already gone
            }
            dialog = null;
        }
    }

    @Override
    public void showMenu(GameInputDevice device) {
        if (game.isFinishing() || isMenuOpen()) return;
        game.releaseInputs();
        ui = Ui.fitting(game, 1820);
        dialog = new Dialog(game, android.R.style.Theme_Translucent_NoTitleBar_Fullscreen);
        dialog.setContentView(build());
        prepare(dialog);
        dialog.show();
        handler.post(refresh);
    }

    static void prepare(Dialog d) {
        Window w = d.getWindow();
        if (w != null) {
            w.setBackgroundDrawable(new ColorDrawable(0));
            w.setLayout(-1, -1);
            w.addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN);
            w.getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION);
        }
    }

    /** Controller buttons inside our overlays: A presses, B closes, Start/Select do nothing. */
    static boolean padKey(Dialog d, int keyCode, KeyEvent event) {
        boolean up = event.getAction() == KeyEvent.ACTION_UP;
        if (keyCode == KeyEvent.KEYCODE_BUTTON_B) {
            if (up && !event.isCanceled()) d.dismiss();
            return true;
        }
        if (keyCode == KeyEvent.KEYCODE_BUTTON_A) {
            View focus = d.getCurrentFocus();
            if (up && focus != null) focus.performClick();
            return true;
        }
        return keyCode == KeyEvent.KEYCODE_BUTTON_START || keyCode == KeyEvent.KEYCODE_BUTTON_SELECT;
    }

    private View build() {
        FrameLayout root = ui.frame();

        LinearLayout pill = ui.row();
        pill.setBackground(ui.cardShape(22));
        pill.setPadding(ui.px(28), 0, ui.px(28), 0);
        fps = ui.text("– fps", 24, 600, ui.text);
        delay = ui.text("", 24, 500, ui.text2);
        codec = ui.text("", 24, 500, ui.text2);
        fps.setFontFeatureSettings("tnum");
        delay.setFontFeatureSettings("tnum");
        pill.addView(fps);
        delay.setPadding(ui.px(32), 0, 0, 0);
        pill.addView(delay);
        codec.setPadding(ui.px(32), 0, 0, 0);
        pill.addView(codec);
        FrameLayout.LayoutParams pp = new FrameLayout.LayoutParams(-2, ui.px(64), Gravity.BOTTOM | Gravity.START);
        pp.setMargins(ui.px(64), 0, 0, ui.px(264));
        root.addView(pill, pp);

        LinearLayout bar = ui.row();
        bar.setBackground(ui.cardShape(28));
        bar.setPadding(ui.px(16), ui.px(16), ui.px(16), ui.px(16));

        add(bar, R.drawable.lindo_ic_keyboard, "Keyboard", "", 176, v -> {
            hideMenu();
            keyboard = new StreamKeyboard(game);
            keyboard.show();
        });
        add(bar, R.drawable.lindo_ic_chart_bar, "Overlay", game.isStatsShown() ? "On" : "Off", 176, v -> {
            game.toggleStats();
            setSub(v, game.isStatsShown() ? "On" : "Off");
        });
        add(bar, R.drawable.lindo_ic_mouse, "Mouse", game.isMouseMode() ? "On" : "Off", 176, v -> {
            boolean on = !game.isMouseMode();
            hideMenu();
            game.setMouseMode(on);
        });
        add(bar, R.drawable.lindo_ic_game_controller, "Controller",
                shortName(Prefs.controller(game)), 176, v -> controllerPicker(v));
        View back = add(bar, R.drawable.lindo_ic_play, "Return to stream", "", 232, v -> hideMenu());
        add(bar, R.drawable.lindo_ic_image, "Picture", game.getBitrateMbps() + " Mbps", 176, v -> picturePicker(v));
        add(bar, R.drawable.lindo_ic_command, "Shortcuts", "", 176, v -> shortcuts());
        add(bar, R.drawable.lindo_ic_sign_out, "Leave", "Keep game on", 176, v -> {
            hideMenu();
            game.disconnect();
        });
        View quit = add(bar, R.drawable.lindo_ic_power, "Quit game", "", 176, v ->
                ui.message(game, "Quit " + game.getAppName() + "?", "Anything unsaved will be lost.", "Quit",
                        () -> {
                            hideMenu();
                            game.quitNow();
                        }, "Cancel"));
        tint(quit, ui.danger, ui.danger);

        FrameLayout.LayoutParams bp = new FrameLayout.LayoutParams(-2, -2,
                Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
        bp.bottomMargin = ui.px(64);
        root.addView(bar, bp);

        dialog.setOnKeyListener((d, keyCode, event) -> padKey(dialog, keyCode, event));
        back.requestFocus();
        back.post(back::requestFocus);
        updateStats();
        return root;
    }

    private View add(LinearLayout bar, int icon, String label, String sub, int width, View.OnClickListener click) {
        LinearLayout item = ui.column();
        item.setGravity(Gravity.CENTER);
        int focusFill = ui.dark ? 0xFFF5F5F7 : ui.accent;
        item.setBackground(ui.shape(0, 18).focusFill(focusFill));
        item.setFocusable(true);
        item.setClickable(true);

        ImageView i = ui.icon(icon, 40, ui.text);
        item.addView(i);
        TextView l = ui.text(label, 23, 500, ui.text);
        l.setPadding(0, ui.px(14), 0, 0);
        item.addView(l, Ui.lp(-2, -2));
        TextView s = ui.text(sub.isEmpty() ? " " : sub, 20, 500, ui.text2);
        s.setPadding(0, ui.px(8), 0, 0);
        item.addView(s, Ui.lp(-2, -2));

        item.setTag(new int[]{ui.text, ui.text2});
        item.setOnFocusChangeListener((v, has) -> paint(v, has));
        item.setOnClickListener(click);
        LinearLayout.LayoutParams p = Ui.lp(ui.px(width), ui.px(144));
        p.leftMargin = bar.getChildCount() == 0 ? 0 : ui.px(8);
        bar.addView(item, p);
        return item;
    }

    private void paint(View v, boolean focused) {
        LinearLayout item = (LinearLayout) v;
        int[] colors = (int[]) item.getTag();
        int on = ui.dark ? 0xFF15171C : 0xFFFFFFFF;
        ((ImageView) item.getChildAt(0)).setImageTintList(android.content.res.ColorStateList.valueOf(focused ? on : colors[0]));
        TextView label = (TextView) item.getChildAt(1);
        label.setTextColor(focused ? on : colors[0]);
        label.setTypeface(ui.font(focused ? 600 : 500));
        ((TextView) item.getChildAt(2)).setTextColor(focused ? on : colors[1]);
    }

    private void tint(View v, int color, int sub) {
        v.setTag(new int[]{color, sub});
        paint(v, v.isFocused());
    }

    private static void setSub(View item, String text) {
        ((TextView) ((LinearLayout) item).getChildAt(2)).setText(text);
    }

    private static String shortName(String value) {
        return Prefs.CONTROLLER_AUTO.equals(value) ? "Automatic" : Prefs.controllerName(value);
    }

    private void updateStats() {
        if (fps == null) return;
        float[] s = game.getLiveStats();
        if (s == null) return;
        fps.setText(Math.round(s[0]) + " fps");
        delay.setText("Network " + Math.round(s[1]) + " ms · Decode " + Math.round(s[2]) + " ms");
        int format = game.getVideoFormat();
        codec.setText((format & MoonBridge.VIDEO_FORMAT_MASK_AV1) != 0 ? "AV1"
                : (format & MoonBridge.VIDEO_FORMAT_MASK_H265) != 0 ? "HEVC"
                : (format & MoonBridge.VIDEO_FORMAT_MASK_H264) != 0 ? "H.264" : "");
    }

    private void controllerPicker(View item) {
        ui.choose(game, "Controller the PC sees", Options.CONTROLLER_NAMES,
                Options.indexOf(Options.CONTROLLER_VALUES, Prefs.controller(game)), index -> {
                    String value = Options.CONTROLLER_VALUES[index];
                    Prefs.of(game).edit().putString(Prefs.CONTROLLER, value).apply();
                    game.setControllerType(value);
                    setSub(item, shortName(value));
                });
    }

    private void picturePicker(View item) {
        int pacing = Options.indexOf(Options.PACING_VALUES,
                Prefs.of(game).getString("frame_pacing", "balanced"));
        String[] rows = {"Bitrate  ·  " + game.getBitrateMbps() + " Mbps",
                "Frame pacing  ·  " + Options.PACING_NAMES[pacing]};
        ui.choose(game, "Picture", rows, -1, which -> {
            if (which == 0) {
                ui.choose(game, "Bitrate", Options.bitrateNames(),
                        Options.nearestBitrate(game.getBitrateMbps() * 1000),
                        n -> changeBitrate(item, Options.BITRATES_MBPS[n] * 1000));
            } else {
                ui.choose(game, "Frame pacing (restarts the stream)", Options.PACING_NAMES, pacing, n -> {
                    if (n == pacing) return;
                    Prefs.of(game).edit().putString("frame_pacing", Options.PACING_VALUES[n]).apply();
                    hideMenu();
                    game.restartStream();
                });
            }
        });
    }

    private void changeBitrate(View item, int kbps) {
        Prefs.of(game).edit().putInt("seekbar_bitrate_kbps", kbps).apply();
        new Thread(() -> {
            boolean live = false;
            try {
                game.getHttp().setStreamBitrate(kbps);
                live = true;
            } catch (Exception e) {
                LimeLog.warning("Live bitrate change failed: " + e.getMessage());
            }
            final boolean changed = live;
            game.runOnUiThread(() -> {
                if (game.isFinishing()) return;
                if (changed) {
                    game.setBitrateKbps(kbps);
                    setSub(item, (kbps / 1000) + " Mbps");
                    Nav.toast(game, "Bitrate is now " + (kbps / 1000) + " Mbps");
                } else {
                    // Older hosts can't change it live: reconnect with the new value
                    hideMenu();
                    game.restartStream();
                }
            });
        }).start();
    }

    private void shortcuts() {
        String[] names = {"Switch window  (Alt + Tab)", "Close window  (Alt + F4)", "Show desktop  (Win + D)",
                "Windows key", "Esc", "Xbox / PS button"};
        ui.choose(game, "PC shortcuts", names, -1, i -> {
            hideMenu();
            switch (i) {
                case 0:
                    game.sendKeys(new short[]{(short) KeyboardTranslator.VK_LMENU, (short) KeyboardTranslator.VK_TAB});
                    break;
                case 1:
                    game.sendKeys(new short[]{(short) KeyboardTranslator.VK_LMENU, (short) KeyboardTranslator.VK_F4});
                    break;
                case 2:
                    game.sendKeys(new short[]{(short) KeyboardTranslator.VK_LWIN, (short) KeyboardTranslator.VK_D});
                    break;
                case 3:
                    game.sendKeys(new short[]{(short) KeyboardTranslator.VK_LWIN});
                    break;
                case 4:
                    game.sendKeys(new short[]{(short) KeyboardTranslator.VK_ESCAPE});
                    break;
                default:
                    game.pressGuideButton();
                    break;
            }
        });
    }
}
