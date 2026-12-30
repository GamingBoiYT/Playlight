package com.limelight.lindo;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;

import android.app.Activity;
import android.os.Looper;
import android.view.KeyEvent;

import com.limelight.binding.input.ControllerHandler;
import com.limelight.nvstream.NvConnection;
import com.limelight.preferences.PreferenceConfiguration;
import com.limelight.shadows.ShadowMoonBridge;
import com.limelight.ui.GameGestures;

import org.junit.Test;
import org.junit.runner.RunWith;
import org.mockito.Mockito;
import org.robolectric.Robolectric;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.Shadows;
import org.robolectric.annotation.Config;

import java.time.Duration;

/** Holding Start + Select opens the menu; a quick tap does not. */
@RunWith(RobolectricTestRunner.class)
@Config(sdk = 30, shadows = {ShadowMoonBridge.class})
public class MenuComboTest {
    private final GameGestures gestures = Mockito.mock(GameGestures.class);
    private ControllerHandler handler;

    private void setUpHandler() {
        Activity activity = Robolectric.buildActivity(Activity.class).create().get();
        // Stand in for the Shield controller service, which does not exist here
        Shadows.shadowOf(activity.getApplication()).setComponentNameAndServiceForBindService(
                new android.content.ComponentName("test", "sce"), Mockito.mock(android.os.IBinder.class));
        handler = new ControllerHandler(activity, Mockito.mock(NvConnection.class), gestures,
                PreferenceConfiguration.readPreferences(activity));
    }

    private static KeyEvent key(int action, int code) {
        return new KeyEvent(1000, 1100, action, code, 0, 0, 0, 0); // device 0: the default pad
    }

    private static void wait(int ms) {
        Shadows.shadowOf(Looper.getMainLooper()).idleFor(Duration.ofMillis(ms));
    }

    @Test
    public void holdOpensMenu() {
        setUpHandler();
        handler.handleButtonDown(key(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_BUTTON_START));
        handler.handleButtonDown(key(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_BUTTON_SELECT));
        wait(800);
        verify(gestures, times(1)).showGameMenu(any());
    }

    @Test
    public void tapDoesNotOpenMenu() {
        setUpHandler();
        handler.handleButtonDown(key(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_BUTTON_SELECT));
        handler.handleButtonDown(key(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_BUTTON_START));
        wait(200);
        handler.handleButtonUp(key(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_BUTTON_START));
        wait(800);
        verify(gestures, never()).showGameMenu(any());
    }

    @Test
    public void startAloneDoesNotOpenMenu() {
        setUpHandler();
        handler.handleButtonDown(key(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_BUTTON_START));
        wait(3000);
        handler.handleButtonUp(key(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_BUTTON_START));
        wait(800);
        verify(gestures, never()).showGameMenu(any());
    }
}
