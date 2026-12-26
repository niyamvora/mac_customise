package app.kamakura.icons;

import android.app.*;
import android.appwidget.*;
import android.content.*;
import android.content.res.Configuration;
import android.graphics.*;
import android.net.Uri;
import android.os.*;
import android.provider.AlarmClock;
import android.util.TypedValue;
import android.view.View;
import android.widget.RemoteViews;
import java.io.InputStream;
import java.net.*;
import java.text.*;
import java.util.*;
import org.json.JSONObject;

/** Home and lock screen widgets, drawn like the ones on the Mac. The clock ticks by itself; the rest is redrawn every ten minutes, only while the phone is awake. */
public abstract class Widget extends AppWidgetProvider {
    static final int INK = 0xFF2A2E35, CREAM = 0xFFF4E6BC, PAPER = 0xFFF8F1E3, YELLOW = 0xFFF0A530, RED = 0xFFCF4A3C, GREEN = 0xFF2F7D5B, NIGHT = 0xFF28375C, SKY = 0xFFA9C8D8, BLUE = 0xFF3F62A6;
    static final Widget[] ALL = {new Clock(), new Tram(), new Month(), new Weather()};
    // same times of day as the Mac's wallpaper
    static final int[] STARTS = {6 * 60, 11 * 60, 17 * 60 + 15, 19 * 60 + 30};
    static final String[] NAMES = {"Morning", "Afternoon", "Evening", "Night"}, KANJI = {"朝", "昼", "夕方", "夜"};
    static int phase(int minute) { for (int i = 3; i >= 0; i--) if (STARTS[i] <= minute) return i; return 3; }   // before 6:00 is still last night
    static int minute() { Calendar c = Calendar.getInstance(); return c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE); }

    /** Draws on `p` in dp; returns what a screen reader should say. */
    abstract String draw(Context c, Pen p, RemoteViews v);
    abstract Intent tap(Context c);

    RemoteViews views(Context c, float w, float h) {
        float d = c.getResources().getDisplayMetrics().density;
        Bitmap b = Bitmap.createBitmap(Math.max(1, Math.round(w * d)), Math.max(1, Math.round(h * d)), Bitmap.Config.ARGB_8888);
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget);
        Pen p = new Pen(c, new Canvas(b), d, w, h);
        String says = draw(c, p, v);
        p.frame();
        v.setImageViewBitmap(R.id.art, b);
        v.setContentDescription(R.id.art, says);
        v.setOnClickPendingIntent(android.R.id.background, PendingIntent.getActivity(c, getClass().hashCode(), tap(c).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT));
        return v;
    }
    static void refresh(Context c) {
        AppWidgetManager m = AppWidgetManager.getInstance(c);
        for (Widget w : ALL) for (int id : m.getAppWidgetIds(new ComponentName(c, w.getClass()))) {
            Bundle o = m.getAppWidgetOptions(id);
            AppWidgetProviderInfo info = m.getAppWidgetInfo(id);
            float d = c.getResources().getDisplayMetrics().density;
            int width = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH), height = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT);   // portrait
            if ((width < 40 || height < 30) && info != null) { width = Math.round(info.minWidth / d); height = Math.round(info.minHeight / d); }
            m.updateAppWidget(id, w.views(c, Math.max(width, 40), Math.max(height, 30)));
        }
    }
    @Override public void onReceive(Context c, Intent i) {
        if (AppWidgetManager.ACTION_APPWIDGET_DELETED.equals(i.getAction()) || AppWidgetManager.ACTION_APPWIDGET_DISABLED.equals(i.getAction())) return;
        // RTC without WAKEUP: never wakes the phone, and catches up the moment it wakes
        c.getSystemService(AlarmManager.class).setInexactRepeating(AlarmManager.RTC, System.currentTimeMillis() + 600_000, 600_000,
            PendingIntent.getBroadcast(c, 0, new Intent(c, Clock.class).setAction("tick"), PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT));
        refresh(c);
        if (Weather.due(c)) { PendingResult r = goAsync(); new Thread(() -> { try { Weather.fetch(c); refresh(c); } finally { r.finish(); } }).start(); }
    }

    /** A canvas in dp, with the theme's line and lettering. */
    static final class Pen {
        final Canvas c; final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG); final Typeface face; final float w, h; final boolean dark; final int text;
        private final Path board = new Path();
        Pen(Context x, Canvas c, float d, float w, float h) {
            dark = phase(minute()) == 3 || (x.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES;   // at night, and all day when the phone itself is dark
            text = dark ? CREAM : INK;
            this.c = c; this.w = w; this.h = h; face = x.getResources().getFont(R.font.mplus); c.scale(d, d);
            float r = Math.min(22, h / 3); board.addRoundRect(1.5f, 1.5f, w - 1.5f, h - 1.5f, r, r, Path.Direction.CW);
            c.save(); c.clipPath(board); c.drawColor(dark ? NIGHT : PAPER);
        }
        void frame() { c.restore(); stroke(board, INK, 3); }
        void fill(Path s, int color) { p.setStyle(Paint.Style.FILL); p.setColor(color); c.drawPath(s, p); }
        void stroke(Path s, int color, float width) { p.setStyle(Paint.Style.STROKE); p.setStrokeJoin(Paint.Join.ROUND); p.setStrokeCap(Paint.Cap.ROUND); p.setColor(color); p.setStrokeWidth(width); c.drawPath(s, p); }
        void shape(Path s, int color, float line) { fill(s, color); if (line > 0) stroke(s, INK, line); }
        void box(float x, float y, float w, float h, float r, int color, float line) { Path s = new Path(); s.addRoundRect(x, y, x + w, y + h, r, r, Path.Direction.CW); shape(s, color, line); }
        void dot(float x, float y, float r, int color, float line) { Path s = new Path(); s.addCircle(x, y, r, Path.Direction.CW); shape(s, color, line); }
        void line(int color, float width, float... xy) { Path s = new Path(); s.moveTo(xy[0], xy[1]); for (int i = 2; i < xy.length; i += 2) s.lineTo(xy[i], xy[i + 1]); stroke(s, color, width); }
        float text(String s, float x, float middle, float size, int color, Paint.Align a) {
            p.setStyle(Paint.Style.FILL); p.setTypeface(face); p.setTextSize(size); p.setTextAlign(a); p.setColor(color);
            c.drawText(s, x, middle - (p.ascent() + p.descent()) / 2, p); return p.measureText(s);
        }
        /** Sun, moon and weather, centred, about 40 wide. */
        void sun(float x, float y, float r) { for (int i = 0; i < 8; i++) { double a = i * Math.PI / 4; float cx = (float) Math.cos(a), sy = (float) Math.sin(a); line(INK, 2.5f, x + cx * (r + 4), y + sy * (r + 4), x + cx * (r + 7), y + sy * (r + 7)); } dot(x, y, r, YELLOW, 2.5f); }
        void moon(float x, float y, float r) { Path m = new Path(), bite = new Path(); m.addCircle(x, y, r, Path.Direction.CW); bite.addCircle(x + r * 0.55f, y - r * 0.35f, r * 0.85f, Path.Direction.CW); m.op(bite, Path.Op.DIFFERENCE); shape(m, CREAM, 2.5f); dot(x + r * 0.75f, y - r * 0.5f, 1.6f, CREAM, 0); }
        void cloud(float x, float y) { Path s = new Path(), q = new Path(); s.addCircle(x - 7, y + 1, 6, Path.Direction.CW); q.addCircle(x + 1, y - 3, 8, Path.Direction.CW); s.op(q, Path.Op.UNION); q.reset(); q.addCircle(x + 9, y + 1.5f, 5.5f, Path.Direction.CW); s.op(q, Path.Op.UNION); q.reset(); q.addRoundRect(x - 13, y, x + 14.5f, y + 7, 3.5f, 3.5f, Path.Direction.CW); s.op(q, Path.Op.UNION); shape(s, PAPER, 2.5f); }
    }

    // ---- 1. station sign: the clock is the station, the little tram runs to the next time of day
    public static final class Clock extends Widget {
        Intent tap(Context c) { return new Intent(AlarmClock.ACTION_SHOW_ALARMS); }
        String draw(Context c, Pen p, RemoteViews v) {
            boolean strip = p.h > p.w * 0.36f;
            float k = Math.min(p.w / 338, p.h / (strip ? 172 : 112)), s = strip ? 46 * k : 0, mid = (p.h - s) / 2, d = c.getResources().getDisplayMetrics().density;
            int now = minute(), i = phase(now), next = (i + 1) % 4;
            p.dot(50 * k, mid, 28 * k, new int[] {0xFFF6D9C0, SKY, 0xFFE98F5E, NIGHT}[i], 3);
            p.c.save(); p.c.translate(50 * k, mid); p.c.scale(k * 1.15f, k * 1.15f);
            if (i == 3) p.moon(0, 0, 13);
            else if (i == 1) p.sun(0, 0, 9);
            else { p.c.save(); p.c.clipRect(-30, -30, 30, 5); p.sun(0, 5, 9); p.c.restore(); p.line(INK, 2.5f, -16, 6, 16, 6); if (i == 2) p.line(INK, 2.5f, -9, 11, 9, 11); }
            p.c.restore();
            if (p.dark) { Path ring = new Path(); ring.addCircle(50 * k, mid, 28 * k, Path.Direction.CW); p.stroke(ring, CREAM, 2.5f); }
            if (strip) {
                float top = p.h - s, x = 22 * k, len = p.w - 44 * k, done = ((now - STARTS[i] + 1440) % 1440) / (float) ((STARTS[next] - STARTS[i] + 1440) % 1440);
                p.box(0, top, p.w, s + 4, 0, GREEN, 0); p.line(INK, 3, 0, top, p.w, top);
                p.line(CREAM, 3.5f, x, top + 13 * k, x + len, top + 13 * k);
                p.box(x + (len - 24 * k) * done, top + 7 * k, 24 * k, 12 * k, 3 * k, YELLOW, 2);
                Calendar at = Calendar.getInstance(); at.set(Calendar.HOUR_OF_DAY, STARTS[next] / 60); at.set(Calendar.MINUTE, STARTS[next] % 60);
                p.text(NAMES[(i + 3) % 4], x, top + 31 * k, 13 * k, PAPER, Paint.Align.LEFT);
                p.text(NAMES[next] + " " + android.text.format.DateFormat.getTimeFormat(c).format(at.getTime()), p.w - x, top + 31 * k, 13 * k, PAPER, Paint.Align.RIGHT);
            }
            v.setViewVisibility(R.id.words, View.VISIBLE);
            v.setViewPadding(R.id.words, Math.round(94 * k * d), 0, 0, Math.round(s * d));
            int[] ids = {R.id.time, R.id.half, R.id.date}; float[] sizes = {58, 20, 14.5f};
            for (int n = 0; n < 3; n++) { v.setTextColor(ids[n], p.text); v.setTextViewTextSize(ids[n], TypedValue.COMPLEX_UNIT_PX, sizes[n] * k * d); }
            String day = "'" + KANJI[i] + "'  EEEE d MMMM";
            v.setCharSequence(R.id.date, "setFormat12Hour", day); v.setCharSequence(R.id.date, "setFormat24Hour", day);
            return "Clock, " + NAMES[i];
        }
    }

    // ---- 2. battery tram: the windows light up with the charge, the pantograph goes up when it is plugged in
    public static final class Tram extends Widget {
        Intent tap(Context c) { return new Intent(Intent.ACTION_POWER_USAGE_SUMMARY); }
        String draw(Context c, Pen p, RemoteViews v) {
            BatteryManager b = c.getSystemService(BatteryManager.class);
            int pct = b.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY), n = p.w > p.h * 4 ? 10 : 5, lit = (pct * n + 99) / 100;
            boolean plugged = b.isCharging(), low = pct <= 20;
            float body = 98 + n * 23, k = Math.min(p.w / (body + 34), p.h / 92), x = 2;
            p.c.save(); p.c.translate((p.w - body * k) / 2, (p.h - 88 * k) / 2 - 14 * k); p.c.scale(k, k);
            int wire = p.dark ? 0xB3F4E6BC : INK; float mid = body * 0.42f;
            p.line(wire, 1.5f, -80, 17, body + 80, 17);
            if (plugged) { p.line(wire, 3, mid, 34, mid + 13, 26, mid + 2, 18); p.line(wire, 3, mid - 10, 18, mid + 14, 18); }
            else { p.line(wire, 3, mid, 34, mid + 20, 31, mid + 4, 29); p.line(wire, 3, mid - 8, 29, mid + 16, 29); }
            for (float q : new float[] {38, 62, body - 78, body - 54}) p.box(q, 84, 16, 16, 8, 0xFF6E7078, 2.5f);
            p.line(p.dark ? 0xB3F4E6BC : 0xFF7A5A48, 3, -80, 101, body + 80, 101);
            p.box(x, 33, body - 4, 56, 13, GREEN, 0); p.box(x + 1, 45, body - 6, 24, 0, CREAM, 0); p.box(x + 1, 74, body - 6, 2, 0, YELLOW, 0);
            Path edge = new Path(); edge.addRoundRect(x, 33, x + body - 4, 89, 13, 13, Path.Direction.CW); p.stroke(edge, INK, 2.5f);
            for (int i = 0; i < n; i++) p.box(14 + i * 23, 47, 18, 20, 4, i < lit ? (low ? RED : YELLOW) : 0xFF59606B, 2);
            p.box(body - 78, 41, 68, 28, 6, INK, 0);
            p.text(pct + "%", body - 44, 55, 19, low ? 0xFFFF8A75 : YELLOW, Paint.Align.CENTER);
            p.box(body - 14, 76, 9, 7, 3, plugged ? YELLOW : PAPER, 1.5f);
            p.c.restore();
            return "Battery " + pct + " percent" + (plugged ? ", charging" : "");
        }
    }

    // ---- 3. calendar
    public static final class Month extends Widget {
        Intent tap(Context c) { return new Intent(Intent.ACTION_VIEW, Uri.parse("content://com.android.calendar/time/" + System.currentTimeMillis())); }
        String draw(Context c, Pen p, RemoteViews v) {
            Calendar t = Calendar.getInstance(), f = (Calendar) t.clone(); f.set(Calendar.DAY_OF_MONTH, 1);
            int today = t.get(Calendar.DAY_OF_MONTH), blanks = (f.get(Calendar.DAY_OF_WEEK) - f.getFirstDayOfWeek() + 7) % 7, days = f.getActualMaximum(Calendar.DAY_OF_MONTH), weeks = (blanks + days + 6) / 7;
            float k = Math.min(p.w / 196, p.h / 162), head = 32 * k, cw = (p.w - 20 * k) / 7, rh = (p.h - head - 10 * k) / (weeks + 1), size = Math.min(12.5f * k, rh * 0.72f);
            p.box(0, 0, p.w, head, 0, GREEN, 0); p.line(INK, 3, 0, head, p.w, head);
            p.text(new SimpleDateFormat("LLLL", Locale.getDefault()).format(t.getTime()), 16 * k, head / 2 + 1, 15 * k, PAPER, Paint.Align.LEFT);
            p.text((t.get(Calendar.MONTH) + 1) + "月", p.w - 16 * k, head / 2 + 1, 15 * k, PAPER, Paint.Align.RIGHT);
            String[] names = new DateFormatSymbols().getShortWeekdays();
            for (int i = 0; i < 7; i++) {
                float x = 10 * k + cw * (i + 0.5f);
                p.text(names[(t.getFirstDayOfWeek() - 1 + i) % 7 + 1].substring(0, 1), x, head + 5 * k + rh / 2, size, (p.text & 0xFFFFFF) | 0x99000000, Paint.Align.CENTER);
                for (int w = 0; w < weeks; w++) {
                    int n = w * 7 + i - blanks + 1; if (n < 1 || n > days) continue;
                    float y = head + 5 * k + rh * (w + 1.5f);
                    if (n == today) p.dot(x, y, Math.min(rh, cw) * 0.52f, RED, 2);
                    p.text("" + n, x, y, size, n == today ? PAPER : p.text, Paint.Align.CENTER);
                }
            }
            return DateFormat.getDateInstance(DateFormat.FULL).format(t.getTime());
        }
    }

    // ---- 4. weather from open-meteo.com, for a place rounded to about 11 km that Main stores when you allow it
    public static final class Weather extends Widget {
        static SharedPreferences store(Context c) { return c.getSharedPreferences("weather", 0); }
        static boolean due(Context c) { SharedPreferences s = store(c); return s.contains("place") && System.currentTimeMillis() - s.getLong("tried", 0) > 25 * 60_000; }
        static void fetch(Context c) {
            SharedPreferences s = store(c); s.edit().putLong("tried", System.currentTimeMillis()).commit();
            try {
                HttpURLConnection u = (HttpURLConnection) new URL("https://api.open-meteo.com/v1/forecast?" + s.getString("place", "") + "&current=temperature_2m,weather_code,is_day").openConnection();
                u.setConnectTimeout(4000); u.setReadTimeout(4000);
                try (InputStream in = u.getInputStream(); Scanner r = new Scanner(in, "UTF-8").useDelimiter("\\A")) {
                    JSONObject o = new JSONObject(r.next()).getJSONObject("current");
                    s.edit().putFloat("temp", (float) o.getDouble("temperature_2m")).putInt("code", o.getInt("weather_code")).putBoolean("day", o.getInt("is_day") == 1).putLong("at", System.currentTimeMillis()).commit();
                }
            } catch (Exception e) { android.util.Log.w("Kamakura", "weather: " + e); }   // the last reading stays until it is too old
        }
        Intent tap(Context c) { return new Intent(c, Main.class); }
        String draw(Context c, Pen p, RemoteViews v) {
            SharedPreferences s = store(c); boolean fresh = System.currentTimeMillis() - s.getLong("at", 0) < 3 * 3600_000L, day = !fresh || s.getBoolean("day", true);
            int code = fresh ? s.getInt("code", 0) : 2; float k = Math.min(p.w / 125, p.h / 64);
            String name = code == 0 ? "Clear" : code <= 2 ? "Some cloud" : code == 3 ? "Cloudy" : code <= 48 ? "Fog" : code <= 57 ? "Drizzle" : code >= 95 ? "Storm" : code >= 71 && code <= 77 || code == 85 || code == 86 ? "Snow" : "Rain";
            p.c.save(); p.c.translate((p.w - 125 * k) / 2, (p.h - 64 * k) / 2); p.c.scale(k, k);
            p.dot(31, 32, 21, day ? SKY : NIGHT, 2.5f); if (p.dark || !day) { Path ring = new Path(); ring.addCircle(31, 32, 21, Path.Direction.CW); p.stroke(ring, p.dark ? CREAM : INK, 2.5f); }
            if (code == 0) { if (day) p.sun(31, 32, 8); else p.moon(31, 32, 11); }
            else {
                if (code <= 2) { if (day) p.dot(38, 24, 7, YELLOW, 2.5f); else p.moon(38, 23, 7); }
                boolean falling = code >= 51; p.cloud(30, falling ? 28 : 33);
                if (name.equals("Storm")) { Path bolt = new Path(); bolt.moveTo(32, 35); bolt.lineTo(26, 43); bolt.lineTo(31, 43); bolt.lineTo(28, 50); bolt.lineTo(37, 40); bolt.lineTo(32, 40); bolt.close(); p.shape(bolt, YELLOW, 1.8f); }
                else if (falling) for (int i = 0; i < 3; i++) if (name.equals("Snow")) p.dot(23 + i * 8, 42, 2, PAPER, 1.5f); else p.line(BLUE, 2.8f, 24 + i * 8, 40, 21 + i * 8, 46);
                else if (name.equals("Fog")) { p.line(PAPER, 2.5f, 20, 45, 42, 45); }
            }
            String temp = "";
            if (fresh) {
                boolean f = Locale.getDefault().getCountry().equals("US"); temp = Math.round(f ? s.getFloat("temp", 0) * 9 / 5 + 32 : s.getFloat("temp", 0)) + "°";
                p.text(temp, 60, 25, 25, p.text, Paint.Align.LEFT); p.text(name, 60, 44, 10.5f, p.text, Paint.Align.LEFT);
            } else { boolean known = s.contains("place"); p.text(known ? "Weather" : "Tap for", 60, 25, 13, p.text, Paint.Align.LEFT); p.text(known ? "offline" : "weather", 60, 40, 13, p.text, Paint.Align.LEFT); }
            p.c.restore();
            return fresh ? temp + " " + name : "Weather";
        }
    }
}
