package ch.arbon.tolinowecker;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.PowerManager;
import android.util.Log;

/**
 * Wird vom Wecker aufgerufen: schaltet den Bildschirm ein und holt KOReader nach vorne.
 * KOReader bekommt dadurch ein "Resume", das Dashboard aktualisiert sich und legt das
 * neue Schlafbild ab. Nach WAKE_MS gibt die App den Bildschirm wieder frei, und das
 * Tolino schläft nach seiner eingestellten Zeit wieder ein.
 */
public class WakeReceiver extends BroadcastReceiver {
    static final String TAG = "TolinoWecker";
    static final long WAKE_MS = 120_000;

    @Override
    @SuppressWarnings("deprecation")
    public void onReceive(Context context, Intent intent) {
        Log.i(TAG, "Wecker ausgelöst");
        PowerManager pm = (PowerManager) context.getSystemService(Context.POWER_SERVICE);
        PowerManager.WakeLock wl = pm.newWakeLock(
                PowerManager.FULL_WAKE_LOCK
                        | PowerManager.ACQUIRE_CAUSES_WAKEUP
                        | PowerManager.ON_AFTER_RELEASE,
                "TolinoWecker:wake");
        // gibt sich nach WAKE_MS selbst frei
        wl.acquire(WAKE_MS);

        Intent launch = context.getPackageManager().getLaunchIntentForPackage(Schedule.KOREADER_PACKAGE);
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
            try {
                context.startActivity(launch);
            } catch (Exception e) {
                Log.w(TAG, "KOReader konnte nicht gestartet werden", e);
            }
        } else {
            Log.w(TAG, "KOReader ist nicht installiert");
        }

        if (!intent.getBooleanExtra("test", false)) {
            Schedule.scheduleNext(context);
        }
    }
}
