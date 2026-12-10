package ch.arbon.tolinowecker;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;

/**
 * Startbildschirm für den Kiosk-Betrieb: startet sofort KOReader (mit dem Dashboard).
 * Fehlt KOReader, öffnen sich die Einstellungen des Weckers.
 */
public class HomeActivity extends Activity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Schedule.scheduleNext(this);
        Intent launch = getPackageManager().getLaunchIntentForPackage(Schedule.KOREADER_PACKAGE);
        if (launch == null) launch = new Intent(this, MainActivity.class);
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED);
        try {
            startActivity(launch);
        } catch (Exception e) {
            startActivity(new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
        }
        finish();
    }
}
