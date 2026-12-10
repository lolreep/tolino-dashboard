package ch.arbon.tolinowecker;

import android.app.Activity;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** Einfache Einstellungsseite: Weckzeiten, an/aus, Test. */
public class MainActivity extends Activity {
    static final String TOLINO_PACKAGE = "de.telekom.epub";
    private TextView status;
    private EditText times;
    private CheckBox enabled;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        int pad = (int) (24 * getResources().getDisplayMetrics().density);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setPadding(pad, pad, pad, pad);

        TextView title = new TextView(this);
        title.setText("Tolino-Wecker");
        title.setTextSize(28);
        root.addView(title);

        TextView info = new TextView(this);
        info.setText("Weckt das Tolino zu diesen Zeiten, damit das Haus-Dashboard in KOReader "
                + "sich im Sparmodus aktualisiert. Zeiten mit Komma trennen.");
        info.setTextSize(16);
        info.setPadding(0, pad / 2, 0, pad / 2);
        root.addView(info);

        SharedPreferences p = Schedule.prefs(this);

        times = new EditText(this);
        times.setText(p.getString(Schedule.KEY_TIMES, Schedule.DEFAULT_TIMES));
        times.setTextSize(22);
        times.setSingleLine(true);
        root.addView(times, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        enabled = new CheckBox(this);
        enabled.setText("Wecker aktiv");
        enabled.setTextSize(20);
        enabled.setChecked(p.getBoolean(Schedule.KEY_ENABLED, true));
        root.addView(enabled);

        Button save = new Button(this);
        save.setText("Speichern");
        save.setTextSize(20);
        save.setOnClickListener(v -> save());
        root.addView(save);

        Button test = new Button(this);
        test.setText("Test: in 1 Minute wecken");
        test.setTextSize(20);
        test.setOnClickListener(v -> {
            Schedule.scheduleTest(this, 60_000);
            status.setText("Test-Wecker in 1 Minute gesetzt. Jetzt Ein-Taste drücken (Tolino schläft) und warten.");
        });
        root.addView(test);

        Button tolino = new Button(this);
        tolino.setText("Tolino-Leseapp öffnen");
        tolino.setTextSize(20);
        tolino.setOnClickListener(v -> {
            android.content.Intent i = getPackageManager().getLaunchIntentForPackage(TOLINO_PACKAGE);
            if (i != null) startActivity(i);
            else status.setText("Tolino-Leseapp nicht gefunden.");
        });
        root.addView(tolino);

        status = new TextView(this);
        status.setTextSize(18);
        status.setGravity(Gravity.START);
        status.setPadding(0, pad, 0, 0);
        root.addView(status);

        setContentView(root);
        showNext(Schedule.scheduleNext(this));
    }

    private void save() {
        String text = times.getText().toString();
        if (Schedule.parseTimes(text).isEmpty() && enabled.isChecked()) {
            status.setText("Keine gültige Zeit gefunden. Beispiel: 06:30, 12:00, 17:00");
            return;
        }
        Schedule.prefs(this).edit()
                .putString(Schedule.KEY_TIMES, text)
                .putBoolean(Schedule.KEY_ENABLED, enabled.isChecked())
                .apply();
        showNext(Schedule.scheduleNext(this));
    }

    private void showNext(long next) {
        if (next < 0) {
            status.setText("Wecker ist aus.");
        } else {
            String s = new SimpleDateFormat("EEEE, d. MMMM, HH:mm", Locale.GERMAN).format(new Date(next));
            status.setText("Nächstes Wecken: " + s);
        }
    }
}
