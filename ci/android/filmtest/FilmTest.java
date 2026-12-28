package com.crazyrush.ads;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
import java.io.File;

/** Emulator check of Film: a red square crossing a blue sky over green ground. */
public class FilmTest extends Activity {
	@Override
	protected void onCreate(Bundle b) {
		super.onCreate(b);
		new Thread(() -> {
			int w = 1056, h = 480;
			Film f = new Film();
			String p = new File(getFilesDir(), "t.mp4").getPath();
			boolean ok = f.start(p, w, h, 24);
			long t0 = System.currentTimeMillis();
			byte[] a = new byte[w * h * 3];
			for (int n = 0; n < 72; n++) {
				for (int y = 0, q = 0; y < h; y++) for (int x = 0; x < w; x++, q += 3) {
					boolean s = x > n * 12 && x < n * 12 + 120 && y > 180 && y < 300;
					a[q] = (byte) (s ? 230 : 30);
					a[q + 1] = (byte) (s ? 30 : y < 240 ? 90 : 190);
					a[q + 2] = (byte) (s ? 30 : y < 240 ? 230 : 40);
				}
				ok = ok && f.frame(a);
			}
			ok = f.end() && ok;
			Log.i("FilmTest", "RESULT ok=" + ok + " ms=" + (System.currentTimeMillis() - t0) + " bytes=" + new File(p).length());
		}).start();
	}
}
