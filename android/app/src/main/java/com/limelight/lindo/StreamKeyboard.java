package com.limelight.lindo;

import android.app.Dialog;
import android.content.res.ColorStateList;
import android.view.Gravity;
import android.view.KeyEvent;
import android.view.View;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.limelight.Game;
import com.limelight.R;
import com.limelight.binding.input.KeyboardTranslator;

import java.util.ArrayList;
import java.util.List;

/**
 * On-screen keyboard that types on the PC. Shift, Ctrl, Alt and Win stay armed for the next key.
 * Controller: A types, X deletes, Y is space, B closes.
 */
public class StreamKeyboard {
    private static final int SHIFT = 0, CTRL = 1, ALT = 2, WIN = 3;
    private static final String[] ROW_NUMBERS = {"1!", "2@", "3#", "4$", "5%", "6^", "7&", "8*", "9(", "0)"};
    private static final String[] ROW_TOP = {"qQ", "wW", "eE", "rR", "tT", "yY", "uU", "iI", "oO", "pP", "-_", "=+"};
    private static final String[] ROW_HOME = {"aA", "sS", "dD", "fF", "gG", "hH", "jJ", "kK", "lL", ";:", "'\""};
    private static final String[] ROW_BOTTOM = {"zZ", "xX", "cC", "vV", "bB", "nN", "mM", ",<", ".>", "/?"};

    private final Game game;
    private Ui ui;
    private Dialog dialog;
    private final boolean[] armed = new boolean[4];
    private final View[] modifierKeys = new View[4];
    private final List<TextView> letters = new ArrayList<>();
    private final List<String> pairs = new ArrayList<>();

    public StreamKeyboard(Game game) {
        this.game = game;
    }

    public void show() {
        ui = Ui.fitting(game, 1660);
        dialog = new Dialog(game, android.R.style.Theme_Translucent_NoTitleBar_Fullscreen);
        dialog.setContentView(build());
        StreamMenu.prepare(dialog);
        dialog.setOnKeyListener((d, keyCode, event) -> {
            if (keyCode == KeyEvent.KEYCODE_BUTTON_X || keyCode == KeyEvent.KEYCODE_BUTTON_Y) {
                if (event.getAction() == KeyEvent.ACTION_DOWN) {
                    special((short) (keyCode == KeyEvent.KEYCODE_BUTTON_X
                            ? KeyboardTranslator.VK_BACK_SPACE : KeyboardTranslator.VK_SPACE));
                }
                return true;
            }
            return StreamMenu.padKey(dialog, keyCode, event);
        });
        dialog.show();
    }

    private View build() {
        FrameLayout root = ui.frame();
        LinearLayout board = ui.column();
        board.setBackground(ui.cardShape(28));
        board.setPadding(ui.px(20), ui.px(20), ui.px(20), ui.px(20));

        LinearLayout r1 = line(board);
        word(r1, "Esc", 1.4f, v -> special((short) KeyboardTranslator.VK_ESCAPE));
        for (String p : ROW_NUMBERS) letter(r1, p);
        word(r1, "⌫", 1.8f, v -> special((short) KeyboardTranslator.VK_BACK_SPACE));

        LinearLayout r2 = line(board);
        word(r2, "Tab", 1.4f, v -> special((short) KeyboardTranslator.VK_TAB));
        View first = null;
        for (String p : ROW_TOP) {
            View key = letter(r2, p);
            if (first == null) first = key;
        }

        LinearLayout r3 = line(board);
        word(r3, "Del", 1.7f, v -> special((short) 46));
        for (String p : ROW_HOME) letter(r3, p);
        word(r3, "Enter", 2.3f, v -> special((short) KeyboardTranslator.VK_RETURN));

        LinearLayout r4 = line(board);
        modifierKeys[SHIFT] = word(r4, "Shift", 2.4f, v -> arm(SHIFT));
        for (String p : ROW_BOTTOM) letter(r4, p);
        word(r4, "↑", 1f, v -> special((short) KeyboardTranslator.VK_UP));

        LinearLayout r5 = line(board);
        modifierKeys[CTRL] = word(r5, "Ctrl", 1.4f, v -> arm(CTRL));
        modifierKeys[WIN] = word(r5, "Win", 1.4f, v -> {
            if (armed[WIN]) {
                armed[WIN] = false;
                paint();
                game.sendKeys(new short[]{(short) KeyboardTranslator.VK_LWIN});
            } else {
                arm(WIN);
            }
        });
        modifierKeys[ALT] = word(r5, "Alt", 1.4f, v -> arm(ALT));
        word(r5, "Space", 5.6f, v -> special((short) KeyboardTranslator.VK_SPACE));
        word(r5, "Close", 1.4f, v -> dialog.dismiss());
        word(r5, "←", 1f, v -> special((short) KeyboardTranslator.VK_LEFT));
        word(r5, "↓", 1f, v -> special((short) KeyboardTranslator.VK_DOWN));
        word(r5, "→", 1f, v -> special((short) KeyboardTranslator.VK_RIGHT));

        FrameLayout.LayoutParams p = new FrameLayout.LayoutParams(ui.px(1600), -2,
                Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
        p.bottomMargin = ui.px(48);
        root.addView(board, p);
        if (first != null) {
            first.requestFocus();
            first.post(first::requestFocus);
        }
        return root;
    }

    private LinearLayout line(LinearLayout board) {
        LinearLayout row = ui.row();
        LinearLayout.LayoutParams p = Ui.lp(-1, ui.px(84));
        p.topMargin = board.getChildCount() == 0 ? 0 : ui.px(10);
        board.addView(row, p);
        return row;
    }

    private TextView key(LinearLayout row, String label, float weight, View.OnClickListener click) {
        TextView k = ui.text(label, label.length() > 1 ? 24 : 32, 500, ui.text);
        k.setGravity(Gravity.CENTER);
        int focusFill = ui.dark ? 0xFFF5F5F7 : ui.accent;
        int focusText = ui.dark ? 0xFF15171C : 0xFFFFFFFF;
        k.setBackground(ui.shape(ui.control, 14).focusFill(focusFill));
        k.setTextColor(new ColorStateList(new int[][]{{android.R.attr.state_focused}, {}},
                new int[]{focusText, ui.text}));
        k.setFocusable(true);
        k.setClickable(true);
        k.setOnClickListener(click);
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(0, -1, weight);
        p.leftMargin = row.getChildCount() == 0 ? 0 : ui.px(10);
        row.addView(k, p);
        return k;
    }

    private View word(LinearLayout row, String label, float weight, View.OnClickListener click) {
        return key(row, label, weight, click);
    }

    private View letter(LinearLayout row, String pair) {
        TextView k = key(row, pair.substring(0, 1), 1f, v -> type(pair));
        letters.add(k);
        pairs.add(pair);
        return k;
    }

    private void arm(int which) {
        armed[which] = !armed[which];
        paint();
    }

    private void paint() {
        for (int i = 0; i < modifierKeys.length; i++) {
            TextView k = (TextView) modifierKeys[i];
            int focusFill = ui.dark ? 0xFFF5F5F7 : ui.accent;
            Squircle background = ui.shape(armed[i] ? ui.text2 : ui.control, 14).focusFill(focusFill);
            k.setBackground(background);
        }
        for (int i = 0; i < letters.size(); i++) {
            letters.get(i).setText(pairs.get(i).substring(armed[SHIFT] ? 1 : 0, armed[SHIFT] ? 2 : 1));
        }
    }

    private void disarm() {
        for (int i = 0; i < armed.length; i++) armed[i] = false;
        paint();
    }

    private static short virtualKey(char plain) {
        if (plain >= 'a' && plain <= 'z') return (short) Character.toUpperCase(plain);
        if (plain >= '0' && plain <= '9') return (short) plain;
        switch (plain) {
            case '-': return (short) 189;
            case '=': return (short) 187;
            case ';': return (short) 186;
            case '\'': return (short) 222;
            case ',': return (short) 188;
            case '.': return (short) 190;
            case '/': return (short) 191;
            default: return 0;
        }
    }

    private void type(String pair) {
        if (armed[CTRL] || armed[ALT] || armed[WIN]) {
            special(virtualKey(pair.charAt(0)));
        } else {
            game.sendText(pair.substring(armed[SHIFT] ? 1 : 0, armed[SHIFT] ? 2 : 1));
            if (armed[SHIFT]) disarm();
        }
    }

    private void special(short key) {
        if (key == 0) return;
        List<Short> keys = new ArrayList<>();
        if (armed[CTRL]) keys.add((short) KeyboardTranslator.VK_LCONTROL);
        if (armed[ALT]) keys.add((short) KeyboardTranslator.VK_LMENU);
        if (armed[WIN]) keys.add((short) KeyboardTranslator.VK_LWIN);
        if (armed[SHIFT]) keys.add((short) KeyboardTranslator.VK_LSHIFT);
        keys.add(key);
        short[] out = new short[keys.size()];
        for (int i = 0; i < out.length; i++) out[i] = keys.get(i);
        game.sendKeys(out);
        disarm();
    }
}
