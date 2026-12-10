package ch.arbon.tolinowecker;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;

/** Berechnet und setzt den nächsten Weckzeitpunkt. */
public final class Schedule {
    static final String PREFS = "wecker";
    static final String KEY_TIMES = "times";
    static final String KEY_ENABLED = "enabled";
    static final String DEFAULT_TIMES = "06:30, 12:00, 17:00";
    static final String KOREADER_PACKAGE = "org.koreader.launcher";

    private Schedule() {}

    static SharedPreferences prefs(Context c) {
        return c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
    }

    /** "06:30, 12:00" -> [[6,30],[12,0]]; ungültige Einträge werden ignoriert. */
    static List<int[]> parseTimes(String text) {
        List<int[]> out = new ArrayList<>();
        if (text == null) return out;
        for (String part : text.split("[,;\\s]+")) {
            String[] hm = part.trim().split("[:.]");
            if (hm.length != 2) continue;
            try {
                int h = Integer.parseInt(hm[0]);
                int m = Integer.parseInt(hm[1]);
                if (h >= 0 && h < 24 && m >= 0 && m < 60) out.add(new int[]{h, m});
            } catch (NumberFormatException ignored) {
            }
        }
        return out;
    }

    /** Nächster Zeitpunkt nach "now" (Millisekunden), oder -1. */
    static long nextAfter(List<int[]> times, long now) {
        long best = -1;
        for (int[] t : times) {
            Calendar c = Calendar.getInstance();
            c.setTimeInMillis(now);
            c.set(Calendar.HOUR_OF_DAY, t[0]);
            c.set(Calendar.MINUTE, t[1]);
            c.set(Calendar.SECOND, 0);
            c.set(Calendar.MILLISECOND, 0);
            if (c.getTimeInMillis() <= now + 5000) c.add(Calendar.DAY_OF_YEAR, 1);
            long ms = c.getTimeInMillis();
            if (best < 0 || ms < best) best = ms;
        }
        return best;
    }

    private static PendingIntent pending(Context c) {
        Intent i = new Intent(c, WakeReceiver.class);
        return PendingIntent.getBroadcast(c, 0, i, PendingIntent.FLAG_UPDATE_CURRENT);
    }

    /** Nächsten Wecker setzen (ersetzt einen bestehenden). Rückgabe: Zeitpunkt oder -1. */
    static long scheduleNext(Context c) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        PendingIntent pi = pending(c);
        am.cancel(pi);
        SharedPreferences p = prefs(c);
        if (!p.getBoolean(KEY_ENABLED, true)) return -1;
        long next = nextAfter(parseTimes(p.getString(KEY_TIMES, DEFAULT_TIMES)), System.currentTimeMillis());
        if (next < 0) return -1;
        setExact(am, next, pi);
        return next;
    }

    /** Einmaliger Test-Wecker in einigen Sekunden. */
    static void scheduleTest(Context c, long delayMs) {
        AlarmManager am = (AlarmManager) c.getSystemService(Context.ALARM_SERVICE);
        Intent i = new Intent(c, WakeReceiver.class).putExtra("test", true);
        PendingIntent pi = PendingIntent.getBroadcast(c, 1, i, PendingIntent.FLAG_UPDATE_CURRENT);
        setExact(am, System.currentTimeMillis() + delayMs, pi);
    }

    private static void setExact(AlarmManager am, long at, PendingIntent pi) {
        if (Build.VERSION.SDK_INT >= 23) {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi);
        } else if (Build.VERSION.SDK_INT >= 19) {
            am.setExact(AlarmManager.RTC_WAKEUP, at, pi);
        } else {
            am.set(AlarmManager.RTC_WAKEUP, at, pi);
        }
    }
}
