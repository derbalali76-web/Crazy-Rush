package com.crazyrush.ads;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.graphics.Rect;
import android.media.Image;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaFormat;
import android.media.MediaMuxer;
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
import java.nio.ByteBuffer;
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
	private MediaCodec enc;
	private MediaMuxer mux;
	private int track = -1, w, h, fps, fed;
	private boolean muxing;
	private String filmPath;

	@UsedByGodot
	public boolean filmStart(String path, int width, int height, int rate) {
		filmStop();
		try {
			w = width; h = height; fps = rate; fed = 0; track = -1; muxing = false; filmPath = path;
			MediaFormat f = MediaFormat.createVideoFormat("video/avc", w, h);
			f.setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible);
			f.setInteger(MediaFormat.KEY_BIT_RATE, w * h * 6);
			f.setInteger(MediaFormat.KEY_FRAME_RATE, fps);
			f.setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1);
			enc = MediaCodec.createEncoderByType("video/avc");
			enc.configure(f, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE);
			enc.start();
			mux = new MediaMuxer(path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4);
			return true;
		} catch (Throwable e) {
			filmStop();
			return false;
		}
	}

	/** rgb: w * h * 3 bytes, top row first. */
	@UsedByGodot
	public boolean filmFrame(byte[] rgb) {
		if (enc == null || rgb.length < w * h * 3) return false;
		try {
			int i = -1;
			for (int n = 0; n < 100 && i < 0; n++) {
				i = enc.dequeueInputBuffer(10000);
				drain(false);
			}
			if (i < 0) return false;
			Image im = enc.getInputImage(i);
			if (im == null) return false;
			fill(im, rgb);
			enc.queueInputBuffer(i, 0, w * h * 3 / 2, fed * 1000000L / fps, 0);
			fed++;
			drain(false);
			return true;
		} catch (Throwable e) {
			return false;
		}
	}

	private void fill(Image im, byte[] rgb) {
		Image.Plane[] p = im.getPlanes();
		ByteBuffer y = p[0].getBuffer(), u = p[1].getBuffer(), v = p[2].getBuffer();
		int ys = p[0].getRowStride(), yp = p[0].getPixelStride();
		int us = p[1].getRowStride(), up = p[1].getPixelStride();
		int vs = p[2].getRowStride(), vp = p[2].getPixelStride();
		Rect c = im.getCropRect();
		int ox = c.left, oy = c.top;
		for (int r = 0; r < h; r++) {
			int q = r * w * 3;
			int yo = (r + oy) * ys + ox * yp;
			for (int x = 0; x < w; x++, q += 3) {
				int R = rgb[q] & 255, G = rgb[q + 1] & 255, B = rgb[q + 2] & 255;
				y.put(yo + x * yp, (byte) (((66 * R + 129 * G + 25 * B + 128) >> 8) + 16));
				if ((r & 1) == 0 && (x & 1) == 0) {
					int uo = ((r + oy) / 2) * us + (x + ox) / 2 * up;
					int vo = ((r + oy) / 2) * vs + (x + ox) / 2 * vp;
					u.put(uo, (byte) (((-38 * R - 74 * G + 112 * B + 128) >> 8) + 128));
					v.put(vo, (byte) (((112 * R - 94 * G - 18 * B + 128) >> 8) + 128));
				}
			}
		}
	}

	private void drain(boolean end) {
		MediaCodec.BufferInfo b = new MediaCodec.BufferInfo();
		for (int idle = 0; idle < (end ? 200 : 1); ) {
			int o = enc.dequeueOutputBuffer(b, end ? 10000 : 0);
			if (o == MediaCodec.INFO_TRY_AGAIN_LATER) { idle++; continue; }
			if (o == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
				track = mux.addTrack(enc.getOutputFormat());
				mux.start();
				muxing = true;
				continue;
			}
			if (o < 0) continue;
			ByteBuffer d = enc.getOutputBuffer(o);
			if ((b.flags & MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0) b.size = 0;
			if (b.size > 0 && muxing && d != null) {
				d.position(b.offset);
				d.limit(b.offset + b.size);
				mux.writeSampleData(track, d, b);
			}
			enc.releaseOutputBuffer(o, false);
			if ((b.flags & MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) return;
		}
	}

	@UsedByGodot
	public boolean filmEnd() {
		if (enc == null) return false;
		boolean ok = false;
		try {
			int i = -1;
			for (int n = 0; n < 100 && i < 0; n++) i = enc.dequeueInputBuffer(10000);
			enc.queueInputBuffer(i, 0, 0, fed * 1000000L / fps, MediaCodec.BUFFER_FLAG_END_OF_STREAM);
			drain(true);
			ok = muxing && fed > 0;
			if (muxing) mux.stop();
		} catch (Throwable e) { ok = false; }
		filmStop();
		return ok && new File(filmPath).length() > 1000;
	}

	private void filmStop() {
		try { if (enc != null) { enc.stop(); enc.release(); } } catch (Throwable e) { /* already gone */ }
		try { if (mux != null) mux.release(); } catch (Throwable e) { /* already gone */ }
		enc = null;
		mux = null;
	}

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
