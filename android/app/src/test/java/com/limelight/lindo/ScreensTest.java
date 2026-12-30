package com.limelight.lindo;

import android.app.Activity;
import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.os.Build;
import android.os.Looper;
import android.view.View;

import com.limelight.Game;
import com.limelight.nvstream.http.ComputerDetails;
import com.limelight.nvstream.http.NvApp;
import com.limelight.nvstream.http.PairingManager;
import com.limelight.preferences.GlPreferences;
import com.limelight.shadows.ShadowMoonBridge;

import org.junit.Before;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.Robolectric;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.RuntimeEnvironment;
import org.robolectric.Shadows;
import org.robolectric.annotation.Config;
import org.robolectric.annotation.GraphicsMode;
import org.robolectric.shadows.ShadowDialog;

import java.io.File;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.List;

/** Renders each screen to a picture so the design can be checked without a TV. */
@RunWith(RobolectricTestRunner.class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = 30, qualifiers = "w960dp-h540dp-land-xhdpi", shadows = {ShadowMoonBridge.class})
public class ScreensTest {
    @Before
    public void setUp() {
        GlPreferences gl = GlPreferences.readPreferences(RuntimeEnvironment.getApplication());
        gl.glRenderer = "test";
        gl.savedFingerprint = Build.FINGERPRINT;
        gl.writePreferences();
        // A TV is driven by a remote, so draw the focus highlight like it would show there
        androidx.test.platform.app.InstrumentationRegistry.getInstrumentation().setInTouchMode(false);
    }

    private static void idle() {
        Shadows.shadowOf(Looper.getMainLooper()).idleFor(java.time.Duration.ofSeconds(1));
    }

    private static void shot(View view, String name) throws Exception {
        idle();
        android.util.DisplayMetrics m = RuntimeEnvironment.getApplication().getResources().getDisplayMetrics();
        int w = m.widthPixels, h = m.heightPixels;
        view.measure(View.MeasureSpec.makeMeasureSpec(w, View.MeasureSpec.EXACTLY),
                View.MeasureSpec.makeMeasureSpec(h, View.MeasureSpec.EXACTLY));
        view.layout(0, 0, w, h);
        Bitmap b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        view.draw(new Canvas(b));
        File dir = new File("build/shots");
        dir.mkdirs();
        try (FileOutputStream out = new FileOutputStream(new File(dir, name + ".png"))) {
            b.compress(Bitmap.CompressFormat.PNG, 100, out);
        }
    }

    private static View root(Activity a) {
        return a.getWindow().getDecorView();
    }

    private static ComputerDetails pc(ComputerDetails.State state) {
        ComputerDetails d = new ComputerDetails();
        d.uuid = "1";
        d.name = "GAMING-PC";
        d.state = state;
        d.pairState = PairingManager.PairState.PAIRED;
        return d;
    }

    private static List<NvApp> apps() {
        List<NvApp> list = new ArrayList<>();
        list.add(new NvApp("Desktop", "a", 1, false));
        list.add(new NvApp("Xbox", "b", 2, false));
        list.add(new NvApp("Virtual Display", "c", 3, false));
        return list;
    }

    private void theme(String value) {
        Prefs.of(RuntimeEnvironment.getApplication()).edit().putString(Prefs.THEME, value).commit();
    }

    private void home(String theme, ComputerDetails.State state, String name) throws Exception {
        theme(theme);
        HomeActivity a = Robolectric.buildActivity(HomeActivity.class).create().start().resume().visible().get();
        Prefs.setLastApp(a, "1", "Xbox", 2);
        if (state != null) a.show(pc(state));
        shot(root(a), name);
    }

    @Test
    public void homeScreens() throws Exception {
        home("dark", ComputerDetails.State.ONLINE, "home-dark");
        home("light", ComputerDetails.State.ONLINE, "home-light");
        home("dark", ComputerDetails.State.OFFLINE, "home-offline");
        home("dark", null, "home-empty");
    }

    @Test
    public void computerScreen() throws Exception {
        theme("dark");
        ComputerActivity a = Robolectric.buildActivity(ComputerActivity.class,
                new android.content.Intent().putExtra("uuid", "1").putExtra("name", "GAMING-PC"))
                .create().start().resume().visible().get();
        a.showApps(apps(), 2);
        shot(root(a), "pc-dark");
    }

    @Test
    public void settingsScreen() throws Exception {
        theme("dark");
        SettingsActivity a = Robolectric.buildActivity(SettingsActivity.class)
                .create().start().resume().visible().get();
        shot(root(a), "settings-dark");
        theme("light");
        SettingsActivity b = Robolectric.buildActivity(SettingsActivity.class)
                .create().start().resume().visible().get();
        shot(root(b), "settings-light");
    }

    @Test
    public void inStream() throws Exception {
        for (String theme : new String[]{"dark", "light"}) {
            theme(theme);
            Game game = Robolectric.buildActivity(Game.class).get();
            java.lang.reflect.Field f = Game.class.getDeclaredField("prefConfig");
            f.setAccessible(true);
            f.set(game, com.limelight.preferences.PreferenceConfiguration.readPreferences(game));
            StreamMenu menu = new StreamMenu(game);
            menu.showMenu(null);
            idle();
            shot(ShadowDialog.getLatestDialog().getWindow().getDecorView(), "menu-" + theme);
            menu.hideMenu();
            new StreamKeyboard(game).show();
            idle();
            shot(ShadowDialog.getLatestDialog().getWindow().getDecorView(), "keys-" + theme);
        }
    }

    @Test
    @Config(qualifiers = "sw411dp-w914dp-h411dp-land-420dpi")
    public void phoneScreens() throws Exception {
        home("dark", ComputerDetails.State.ONLINE, "phone-home");
        theme("dark");
        ComputerActivity a = Robolectric.buildActivity(ComputerActivity.class,
                new android.content.Intent().putExtra("uuid", "1").putExtra("name", "GAMING-PC"))
                .create().start().resume().visible().get();
        a.showApps(apps(), 2);
        shot(root(a), "phone-pc");
        SettingsActivity settings = Robolectric.buildActivity(SettingsActivity.class)
                .create().start().resume().visible().get();
        shot(root(settings), "phone-settings");
        Game game = Robolectric.buildActivity(Game.class).get();
        java.lang.reflect.Field f = Game.class.getDeclaredField("prefConfig");
        f.setAccessible(true);
        f.set(game, com.limelight.preferences.PreferenceConfiguration.readPreferences(game));
        new StreamMenu(game).showMenu(null);
        idle();
        shot(ShadowDialog.getLatestDialog().getWindow().getDecorView(), "phone-menu");
    }
}
