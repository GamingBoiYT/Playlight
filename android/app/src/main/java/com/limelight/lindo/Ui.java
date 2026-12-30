package com.limelight.lindo;

import android.app.Activity;
import android.app.Dialog;
import android.content.Context;
import android.content.pm.PackageManager;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Typeface;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.GradientDrawable;
import android.text.TextUtils;
import android.util.DisplayMetrics;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.view.animation.DecelerateInterpolator;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import com.limelight.R;

import java.util.HashMap;

/**
 * The design system: colours, type, squircle surfaces and the small set of controls every screen uses.
 * All sizes are written for a 1920x1080 screen and scaled to whatever the TV reports.
 */
public final class Ui {
    public final Context context;
    public final boolean dark;
    public final float unit;
    public final boolean compact, touch;

    public final int bg, text, text2, card, edge, control, accent, onAccent, focus, ok, off, danger;
    private final int shadowNear, shadowFar;

    private static final HashMap<Integer, Typeface> FONTS = new HashMap<>();

    public Ui(Context context, String theme) {
        this(context, theme, 0);
    }

    /** @param widest the widest thing this screen must hold, in design units; 0 for no limit */
    private Ui(Context context, String theme, float widest) {
        this.context = context;
        boolean d;
        if ("light".equals(theme)) {
            d = false;
        } else if ("system".equals(theme)) {
            d = (context.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
                    != Configuration.UI_MODE_NIGHT_NO;
        } else {
            d = true;
        }
        dark = d;
        DisplayMetrics m = context.getResources().getDisplayMetrics();
        int wide = Math.max(m.widthPixels, m.heightPixels);
        int tall = Math.min(m.widthPixels, m.heightPixels);
        // Phones are small in the hand: draw everything larger there and tighten the spacing
        compact = context.getResources().getConfiguration().smallestScreenWidthDp < 600;
        touch = context.getPackageManager().hasSystemFeature(PackageManager.FEATURE_TOUCHSCREEN);
        float size = compact ? Math.min(wide / 1560f, tall / 860f) : Math.min(wide / 1920f, tall / 1080f);
        unit = widest > 0 ? Math.min(size, wide / widest) : size;

        bg = d ? 0xFF1C1C1E : 0xFFF5F5F7;
        text = d ? 0xFFF5F5F7 : 0xFF1D1D1F;
        text2 = d ? 0xFFAEAEB2 : 0xFF55555A;
        card = d ? 0xFF2A2A2C : 0xFFFFFFFF;
        edge = d ? 0x12FFFFFF : 0x0D000000;
        control = d ? 0xFF3A3A3C : 0xFFECECEE;
        accent = d ? 0xFFF5F5F7 : 0xFF3D5CB8;
        onAccent = d ? 0xFF1C1C1E : 0xFFFFFFFF;
        focus = accent;
        ok = d ? 0xFF4AD17A : 0xFF1F8A47;
        off = d ? 0xFF77777C : 0xFF9A9AA0;
        danger = d ? 0xFFFF7B74 : 0xFFC42B22;
        shadowNear = d ? 0x3D000000 : 0x0D000000;
        shadowFar = d ? 0x47000000 : 0x14000000;
    }

    public static Ui from(Context c) {
        return new Ui(c, Prefs.theme(c));
    }

    public static Ui fitting(Context c, float widest) {
        return new Ui(c, Prefs.theme(c), widest);
    }

    public int px(float design) {
        return Math.round(design * unit);
    }

    public Typeface font(int weight) {
        Typeface t = FONTS.get(weight);
        if (t == null) {
            t = Typeface.createFromAsset(context.getApplicationContext().getAssets(), "fonts/inter_" + weight + ".ttf");
            FONTS.put(weight, t);
        }
        return t;
    }

    // ---- surfaces ----

    public Squircle shape(int color, float radius) {
        return new Squircle(color, radius * unit);
    }

    public Squircle cardShape(float radius) {
        return shape(card, radius).edge(edge, Math.max(1, unit)).shadow(unit, shadowNear, shadowFar);
    }

    public Squircle controlShape(int color, float radius) {
        return shape(color, radius).ring(focus, 4 * unit, 4 * unit);
    }

    // ---- basic views ----

    public TextView text(CharSequence s, float size, int weight, int color) {
        TextView v = new TextView(context);
        v.setText(s);
        v.setTextSize(TypedValue.COMPLEX_UNIT_PX, size * unit);
        v.setTypeface(font(weight));
        v.setTextColor(color);
        v.setIncludeFontPadding(false);
        v.setSingleLine(true);
        v.setEllipsize(TextUtils.TruncateAt.END);
        return v;
    }

    public ImageView icon(int res, float size, int color) {
        ImageView v = new ImageView(context);
        v.setImageResource(res);
        v.setImageTintList(ColorStateList.valueOf(color));
        v.setScaleType(ImageView.ScaleType.FIT_CENTER);
        v.setLayoutParams(new LinearLayout.LayoutParams(px(size), px(size)));
        return v;
    }

    public LinearLayout row() {
        LinearLayout l = new LinearLayout(context);
        l.setOrientation(LinearLayout.HORIZONTAL);
        l.setGravity(Gravity.CENTER_VERTICAL);
        unclip(l);
        return l;
    }

    public LinearLayout column() {
        LinearLayout l = new LinearLayout(context);
        l.setOrientation(LinearLayout.VERTICAL);
        unclip(l);
        return l;
    }

    public FrameLayout frame() {
        FrameLayout f = new FrameLayout(context);
        unclip(f);
        return f;
    }

    public static void unclip(ViewGroup g) {
        g.setClipChildren(false);
        g.setClipToPadding(false);
    }

    public View space(float w, float h) {
        View v = new View(context);
        v.setLayoutParams(new LinearLayout.LayoutParams(px(w), px(h)));
        return v;
    }

    public View dot(int color, float size) {
        View v = new View(context);
        GradientDrawable d = new GradientDrawable();
        d.setShape(GradientDrawable.OVAL);
        d.setColor(color);
        v.setBackground(d);
        v.setLayoutParams(new LinearLayout.LayoutParams(px(size), px(size)));
        return v;
    }

    public static LinearLayout.LayoutParams lp(int w, int h) {
        return new LinearLayout.LayoutParams(w, h);
    }

    /** Gently grow a control while it has focus. */
    public static void lift(View v, final float scale) {
        v.setOnFocusChangeListener((view, has) -> view.animate()
                .scaleX(has ? scale : 1f).scaleY(has ? scale : 1f)
                .setDuration(180).setInterpolator(new DecelerateInterpolator()).start());
    }

    private void clickable(View v) {
        v.setFocusable(true);
        v.setClickable(true);
    }

    // ---- controls ----

    /** A button with an icon and a label. The label and icon can be changed with {@link #setButton}. */
    public LinearLayout button(int iconRes, String label, boolean primary, float height) {
        LinearLayout b = row();
        b.setGravity(Gravity.CENTER);
        int fg = primary ? onAccent : text;
        b.setBackground(controlShape(primary ? accent : control, 18));
        ImageView i = icon(iconRes == 0 ? R.drawable.lindo_ic_check : iconRes, 30, fg);
        b.addView(i);
        TextView t = text(label, 28, 600, fg);
        LinearLayout.LayoutParams tp = lp(-2, -2);
        tp.leftMargin = px(14);
        b.addView(t, tp);
        if (iconRes == 0) {
            i.setVisibility(View.GONE);
            tp.leftMargin = 0;
        }
        b.setPadding(px(28), 0, px(28), 0);
        b.setMinimumHeight(px(height));
        clickable(b);
        lift(b, 1.04f);
        return b;
    }

    public void setButton(LinearLayout b, int iconRes, String label) {
        ImageView i = (ImageView) b.getChildAt(0);
        TextView t = (TextView) b.getChildAt(1);
        i.setImageResource(iconRes);
        t.setText(label);
    }

    /** Square icon-only button used in toolbars. */
    public FrameLayout tool(int iconRes, String description, View.OnClickListener onClick) {
        FrameLayout f = frame();
        f.setBackground(controlShape(card, 18));
        ImageView i = icon(iconRes, 36, text);
        f.addView(i, new FrameLayout.LayoutParams(px(36), px(36), Gravity.CENTER));
        f.setContentDescription(description);
        clickable(f);
        lift(f, 1.06f);
        f.setOnClickListener(onClick);
        f.setLayoutParams(new LinearLayout.LayoutParams(px(72), px(72)));
        return f;
    }

    /** A full-width list row: label on the left, current value on the right. */
    public LinearLayout listRow(String label, String value) {
        LinearLayout r = row();
        r.setBackground(shape(0x00000000, 18).focusFill(control).ring(focus, 3 * unit, 0));
        r.setPadding(px(28), 0, px(28), 0);
        r.setMinimumHeight(px(84));
        TextView l = text(label, 28, 500, text);
        r.addView(l, new LinearLayout.LayoutParams(0, -2, 1));
        TextView v = text(value, 26, 500, text2);
        v.setMaxWidth(px(620));
        r.addView(v);
        clickable(r);
        return r;
    }

    public static void setRowValue(LinearLayout row, String value) {
        ((TextView) row.getChildAt(1)).setText(value);
    }

    // ---- panels (our own dialogs: remote and controller friendly, Back closes) ----

    public interface Pick {
        void on(int index);
    }

    public interface Typed {
        void on(String value);
    }

    public Dialog panel(Activity a, View content, float width, int scrim) {
        Dialog d = new Dialog(a, android.R.style.Theme_Translucent_NoTitleBar_Fullscreen);
        FrameLayout root = frame();
        root.setBackgroundColor(scrim);
        root.addView(content, new FrameLayout.LayoutParams(px(width), -2, Gravity.CENTER));
        d.setContentView(root);
        d.setOnKeyListener((dialog, keyCode, event) -> StreamMenu.padKey(d, keyCode, event));
        Window w = d.getWindow();
        if (w != null) {
            w.setBackgroundDrawable(new ColorDrawable(0));
            w.setLayout(-1, -1);
            w.addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN);
            w.getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION);
        }
        return d;
    }

    private LinearLayout sheet(String title) {
        LinearLayout c = column();
        c.setBackground(cardShape(28));
        c.setPadding(px(24), px(36), px(24), px(24));
        TextView t = text(title, 36, 600, text);
        t.setSingleLine(false);
        t.setPadding(px(28), 0, px(28), px(20));
        c.addView(t);
        return c;
    }

    private int scrim() {
        return dark ? 0x99000000 : 0x66000000;
    }

    public Dialog choose(Activity a, String title, String[] labels, int selected, Pick pick) {
        LinearLayout sheet = sheet(title);
        LinearLayout list = column();
        list.setPadding(px(4), px(4), px(4), px(4));
        ScrollView scroll = new ScrollView(context);
        scroll.addView(list);
        LinearLayout.LayoutParams sp = lp(-1, -2);
        if (labels.length > 7) sp.height = px(620);
        sheet.addView(scroll, sp);
        Dialog d = panel(a, sheet, 760, scrim());
        View first = null;
        for (int i = 0; i < labels.length; i++) {
            LinearLayout r = listRow(labels[i], "");
            if (i == selected) {
                ImageView check = icon(R.drawable.lindo_ic_check, 32, text);
                r.addView(check);
            }
            final int index = i;
            r.setOnClickListener(v -> {
                d.dismiss();
                pick.on(index);
            });
            list.addView(r, lp(-1, -2));
            if (i == Math.max(0, selected)) first = r;
        }
        d.show();
        if (first != null) first.requestFocus();
        return d;
    }

    public Dialog message(Activity a, String title, String body, String primary, Runnable onPrimary, String secondary) {
        LinearLayout sheet = sheet(title);
        TextView b = text(body, 26, 400, text2);
        b.setSingleLine(false);
        b.setLineSpacing(px(8), 1f);
        b.setPadding(px(28), 0, px(28), px(32));
        sheet.addView(b);
        LinearLayout buttons = row();
        buttons.setPadding(px(8), 0, px(8), px(8));
        Dialog d = panel(a, sheet, 860, scrim());
        LinearLayout second = null;
        if (secondary != null) {
            second = button(0, secondary, false, 80);
            second.setOnClickListener(v -> d.cancel());
            buttons.addView(second, new LinearLayout.LayoutParams(0, -2, 1));
            buttons.addView(space(24, 1));
        }
        LinearLayout ok = button(0, primary, true, 80);
        ok.setOnClickListener(v -> {
            d.dismiss();
            if (onPrimary != null) onPrimary.run();
        });
        buttons.addView(ok, new LinearLayout.LayoutParams(0, -2, 1));
        sheet.addView(buttons, lp(-1, -2));
        d.show();
        (second != null ? second : ok).requestFocus();
        return d;
    }

    public Dialog input(Activity a, String title, String value, String hint, int inputType, Typed done) {
        LinearLayout sheet = sheet(title);
        EditText e = new EditText(context);
        e.setText(value);
        e.setHint(hint);
        e.setTextSize(TypedValue.COMPLEX_UNIT_PX, 28 * unit);
        e.setTypeface(font(400));
        e.setTextColor(text);
        e.setHintTextColor(text2);
        e.setSingleLine(true);
        e.setInputType(inputType);
        e.setBackground(controlShape(control, 18));
        e.setPadding(px(28), 0, px(28), 0);
        LinearLayout.LayoutParams ep = lp(-1, px(88));
        ep.setMargins(px(8), 0, px(8), px(28));
        sheet.addView(e, ep);
        Dialog d = panel(a, sheet, 1100, scrim());
        LinearLayout buttons = row();
        buttons.setPadding(px(8), 0, px(8), px(8));
        LinearLayout cancel = button(0, "Cancel", false, 80);
        cancel.setOnClickListener(v -> d.dismiss());
        LinearLayout save = button(0, "Save", true, 80);
        save.setOnClickListener(v -> {
            d.dismiss();
            done.on(e.getText().toString().trim());
        });
        buttons.addView(cancel, new LinearLayout.LayoutParams(0, -2, 1));
        buttons.addView(space(24, 1));
        buttons.addView(save, new LinearLayout.LayoutParams(0, -2, 1));
        sheet.addView(buttons, lp(-1, -2));
        Window w = d.getWindow();
        if (w != null) w.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_PAN);
        d.show();
        e.requestFocus();
        e.setSelection(e.getText().length());
        return d;
    }
}
