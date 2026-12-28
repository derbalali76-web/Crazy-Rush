package com.crazyrush.ads;

import android.graphics.Rect;
import android.media.Image;
import android.media.MediaCodec;
import android.media.MediaCodecInfo;
import android.media.MediaFormat;
import android.media.MediaMuxer;
import java.io.File;
import java.nio.ByteBuffer;

/** Writes frames to an MP4 with the phone's own encoder (no Godot here, so ci/android/filmtest can run it alone). */
final class Film {
	private MediaCodec enc;
	private MediaMuxer mux;
	private int track = -1, w, h, fps, fed;
	private boolean muxing;
	private String file;

	public boolean start(String path, int width, int height, int rate) {
		stop();
		try {
			w = width; h = height; fps = rate; fed = 0; track = -1; muxing = false; file = path;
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
			stop();
			return false;
		}
	}

	/** rgb: w * h * 3 bytes, top row first. */
	public boolean frame(byte[] rgb) {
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

	private void drain(boolean last) {
		MediaCodec.BufferInfo b = new MediaCodec.BufferInfo();
		for (int idle = 0; idle < (last ? 200 : 1); ) {
			int o = enc.dequeueOutputBuffer(b, last ? 10000 : 0);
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

	public boolean end() {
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
		stop();
		return ok && new File(file).length() > 1000;
	}

	private void stop() {
		try { if (enc != null) { enc.stop(); enc.release(); } } catch (Throwable e) { /* already gone */ }
		try { if (mux != null) mux.release(); } catch (Throwable e) { /* already gone */ }
		enc = null;
		mux = null;
	}
}
