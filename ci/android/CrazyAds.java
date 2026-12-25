package com.crazyrush.ads;

import android.app.Activity;
import androidx.annotation.NonNull;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import java.util.HashSet;
import java.util.Set;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

/** Rewarded ads only. Family-safe: G-rated, child-directed, no personalisation. */
public class CrazyAds extends GodotPlugin {
	private RewardedAd ad;
	private boolean loading = false;
	private boolean started = false;

	public CrazyAds(Godot godot) { super(godot); }

	@NonNull @Override
	public String getPluginName() { return "CrazyAds"; }

	@NonNull @Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> s = new HashSet<>();
		s.add(new SignalInfo("loaded"));
		s.add(new SignalInfo("failed", Integer.class));
		s.add(new SignalInfo("earned"));
		s.add(new SignalInfo("dismissed"));
		return s;
	}

	@UsedByGodot
	public boolean isReady() { return ad != null; }

	@UsedByGodot
	public void load(final String unit) {
		final Activity act = getActivity();
		if (act == null) { emitSignal("failed", -1); return; }
		act.runOnUiThread(() -> {
			if (ad != null) { emitSignal("loaded"); return; }
			if (loading) return;
			loading = true;
			if (!started) {
				started = true;
				MobileAds.setRequestConfiguration(new RequestConfiguration.Builder()
					.setTagForChildDirectedTreatment(RequestConfiguration.TAG_FOR_CHILD_DIRECTED_TREATMENT_TRUE)
					.setMaxAdContentRating(RequestConfiguration.MAX_AD_CONTENT_RATING_G)
					.build());
				new Thread(() -> MobileAds.initialize(act, st -> act.runOnUiThread(() -> request(act, unit)))).start();
			} else {
				request(act, unit);
			}
		});
	}

	private void request(Activity act, String unit) {
		RewardedAd.load(act, unit, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
			@Override public void onAdLoaded(@NonNull RewardedAd a) {
				loading = false;
				ad = a;
				a.setFullScreenContentCallback(new FullScreenContentCallback() {
					@Override public void onAdDismissedFullScreenContent() { ad = null; emitSignal("dismissed"); }
					@Override public void onAdFailedToShowFullScreenContent(@NonNull AdError e) { ad = null; emitSignal("failed", e.getCode()); }
				});
				emitSignal("loaded");
			}
			@Override public void onAdFailedToLoad(@NonNull LoadAdError e) {
				loading = false;
				ad = null;
				emitSignal("failed", e.getCode());
			}
		});
	}

	@UsedByGodot
	public void show() {
		final Activity act = getActivity();
		if (act == null) { emitSignal("failed", -1); return; }
		act.runOnUiThread(() -> {
			if (ad == null) { emitSignal("failed", -2); return; }
			ad.show(act, r -> emitSignal("earned"));
		});
	}
}
