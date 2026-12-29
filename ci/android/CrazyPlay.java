package com.crazyrush.ads;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import androidx.annotation.NonNull;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;
import com.google.android.gms.auth.blockstore.Blockstore;
import com.google.android.gms.auth.blockstore.BlockstoreClient;
import com.google.android.gms.auth.blockstore.RetrieveBytesRequest;
import com.google.android.gms.auth.blockstore.RetrieveBytesResponse;
import com.google.android.gms.auth.blockstore.StoreBytesData;
import com.google.android.play.core.review.ReviewManager;
import com.google.android.play.core.review.ReviewManagerFactory;
import java.io.File;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONObject;

/**
 * Google Play services the game uses: gem packs (Billing), the recovery code that survives a reinstall (Block Store),
 * one daily reminder, the rating card, and the short video of the best moment.
 * Purchases are never trusted here: the signed receipt goes to the game server, which alone grants gems.
 */
public class CrazyPlay extends GodotPlugin {
	private static final String KEY = "crazyrush.save";
	private BillingClient bill;
	private final Map<String, ProductDetails> goods = new HashMap<>();
	private List<String> wanted = new ArrayList<>();

	public CrazyPlay(Godot godot) { super(godot); }

	@NonNull @Override
	public String getPluginName() { return "CrazyPlay"; }

	@NonNull @Override
	public Set<SignalInfo> getPluginSignals() {
		Set<SignalInfo> s = new HashSet<>();
		s.add(new SignalInfo("ev", String.class, String.class));
		return s;
	}

	private void ev(String kind, String data) { emitSignal("ev", kind, data == null ? "" : data); }

	// ------------------------------------------------------------------ gem packs
	@UsedByGodot
	public void shopOpen(final String[] ids) {
		final Activity act = getActivity();
		if (act == null) return;
		wanted = new ArrayList<>();
		Collections.addAll(wanted, ids);
		act.runOnUiThread(() -> {
			try {
				if (bill == null) {
					bill = BillingClient.newBuilder(act.getApplicationContext())
						.setListener((r, list) -> bought(r, list))
						.enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
						.enableAutoServiceReconnection()
						.build();
				}
				if (bill.isReady()) { askGoods(); return; }
				bill.startConnection(new BillingClientStateListener() {
					@Override public void onBillingSetupFinished(@NonNull BillingResult r) {
						if (r.getResponseCode() == BillingClient.BillingResponseCode.OK) askGoods();
						else ev("shop_off", String.valueOf(r.getResponseCode()));
					}
					@Override public void onBillingServiceDisconnected() { }
				});
			} catch (Throwable e) {
				ev("shop_off", e.toString());
			}
		});
	}

	private void askGoods() {
		List<QueryProductDetailsParams.Product> q = new ArrayList<>();
		for (String id : wanted) {
			q.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(BillingClient.ProductType.INAPP).build());
		}
		bill.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(q).build(), (r, res) -> {
			JSONObject out = new JSONObject();
			try {
				for (ProductDetails d : res.getProductDetailsList()) {
					goods.put(d.getProductId(), d);
					ProductDetails.OneTimePurchaseOfferDetails o = d.getOneTimePurchaseOfferDetails();
					if (o != null) out.put(d.getProductId(), o.getFormattedPrice());
				}
			} catch (Exception e) { /* shown as unavailable */ }
			ev("goods", out.toString());
		});
		shopRestore();
	}

	/** Purchases paid but not yet handed over (the game closed, the network failed, a cash payment completed). */
	@UsedByGodot
	public void shopRestore() {
		if (bill == null || !bill.isReady()) return;
		bill.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(BillingClient.ProductType.INAPP).build(), (r, list) -> {
			for (Purchase p : list) receipt(p, false);
		});
	}

	@UsedByGodot
	public void shopBuy(final String id, final String account) {
		final Activity act = getActivity();
		final ProductDetails d = goods.get(id);
		if (act == null || d == null || bill == null) { ev("buy_no", "none"); return; }
		act.runOnUiThread(() -> {
			try {
				BillingFlowParams.ProductDetailsParams.Builder pb = BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d);
				ProductDetails.OneTimePurchaseOfferDetails o = d.getOneTimePurchaseOfferDetails();
				if (o != null && o.getOfferToken() != null && !o.getOfferToken().isEmpty()) pb.setOfferToken(o.getOfferToken());
				BillingFlowParams.Builder fb = BillingFlowParams.newBuilder().setProductDetailsParamsList(Collections.singletonList(pb.build()));
				if (account != null && !account.isEmpty()) fb.setObfuscatedAccountId(account);
				BillingResult r = bill.launchBillingFlow(act, fb.build());
				if (r.getResponseCode() != BillingClient.BillingResponseCode.OK) ev("buy_no", String.valueOf(r.getResponseCode()));
			} catch (Throwable e) {
				ev("buy_no", e.toString());
			}
		});
	}

	private void bought(BillingResult r, List<Purchase> list) {
		int c = r.getResponseCode();
		if (c == BillingClient.BillingResponseCode.OK && list != null) {
			for (Purchase p : list) receipt(p, true);
		} else if (c == BillingClient.BillingResponseCode.ITEM_ALREADY_OWNED) {
			shopRestore();
			ev("buy_no", "owned");
		} else {
			ev("buy_no", c == BillingClient.BillingResponseCode.USER_CANCELED ? "cancel" : String.valueOf(c));
		}
	}

	private void receipt(Purchase p, boolean now) {
		if (p.getPurchaseState() == Purchase.PurchaseState.PENDING) {
			if (now) ev("buy_wait", "");
			return;
		}
		if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) return;
		try {
			JSONObject o = new JSONObject();
			o.put("json", p.getOriginalJson());
			o.put("sig", p.getSignature());
			o.put("token", p.getPurchaseToken());
			ev("receipt", o.toString());
		} catch (Exception e) { /* asked again at the next start */ }
	}

	/** After the server has granted the gems and the game has saved them. */
	@UsedByGodot
	public void shopDone(String token) {
		if (bill == null) return;
		bill.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(), (r, t) -> { });
	}

	// ------------------------------------------------------------------ recovery code
	@UsedByGodot
	public void keep(String text) {
		try {
			Blockstore.getClient(getActivity()).storeBytes(new StoreBytesData.Builder()
				.setBytes(text.getBytes(StandardCharsets.UTF_8)).setKey(KEY).setShouldBackupToCloud(true).build())
				.addOnSuccessListener(n -> ev("kept", "1"))
				.addOnFailureListener(e -> ev("kept", "0"));
		} catch (Throwable e) { ev("kept", "0"); }
	}

	@UsedByGodot
	public void recall() {
		try {
			Blockstore.getClient(getActivity()).retrieveBytes(new RetrieveBytesRequest.Builder().setKeys(Collections.singletonList(KEY)).build())
				.addOnSuccessListener(res -> {
					RetrieveBytesResponse.BlockstoreData d = res.getBlockstoreDataMap().get(KEY);
					ev("recall", d == null ? "" : new String(d.getBytes(), StandardCharsets.UTF_8));
				})
				.addOnFailureListener(e -> ev("recall", ""));
		} catch (Throwable e) { ev("recall", ""); }
	}

	// ------------------------------------------------------------------ one reminder a day
	/** Asks the screen for a refresh rate (0: the phone's own choice). */
	@UsedByGodot
	public void screenRate(float hz) {
		final Activity a = getActivity();
		if (a == null) return;
		a.runOnUiThread(() -> {
			android.view.WindowManager.LayoutParams p = a.getWindow().getAttributes();
			if (p.preferredRefreshRate == hz) return;
			p.preferredRefreshRate = hz;
			a.getWindow().setAttributes(p);
		});
	}

	private Object hint;      // PerformanceHintManager.Session
	private int hintTid = -1;

	/** Tells Android how long each frame of the race really takes, so it raises the clocks when 16.6 ms is missed. Called on the render thread. ns = 0 ends it. */
	@UsedByGodot
	public void frameWork(int us) {
		if (Build.VERSION.SDK_INT < 31) return;
		try {
			if (us <= 0) {
				if (hint != null) ((android.os.PerformanceHintManager.Session) hint).close();
				hint = null;
				hintTid = -1;
				return;
			}
			int tid = android.os.Process.myTid();
			if (hint == null && hintTid != tid) {
				hintTid = tid;
				Activity a = getActivity();
				android.os.PerformanceHintManager m = a == null ? null : a.getSystemService(android.os.PerformanceHintManager.class);
				if (m != null) hint = m.createHintSession(new int[] {tid}, 16_600_000L);
			}
			if (hint != null) ((android.os.PerformanceHintManager.Session) hint).reportActualWorkDuration(us * 1000L);
		} catch (Throwable e) {
			hint = null;
		}
	}

	@UsedByGodot
	public int ramMb() {
		android.app.ActivityManager.MemoryInfo m = new android.app.ActivityManager.MemoryInfo();
		Activity a = getActivity();
		if (a == null) return -1;
		((android.app.ActivityManager) a.getSystemService(Context.ACTIVITY_SERVICE)).getMemoryInfo(m);
		return (int) (m.totalMem >> 20);
	}

	/** 1 allowed, 0 not asked or refused. */
	@UsedByGodot
	public int bellState() {
		if (Build.VERSION.SDK_INT < 33) return 1;
		Activity a = getActivity();
		return a != null && a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED ? 1 : 0;
	}

	@UsedByGodot
	public void bellAsk() {
		Activity a = getActivity();
		if (a != null && Build.VERSION.SDK_INT >= 33) a.runOnUiThread(() -> a.requestPermissions(new String[] { Manifest.permission.POST_NOTIFICATIONS }, 7071));
	}

	/** lines: title, text, title, text... one pair for each of the next days without playing. */
	@UsedByGodot
	public void bellSet(String[] lines) {
		Activity a = getActivity();
		if (a != null) DailyReceiver.plan(a.getApplicationContext(), lines);
	}

	// ------------------------------------------------------------------ rating card (Google decides whether it appears)
	@UsedByGodot
	public void rate() {
		final Activity a = getActivity();
		if (a == null) return;
		try {
			final ReviewManager m = ReviewManagerFactory.create(a);
			m.requestReviewFlow().addOnSuccessListener(info -> m.launchReviewFlow(a, info));
		} catch (Throwable e) { /* no card */ }
	}

	// ------------------------------------------------------------------ who signed this copy
	@UsedByGodot
	public String signer() {
		try {
			Activity a = getActivity();
			PackageManager pm = a.getPackageManager();
			Signature[] s;
			if (Build.VERSION.SDK_INT >= 28) {
				PackageInfo p = pm.getPackageInfo(a.getPackageName(), PackageManager.GET_SIGNING_CERTIFICATES);
				s = p.signingInfo.hasMultipleSigners() ? p.signingInfo.getApkContentsSigners() : p.signingInfo.getSigningCertificateHistory();
			} else {
				s = pm.getPackageInfo(a.getPackageName(), PackageManager.GET_SIGNATURES).signatures;
			}
			byte[] h = MessageDigest.getInstance("SHA-256").digest(s[s.length - 1].toByteArray());
			StringBuilder b = new StringBuilder();
			for (byte x : h) b.append(String.format("%02x", x));
			return b.toString();
		} catch (Throwable e) {
			return "";
		}
	}

	// ------------------------------------------------------------------ video of the best moment
	private final Film film = new Film();

	@UsedByGodot
	public boolean filmStart(String path, int width, int height, int rate) { return film.start(path, width, height, rate); }

	@UsedByGodot
	public boolean filmFrame(byte[] rgb) { return film.frame(rgb); }

	@UsedByGodot
	public boolean filmEnd() { return film.end(); }

	/** Opens the share sheet with a file from the game's own folder. */
	@UsedByGodot
	public boolean shareFile(String path, String mime, String text) {
		final Activity a = getActivity();
		if (a == null) return false;
		try {
			Uri u = ShareProvider.getUriForFile(a, a.getPackageName() + ".share", new File(path));
			Intent it = new Intent(Intent.ACTION_SEND);
			it.setType(mime);
			it.putExtra(Intent.EXTRA_STREAM, u);
			it.putExtra(Intent.EXTRA_TEXT, text);
			it.setClipData(android.content.ClipData.newRawUri("", u));
			it.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
			Intent ch = Intent.createChooser(it, "Crazy Rush");
			ch.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
			a.runOnUiThread(() -> a.startActivity(ch));
			return true;
		} catch (Throwable e) {
			return false;
		}
	}
}
