package com.sronefa.browser;

import android.app.Activity;
import android.app.Presentation;
import android.content.Context;
import android.content.pm.PackageInfo;
import android.graphics.Bitmap;
import android.graphics.Color;
import android.graphics.SurfaceTexture;
import android.hardware.display.DisplayManager;
import android.hardware.display.VirtualDisplay;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
import android.view.Display;
import android.view.InputDevice;
import android.view.KeyCharacterMap;
import android.view.KeyEvent;
import android.view.MotionEvent;
import android.view.Surface;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.webkit.JsPromptResult;
import android.webkit.JsResult;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebChromeClient;
import android.webkit.WebResourceError;
import android.webkit.WebResourceRequest;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.FrameLayout;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.concurrent.atomic.AtomicInteger;

/**
 * One web page, drawn by Android's own WebView onto a display that nobody sees, which ends in
 * a texture of the game. The game draws and calls from its render thread; the page lives on
 * the UI thread. Pages get no access to files, camera, microphone or place.
 */
public class HouseBrowser extends GodotPlugin {
	private static final String TAG = "HouseBrowser";
	private static final long LOOK_EVERY = 200;  // ms between two looks at what the page is doing

	private final Handler ui = new Handler(Looper.getMainLooper());

	// The render thread's.
	private SurfaceTexture texture;
	private final AtomicInteger fresh = new AtomicInteger();  // pictures waiting
	private final float[] matrix = new float[16];

	// The UI thread's.
	private Surface surface;
	private VirtualDisplay display;
	private Presentation window;
	private FrameLayout frame;
	private Page page;
	private View film;  // a video that fills the screen
	private WebChromeClient.CustomViewCallback filmDone;
	private long downSince;

	// Written on the UI thread, read by the game.
	private volatile boolean open;
	private volatile String address = "";
	private volatile String title = "";
	private volatile String trouble = "";
	private volatile int progress;
	private volatile boolean writable;
	private volatile boolean canBack;

	public HouseBrowser(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "HouseBrowser";
	}

	/** Which engine draws the pages, or nothing if this device has none. */
	@UsedByGodot
	public String engine() {
		try {
			PackageInfo info = WebView.getCurrentWebViewPackage();
			return info == null ? "" : info.packageName + " " + info.versionName;
		} catch (Throwable e) {
			Log.e(TAG, "engine", e);
			return "";
		}
	}

	/** Call it from the render thread, with the name of an external texture. */
	@UsedByGodot
	public void open(int name, int width, int height, int dpi, String url) {
		close();
		trouble = "";
		title = "";
		address = url;
		progress = 0;
		open = true;
		final SurfaceTexture target = new SurfaceTexture(name);
		target.setDefaultBufferSize(width, height);
		target.setOnFrameAvailableListener(t -> fresh.incrementAndGet(), ui);
		texture = target;
		ui.post(() -> {
			try {
				build(target, width, height, dpi);
				page.loadUrl(url);
				look();
			} catch (Throwable e) {
				Log.e(TAG, "open", e);
				trouble = "It does not start: " + e.getMessage();
				open = false;
				tearDown();
			}
		});
	}

	@UsedByGodot
	public void close() {
		open = false;
		writable = false;
		canBack = false;
		final SurfaceTexture old = texture;
		texture = null;
		fresh.set(0);
		if (old != null) {
			// Only once nothing draws into it any more.
			old.setOnFrameAvailableListener(null);
			ui.post(() -> {
				tearDown();
				old.release();
			});
		}
	}

	/**
	 * Takes the newest picture, on the render thread. Gives how to read the texture: scale x
	 * and y, then shift x and y. Nothing if there is no new picture.
	 */
	@UsedByGodot
	public float[] update() {
		int waiting = fresh.getAndSet(0);
		if (texture == null || waiting == 0) {
			return new float[0];
		}
		try {
			// Each call takes one picture. A page that then stands still would stay behind for good.
			for (int i = 0; i < waiting; i++) {
				texture.updateTexImage();
			}
			texture.getTransformMatrix(matrix);
			return new float[] { matrix[0], matrix[5], matrix[12], matrix[13] };
		} catch (RuntimeException e) {
			Log.e(TAG, "update", e);
			trouble = "No picture: " + e.getMessage();
			return new float[0];
		}
	}

	@UsedByGodot
	public boolean is_open() {
		return open;
	}

	@UsedByGodot
	public String address() {
		return address;
	}

	@UsedByGodot
	public String title() {
		return title;
	}

	@UsedByGodot
	public String trouble() {
		return trouble;
	}

	@UsedByGodot
	public int progress() {
		return progress;
	}

	/** Something on the page waits for text. */
	@UsedByGodot
	public boolean writable() {
		return writable;
	}

	@UsedByGodot
	public boolean can_back() {
		return canBack;
	}

	@UsedByGodot
	public void go(String url) {
		withPage(() -> {
			trouble = "";
			page.loadUrl(url);
		});
	}

	@UsedByGodot
	public void back() {
		withPage(() -> {
			if (film != null) {
				endFilm();
			} else if (page.canGoBack()) {
				trouble = "";
				page.goBack();
			}
		});
	}

	@UsedByGodot
	public void reload() {
		withPage(() -> {
			trouble = "";
			page.reload();
		});
	}

	/** 0 a finger comes down, 1 it moves, 2 it leaves, 3 it never happened. In pixels. */
	@UsedByGodot
	public void touch(int what, float x, float y) {
		withPage(() -> {
			long now = SystemClock.uptimeMillis();
			if (what == 0) {
				downSince = now;
			}
			int action = new int[] { MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE, MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL }[what];
			MotionEvent event = MotionEvent.obtain(downSince, now, action, x, y, 0);
			event.setSource(InputDevice.SOURCE_TOUCHSCREEN);
			frame.dispatchTouchEvent(event);
			event.recycle();
		});
	}

	/** The arrow is here, and nothing is pressed. */
	@UsedByGodot
	public void hover(float x, float y) {
		withPage(() -> point(MotionEvent.ACTION_HOVER_MOVE, x, y, 0));
	}

	/** Turns the wheel; positive is up. */
	@UsedByGodot
	public void scroll(float x, float y, float clicks) {
		withPage(() -> point(MotionEvent.ACTION_SCROLL, x, y, clicks));
	}

	@UsedByGodot
	public void type(String text) {
		withPage(() -> {
			KeyCharacterMap keyboard = KeyCharacterMap.load(KeyCharacterMap.VIRTUAL_KEYBOARD);
			for (char letter : text.toCharArray()) {
				KeyEvent[] keys = keyboard.getEvents(new char[] { letter });
				if (keys == null) {
					// No key of this keyboard makes it, such as an accent. It must still go the way
					// of the keys: a script would overtake those that are on their way.
					keys = new KeyEvent[] { new LetterKey(KeyEvent.ACTION_DOWN, letter), new LetterKey(KeyEvent.ACTION_UP, letter) };
				}
				for (KeyEvent key : keys) {
					page.dispatchKeyEvent(key);
				}
			}
		});
	}

	/** One of Android's KeyEvent.KEYCODE_ numbers, for what isn't a letter. */
	@UsedByGodot
	public void key(int code) {
		withPage(() -> {
			long now = SystemClock.uptimeMillis();
			page.dispatchKeyEvent(new KeyEvent(now, now, KeyEvent.ACTION_DOWN, code, 0));
			page.dispatchKeyEvent(new KeyEvent(now, now, KeyEvent.ACTION_UP, code, 0));
		});
	}

	/** For finding out why a page stays white. */
	@UsedByGodot
	public void nudge(int how) {
		withPage(() -> {
			Log.i(TAG, "nudge " + how + " " + page.getWidth() + "x" + page.getHeight() + " accelerated " + page.isHardwareAccelerated() + " shown " + page.isShown());
			switch (how) {
				case 0: page.invalidate(); break;
				case 1: page.onPause(); page.onResume(); break;
				case 2: page.setVisibility(View.GONE); ui.postDelayed(() -> page.setVisibility(View.VISIBLE), 300); break;
				case 3: frame.removeView(page); frame.addView(page); break;
				case 4: page.reload(); break;
				case 5: page.setLayerType(View.LAYER_TYPE_HARDWARE, null); break;
				case 6: page.setLayerType(View.LAYER_TYPE_SOFTWARE, null); break;
			}
		});
	}

	/** A page that nobody looks at stands still, and is silent. */
	@UsedByGodot
	public void rest(boolean on) {
		withPage(() -> {
			if (on) {
				page.evaluateJavascript("document.querySelectorAll('video,audio').forEach(m => m.pause())", null);
				page.onPause();
			} else {
				page.onResume();
			}
		});
	}

	@Override
	public void onMainPause() {
		withPage(() -> page.onPause());
	}

	@Override
	public void onMainResume() {
		withPage(() -> page.onResume());
	}

	@Override
	public void onMainDestroy() {
		tearDown();
	}

	// --- On the UI thread ---------------------------------------------------

	private void withPage(Runnable what) {
		ui.post(() -> {
			if (page == null) {
				return;
			}
			try {
				what.run();
			} catch (Throwable e) {
				Log.e(TAG, "page", e);
			}
		});
	}

	private void build(SurfaceTexture target, int width, int height, int dpi) {
		tearDown();
		Activity activity = getActivity();
		surface = new Surface(target);
		DisplayManager displays = (DisplayManager) activity.getSystemService(Context.DISPLAY_SERVICE);
		display = displays.createVirtualDisplay("house_browser", width, height, dpi, surface, 0);
		if (display == null) {
			throw new IllegalStateException("no display");
		}
		window = new Screen(activity, display.getDisplay());
		// The game keeps the focus, or the headset thinks that you left it.
		window.getWindow().addFlags(WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE | WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED);
		frame = new FrameLayout(window.getContext());
		page = new Page(window.getContext());
		frame.addView(page, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
		window.setContentView(frame);
		window.show();
		page.requestFocus();
		page.onWindowFocusChanged(true);
	}

	private void tearDown() {
		ui.removeCallbacks(looking);
		film = null;
		filmDone = null;
		if (page != null) {
			if (frame != null) {
				frame.removeAllViews();
			}
			page.destroy();
			page = null;
		}
		frame = null;
		if (window != null) {
			window.dismiss();
			window = null;
		}
		if (display != null) {
			display.release();
			display = null;
		}
		if (surface != null) {
			surface.release();
			surface = null;
		}
	}

	private void point(int action, float x, float y, float clicks) {
		long now = SystemClock.uptimeMillis();
		MotionEvent.PointerProperties who = new MotionEvent.PointerProperties();
		who.id = 0;
		who.toolType = MotionEvent.TOOL_TYPE_MOUSE;
		MotionEvent.PointerCoords where = new MotionEvent.PointerCoords();
		where.x = x;
		where.y = y;
		where.setAxisValue(MotionEvent.AXIS_VSCROLL, clicks);
		MotionEvent event = MotionEvent.obtain(now, now, action, 1, new MotionEvent.PointerProperties[] { who },
				new MotionEvent.PointerCoords[] { where }, 0, 0, 1, 1, 0, 0, InputDevice.SOURCE_MOUSE, 0);
		frame.dispatchGenericMotionEvent(event);
		event.recycle();
	}

	private final Runnable looking = this::look;

	private void look() {
		ui.removeCallbacks(looking);
		if (page == null) {
			return;
		}
		writable = page.onCheckIsTextEditor();
		canBack = film != null || page.canGoBack();
		ui.postDelayed(looking, LOOK_EVERY);
	}

	private void endFilm() {
		if (film == null) {
			return;
		}
		frame.removeView(film);
		film = null;
		page.setVisibility(View.VISIBLE);
		if (filmDone != null) {
			filmDone.onCustomViewHidden();
			filmDone = null;
		}
		page.requestFocus();
	}

	private static class Screen extends Presentation {
		Screen(Context context, Display display) {
			super(context, display);
		}

		@Override
		protected void onCreate(Bundle saved) {
			super.onCreate(saved);
			setCancelable(false);
		}
	}

	/** It believes that its window has the focus, because without that nobody can type. */
	private class Page extends WebView {
		Page(Context context) {
			super(context);
			setBackgroundColor(Color.WHITE);
			setFocusable(true);
			setFocusableInTouchMode(true);
			WebSettings s = getSettings();
			s.setJavaScriptEnabled(true);
			s.setDomStorageEnabled(true);
			s.setUseWideViewPort(true);
			s.setLoadWithOverviewMode(true);
			s.setBuiltInZoomControls(true);
			s.setDisplayZoomControls(false);
			s.setAllowFileAccess(false);
			s.setAllowContentAccess(false);
			s.setGeolocationEnabled(false);
			s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
			setWebViewClient(new Guide());
			setWebChromeClient(new Edge());
			setDownloadListener((url, agent, disposition, type, length) -> trouble = "There is no room for files in here.");
		}

		@Override
		public boolean hasWindowFocus() {
			return true;
		}

		@Override
		public void onWindowFocusChanged(boolean has) {
			super.onWindowFocusChanged(true);
		}
	}

	private class Guide extends WebViewClient {
		@Override
		public boolean shouldOverrideUrlLoading(WebView view, WebResourceRequest request) {
			String scheme = request.getUrl().getScheme();
			// Anything else would open another app, or leave the game.
			return !("https".equals(scheme) || "http".equals(scheme));
		}

		@Override
		public void onPageStarted(WebView view, String url, Bitmap icon) {
			address = url;
			trouble = "";
		}

		@Override
		public void doUpdateVisitedHistory(WebView view, String url, boolean again) {
			address = url;
		}

		@Override
		public void onReceivedError(WebView view, WebResourceRequest request, WebResourceError error) {
			if (request.isForMainFrame()) {
				trouble = String.valueOf(error.getDescription());
			}
		}

		@Override
		public boolean onRenderProcessGone(WebView view, RenderProcessGoneDetail detail) {
			// Without this the whole game would go with it.
			trouble = "The page crashed.";
			open = false;
			ui.post(HouseBrowser.this::tearDown);
			return true;
		}
	}

	private class Edge extends WebChromeClient {
		@Override
		public void onProgressChanged(WebView view, int percent) {
			progress = percent;
		}

		@Override
		public void onReceivedTitle(WebView view, String text) {
			title = text == null ? "" : text;
		}

		// A question in a window of its own would come up where nobody sees it.
		@Override
		public boolean onJsAlert(WebView view, String url, String message, JsResult result) {
			result.confirm();
			return true;
		}

		@Override
		public boolean onJsConfirm(WebView view, String url, String message, JsResult result) {
			result.confirm();
			return true;
		}

		@Override
		public boolean onJsPrompt(WebView view, String url, String message, String preset, JsPromptResult result) {
			result.cancel();
			return true;
		}

		@Override
		public boolean onJsBeforeUnload(WebView view, String url, String message, JsResult result) {
			result.confirm();
			return true;
		}

		@Override
		public void onShowCustomView(View view, CustomViewCallback done) {
			if (film != null) {
				done.onCustomViewHidden();
				return;
			}
			film = view;
			filmDone = done;
			frame.addView(view, new FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
			page.setVisibility(View.INVISIBLE);
		}

		@Override
		public void onHideCustomView() {
			endFilm();
		}
	}

	/** A key that makes a letter which Android's own keyboard doesn't have. */
	private static final class LetterKey extends KeyEvent {
		private final char letter;

		LetterKey(int action, char letter) {
			super(SystemClock.uptimeMillis(), SystemClock.uptimeMillis(), action, KEYCODE_UNKNOWN, 0);
			this.letter = letter;
		}

		@Override
		public int getUnicodeChar() {
			return letter;
		}

		@Override
		public int getUnicodeChar(int meta) {
			return letter;
		}
	}
}
