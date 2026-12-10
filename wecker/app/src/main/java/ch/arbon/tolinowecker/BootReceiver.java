package ch.arbon.tolinowecker;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;

/** Nach einem Neustart den nächsten Wecker wieder setzen. */
public class BootReceiver extends BroadcastReceiver {
    @Override
    public void onReceive(Context context, Intent intent) {
        Schedule.scheduleNext(context);
    }
}
