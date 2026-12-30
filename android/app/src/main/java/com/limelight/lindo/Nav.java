package com.limelight.lindo;

import android.app.Activity;
import android.app.Service;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.ServiceConnection;
import android.os.IBinder;
import android.widget.Toast;

import com.limelight.LimeLog;
import com.limelight.binding.crypto.AndroidCryptoProvider;
import com.limelight.computers.ComputerManagerService;

import java.net.HttpURLConnection;
import java.net.URL;

/** Small shared helpers for the Lindo screens: the service connection and the PC link buttons. */
final class Nav {
    interface Ready {
        void on(ComputerManagerService.ComputerManagerBinder binder);
    }

    private Nav() {}

    static ServiceConnection bind(Activity activity, Ready ready) {
        ServiceConnection connection = new ServiceConnection() {
            @Override
            public void onServiceConnected(ComponentName name, IBinder service) {
                final ComputerManagerService.ComputerManagerBinder binder =
                        (ComputerManagerService.ComputerManagerBinder) service;
                new Thread(() -> {
                    binder.waitForReady();
                    activity.runOnUiThread(() -> {
                        if (!activity.isDestroyed()) {
                            ready.on(binder);
                        }
                    });
                    // Create the pairing key early so the first poll is not delayed
                    new AndroidCryptoProvider(activity).getClientCertificate();
                }).start();
            }

            @Override
            public void onServiceDisconnected(ComponentName name) {
            }
        };
        activity.bindService(new Intent(activity, ComputerManagerService.class), connection, Service.BIND_AUTO_CREATE);
        return connection;
    }

    static void toast(Context c, String message) {
        Toast.makeText(c, message, Toast.LENGTH_LONG).show();
    }

    /** Fetch one of the user's PC links (wake / switch user) in the background. */
    static void call(Activity activity, String url, String done) {
        if (url == null || url.trim().isEmpty()) {
            toast(activity, "This button has no link yet. Add one in Settings.");
            return;
        }
        new Thread(() -> {
            String message = done;
            HttpURLConnection connection = null;
            try {
                connection = (HttpURLConnection) new URL(url.trim()).openConnection();
                connection.setConnectTimeout(8000);
                connection.setReadTimeout(15000);
                int code = connection.getResponseCode();
                if (code >= 400) {
                    message = "The link answered with an error (" + code + ").";
                }
            } catch (Exception e) {
                LimeLog.warning("PC link failed: " + e.getMessage());
                message = url.contains("//100.")
                        ? "Couldn't reach the PC. Is Tailscale connected on this TV?"
                        : "Couldn't reach the link. Check the internet connection.";
            } finally {
                if (connection != null) {
                    connection.disconnect();
                }
            }
            final String result = message;
            activity.runOnUiThread(() -> toast(activity, result));
        }).start();
    }

    static void wake(Activity a) {
        call(a, Prefs.url(a, Prefs.WAKE_URL), "Wake signal sent. Give the PC about a minute.");
    }

    static void gameMode(Activity a) {
        if (missing(a, Prefs.GAME_URL)) return;
        Ui ui = Ui.from(a);
        ui.message(a, "Switch to Game Mode?",
                "This runs your Game Mode link. If it switches users on the PC, anything open there is closed.",
                "Switch", () -> call(a, Prefs.url(a, Prefs.GAME_URL), "Switching the PC to Game Mode…"), "Cancel");
    }

    private static boolean missing(Activity a, String key) {
        if (!Prefs.url(a, key).trim().isEmpty()) return false;
        toast(a, "This button has no link yet. Add one in Settings.");
        return true;
    }

    static void workMode(Activity a) {
        if (missing(a, Prefs.WORK_URL)) return;
        Ui ui = Ui.from(a);
        ui.message(a, "Switch to Work Mode?",
                "This runs your Work Mode link. If it switches users on the PC, anything open there is closed.",
                "Switch", () -> call(a, Prefs.url(a, Prefs.WORK_URL), "Switching the PC to Work Mode…"), "Cancel");
    }
}
