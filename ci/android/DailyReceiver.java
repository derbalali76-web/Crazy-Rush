package com.crazyrush.ads;

import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.Build;
import java.util.Calendar;

/**
 * One reminder a day at most, around six in the evening, made on the phone itself (nothing is sent from a server).
 * Every time the game is left, the plan starts again from tomorrow; it ends by itself after a few days without playing.
 */
public class DailyReceiver extends BroadcastReceiver {
	private static final String PREFS = "daily", CHANNEL = "daily";

	static void plan(Context c, String[] lines) {
		SharedPreferences.Editor e = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().clear();
		int n = lines == null ? 0 : lines.length / 2;
		for (int i = 0; i < n; i++) e.putString("t" + i, lines[i * 2]).putString("b" + i, lines[i * 2 + 1]);
		e.putInt("n", n).putInt("i", 0).apply();
		if (n > 0) alarm(c); else cancel(c);
	}

	private static PendingIntent pi(Context c) {
		return PendingIntent.getBroadcast(c, 1, new Intent(c, DailyReceiver.class), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
	}

	private static void cancel(Context c) {
		((AlarmManager) c.getSystemService(Context.ALARM_SERVICE)).cancel(pi(c));
	}

	private static void alarm(Context c) {
		Calendar k = Calendar.getInstance();
		k.add(Calendar.DAY_OF_YEAR, 1);
		k.set(Calendar.HOUR_OF_DAY, 18);
		k.set(Calendar.MINUTE, (int) (Math.random() * 40));
		((AlarmManager) c.getSystemService(Context.ALARM_SERVICE)).set(AlarmManager.RTC, k.getTimeInMillis(), pi(c));
	}

	@Override
	public void onReceive(Context c, Intent in) {
		SharedPreferences p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
		int i = p.getInt("i", 0), n = p.getInt("n", 0);
		if (i >= n) return;
		try {
			NotificationManager m = (NotificationManager) c.getSystemService(Context.NOTIFICATION_SERVICE);
			Notification.Builder b;
			if (Build.VERSION.SDK_INT >= 26) {
				m.createNotificationChannel(new NotificationChannel(CHANNEL, "Crazy Rush", NotificationManager.IMPORTANCE_DEFAULT));
				b = new Notification.Builder(c, CHANNEL);
			} else {
				b = new Notification.Builder(c);
			}
			Intent game = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
			b.setSmallIcon(c.getResources().getIdentifier("ic_daily", "drawable", c.getPackageName()))
				.setColor(0xFF1F63D8)
				.setContentTitle(p.getString("t" + i, ""))
				.setContentText(p.getString("b" + i, ""))
				.setAutoCancel(true)
				.setContentIntent(PendingIntent.getActivity(c, 2, game, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
			m.notify(1, b.build());
		} catch (Throwable e) { /* no permission: silent */ }
		p.edit().putInt("i", i + 1).apply();
		if (i + 1 < n) alarm(c);
	}
}
