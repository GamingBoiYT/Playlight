package com.limelight.lindo;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNull;

import com.limelight.shadows.ShadowMoonBridge;

import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 30, shadows = {ShadowMoonBridge.class})
public class UpdaterTest {
    private static JSONObject release() throws Exception {
        return new JSONObject("{\"tag_name\":\"v1.2.3\",\"assets\":["
                + "{\"name\":\"Playlight-android-armeabi-v7a.apk\",\"browser_download_url\":\"https://x/32\"},"
                + "{\"name\":\"Playlight-android-arm64-v8a.apk\",\"browser_download_url\":\"https://x/64\"}]}");
    }

    @Test
    public void versionNumbers() {
        assertEquals(10203, Updater.code("v1.2.3"));
        assertEquals(10000, Updater.code("1.0.0"));
        assertEquals(0, Updater.code("nonsense"));
    }

    @Test
    public void picksTheDownloadForThisProcessor() throws Exception {
        assertEquals("https://x/64", Updater.pick(release(), new String[]{"arm64-v8a", "armeabi-v7a"}, 10000).url);
        assertEquals("https://x/32", Updater.pick(release(), new String[]{"armeabi-v7a"}, 10000).url);
    }

    @Test
    public void nothingWhenAlreadyCurrentOrUnsupported() throws Exception {
        assertNull(Updater.pick(release(), new String[]{"arm64-v8a"}, 10203));
        assertNull(Updater.pick(release(), new String[]{"x86"}, 10000));
    }
}
