package com.crazyrush.ads;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;

import java.io.File;
import java.io.FileOutputStream;

/**
 * Opens crazyrush://room/12345 links: leaves the code in user://invite.txt, then brings the game to the front
 * exactly like its icon does. The engine cannot live in two activities, so the link never opens the game activity itself.
 */
public class InviteActivity extends Activity {
	@Override
	protected void onCreate(Bundle state) {
		super.onCreate(state);
		try {
			Uri u = getIntent().getData();
			String code = u == null ? null : u.getLastPathSegment();
			if (code != null && code.matches("[1-9][0-9]{4}")) {
				File tmp = new File(getFilesDir(), "invite.tmp");
				try (FileOutputStream o = new FileOutputStream(tmp)) {
					o.write((code + " " + System.currentTimeMillis() / 1000).getBytes("UTF-8"));
				}
				tmp.renameTo(new File(getFilesDir(), "invite.txt"));
			}
			Intent game = getPackageManager().getLaunchIntentForPackage(getPackageName());
			if (game != null) {
				startActivity(game);
			}
		} catch (Exception e) {
			// the game simply opens without joining
		}
		finish();
	}
}
