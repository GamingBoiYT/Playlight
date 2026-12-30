package com.limelight.lindo;

import android.app.Activity;
import android.app.PendingIntent;
import android.content.Intent;
import android.content.pm.PackageInstaller;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;

import com.limelight.LimeLog;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;

/** Keeps the app up to date from the project's GitHub releases. */
public final class Updater {
    static final String LATEST = "https://api.github.com/repos/GamingBoiYT/Playlight/releases/latest";
    private static boolean checkedThisLaunch;

    static final class Update {
        final String version;
        final String url;

        Update(String version, String url) {
            this.version = version;
            this.url = url;
        }
    }

    private Updater() {}

    /** "v1.2.3" becomes 10203; anything unreadable becomes 0. Matches the build's versionCode. */
    static int code(String version) {
        if (version == null) return 0;
        String[] parts = version.replaceFirst("^v", "").split("\\.");
        if (parts.length != 3) return 0;
        try {
            return Integer.parseInt(parts[0]) * 10000 + Integer.parseInt(parts[1]) * 100 + Integer.parseInt(parts[2]);
        } catch (NumberFormatException e) {
            return 0;
        }
    }

    /** The download for this device, or null when there is nothing newer. */
    static Update pick(JSONObject release, String[] abis, int installed) throws JSONException {
        String tag = release.getString("tag_name");
        if (code(tag) <= installed) return null;
        JSONArray assets = release.getJSONArray("assets");
        for (String abi : abis) {
            String wanted = "Playlight-android-" + abi + ".apk";
            for (int i = 0; i < assets.length(); i++) {
                JSONObject asset = assets.getJSONObject(i);
                if (wanted.equals(asset.getString("name"))) {
                    return new Update(tag.replaceFirst("^v", ""), asset.getString("browser_download_url"));
                }
            }
        }
        return null;
    }

    static String installedVersion(Activity a) {
        try {
            return a.getPackageManager().getPackageInfo(a.getPackageName(), 0).versionName;
        } catch (Exception e) {
            return "";
        }
    }

    /** Looks once per launch; when the person asks from Settings it always looks and always answers. */
    static void check(Activity a, boolean asked) {
        if (!asked && checkedThisLaunch) return;
        checkedThisLaunch = true;
        final int installed = code(installedVersion(a));
        new Thread(() -> {
            Update found = null;
            String problem = null;
            try {
                found = pick(new JSONObject(read(LATEST)), Build.SUPPORTED_ABIS, installed);
            } catch (Exception e) {
                LimeLog.warning("Update check: " + e.getMessage());
                problem = "Couldn't check for updates.";
            }
            final Update update = found;
            final String message = problem;
            a.runOnUiThread(() -> {
                if (a.isFinishing() || a.isDestroyed()) return;
                if (update != null) {
                    Ui.from(a).message(a, "Version " + update.version + " is ready",
                            "Playlight can install it now. The app closes while it updates.",
                            "Update now", () -> install(a, update), "Later");
                } else if (asked) {
                    Nav.toast(a, message != null ? message : "You have the newest version.");
                }
            });
        }).start();
    }

    private static HttpURLConnection open(String url) throws IOException {
        HttpURLConnection c = (HttpURLConnection) new URL(url).openConnection();
        c.setConnectTimeout(10000);
        c.setReadTimeout(30000);
        c.setRequestProperty("User-Agent", "Playlight");
        if (c.getResponseCode() != 200) {
            throw new IOException("Server answered " + c.getResponseCode());
        }
        return c;
    }

    private static String read(String url) throws IOException {
        HttpURLConnection c = open(url);
        try (InputStream in = c.getInputStream()) {
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] part = new byte[8192];
            int n;
            while ((n = in.read(part)) != -1) out.write(part, 0, n);
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        } finally {
            c.disconnect();
        }
    }

    private static void install(Activity a, Update update) {
        if (Build.VERSION.SDK_INT >= 26 && !a.getPackageManager().canRequestPackageInstalls()) {
            try {
                a.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                        Uri.parse("package:" + a.getPackageName())));
                Nav.toast(a, "Allow Playlight to install updates, then check again in Settings.");
            } catch (Exception e) {
                Nav.toast(a, "Turn on \"Install unknown apps\" for Playlight in the device settings.");
            }
            return;
        }
        Nav.toast(a, "Downloading the update…");
        new Thread(() -> {
            PackageInstaller installer = a.getPackageManager().getPackageInstaller();
            PackageInstaller.Session session = null;
            try {
                PackageInstaller.SessionParams params =
                        new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
                params.setAppPackageName(a.getPackageName());
                if (Build.VERSION.SDK_INT >= 31) {
                    // Android 12+ can then update without asking again
                    params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED);
                }
                int id = installer.createSession(params);
                session = installer.openSession(id);
                HttpURLConnection c = open(update.url);
                try (InputStream in = c.getInputStream();
                     OutputStream out = session.openWrite("playlight.apk", 0, -1)) {
                    byte[] part = new byte[65536];
                    int n;
                    while ((n = in.read(part)) != -1) out.write(part, 0, n);
                    session.fsync(out);
                } finally {
                    c.disconnect();
                }
                int flags = PendingIntent.FLAG_UPDATE_CURRENT
                        | (Build.VERSION.SDK_INT >= 31 ? PendingIntent.FLAG_MUTABLE : 0);
                Intent result = new Intent(a, UpdateReceiver.class);
                session.commit(PendingIntent.getBroadcast(a, id, result, flags).getIntentSender());
                session.close();
            } catch (Exception e) {
                LimeLog.warning("Update failed: " + e.getMessage());
                if (session != null) session.abandon();
                a.runOnUiThread(() -> Nav.toast(a, "The update couldn't be downloaded. Try again later."));
            }
        }).start();
    }
}
