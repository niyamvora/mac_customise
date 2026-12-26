package app.kamakura.icons;

import android.Manifest;
import android.app.Activity;
import android.appwidget.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.location.*;
import android.os.*;
import android.view.*;
import android.widget.*;
import java.util.Locale;

/** The widgets (tap one to add it), a button to Theme Park when the phone has it, and every icon in the pack. */
public class Main extends Activity {
    @Override protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        String[] names = getResources().getStringArray(R.array.icons);
        int dp = Math.round(getResources().getDisplayMetrics().density);
        LinearLayout page = new LinearLayout(this);
        page.setOrientation(LinearLayout.VERTICAL);
        page.setFitsSystemWindows(true);
        TextView text = new TextView(this);
        text.setText(getString(R.string.help, names.length));
        text.setTextSize(16);
        text.setPadding(20 * dp, 16 * dp, 20 * dp, 8 * dp);
        page.addView(text);
        Intent park = getPackageManager().getLaunchIntentForPackage("com.samsung.android.themedesigner");
        if (park != null) {
            Button go = new Button(this);
            go.setText(R.string.open);
            go.setOnClickListener(v -> startActivity(park));
            page.addView(go);
        }
        LinearLayout row = new LinearLayout(this);
        int[][] sizes = {{260, 132}, {190, 64}, {190, 150}, {125, 64}};
        AppWidgetManager widgets = AppWidgetManager.getInstance(this);
        for (int i = 0; i < Widget.ALL.length; i++) {
            Widget w = Widget.ALL[i];
            ComponentName name = new ComponentName(this, w.getClass());
            RemoteViews views = w.views(this, sizes[i][0], sizes[i][1]);
            if (Build.VERSION.SDK_INT >= 35) widgets.setWidgetPreview(name, AppWidgetProviderInfo.WIDGET_CATEGORY_HOME_SCREEN | AppWidgetProviderInfo.WIDGET_CATEGORY_KEYGUARD, views);   // the real thing in the widget list
            FrameLayout box = new FrameLayout(this);
            box.addView(views.apply(this, box));
            View touch = new View(this);
            touch.setContentDescription(getString(R.string.add));
            touch.setOnClickListener(v -> widgets.requestPinAppWidget(name, null, null));
            box.addView(touch, new FrameLayout.LayoutParams(-1, -1));
            LinearLayout.LayoutParams at = new LinearLayout.LayoutParams(sizes[i][0] * dp, sizes[i][1] * dp);
            at.setMargins(12 * dp, 8 * dp, 0, 8 * dp);
            row.addView(box, at);
        }
        HorizontalScrollView strip = new HorizontalScrollView(this);
        strip.addView(row);
        page.addView(strip);
        if (checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED) locate();
        else {
            Button place = new Button(this);
            place.setText(R.string.weather);
            place.setOnClickListener(v -> { place.setVisibility(View.GONE); requestPermissions(new String[] {Manifest.permission.ACCESS_COARSE_LOCATION}, 1); });
            page.addView(place);
        }
        GridView grid = new GridView(this);
        grid.setNumColumns(GridView.AUTO_FIT);
        grid.setColumnWidth(76 * dp);
        grid.setVerticalSpacing(12 * dp);
        grid.setPadding(12 * dp, 12 * dp, 12 * dp, 12 * dp);
        grid.setAdapter(new ArrayAdapter<String>(this, 0, names) {
            @Override public View getView(int i, View old, ViewGroup parent) {
                ImageView v = old == null ? new ImageView(Main.this) : (ImageView) old;
                v.setLayoutParams(new AbsListView.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 60 * dp));
                v.setImageResource(getResources().getIdentifier(getItem(i), "drawable", getPackageName()));
                return v;
            }
        });
        page.addView(grid, new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(page);
    }

    @Override public void onRequestPermissionsResult(int code, String[] names, int[] results) { if (results.length > 0 && results[0] == PackageManager.PERMISSION_GRANTED) locate(); }

    /** Keeps the place rounded to one decimal (about 11 km), only when this screen is open, and asks for the weather there. */
    private void locate() {
        LocationManager m = getSystemService(LocationManager.class);
        for (String p : m.getProviders(true)) {
            if (p.equals(LocationManager.GPS_PROVIDER) || p.equals(LocationManager.PASSIVE_PROVIDER)) continue;   // these need the exact position
            m.getCurrentLocation(p, null, getMainExecutor(), l -> {
                if (l == null) return;
                Widget.Weather.store(this).edit().putString("place", String.format(Locale.US, "latitude=%.1f&longitude=%.1f", l.getLatitude(), l.getLongitude())).remove("tried").apply();
                sendBroadcast(new Intent(this, Widget.Clock.class).setAction("tick"));
            });
        }
    }
}
