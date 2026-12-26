#!/bin/zsh
# Draws the icons in ../icons/android.txt and packs them into kamakura-icons.apk.   ./build.sh [install]
# ponytail: signed with Android Studio's debug key, fine for your own phone; the Play Store needs a release key and an .aab
set -e -o pipefail
cd "${0:A:h}"
sdk=${ANDROID_HOME:-~/Library/Android/sdk}
tools=$(print -l $sdk/build-tools/*(/On) | head -1); platform=$(print -l $sdk/platforms/android-*(/On) | head -1)/android.jar
export JAVA_HOME=${JAVA_HOME:-"/Applications/Android Studio.app/Contents/jbr/Contents/Home"}
out=build; mkdir -p $out/res/{drawable-nodpi,xml,values} $out/assets $out/classes

swiftc -O ../../../shared/icons.swift ../icons/look.swift -o $out/draw && $out/draw android 2>/dev/null
python3 - <<'P'
import re, pathlib, shutil
from xml.sax.saxutils import quoteattr, escape
rows = [[c.strip() for c in l.split("|")] for l in open("../icons/android.txt") if l.strip() and l[0] != "#"]
name = lambda r: r[0].split("/")[0].lower().replace(".", "_")
res, src = pathlib.Path("build/res"), pathlib.Path("../icons/android")
for r in rows:   # a bad row would only show up as a missing icon on the phone, so stop here instead
    assert len(r) == 4 and re.fullmatch(r"[\w.]+/[\w.$]+", r[0]), r
    assert (src / f"{name(r)}.png").exists(), f"not drawn: {r}"
assert len({name(r) for r in rows}) == len(rows), "two rows for one app"
for f in (res / "drawable-nodpi").glob("*.png"): f.unlink()
for n in [name(r) for r in rows] + ["pack_icon", "pack_blank"]: shutil.copy(src / f"{n}.png", res / "drawable-nodpi")
(res / "drawable-night-nodpi").mkdir(exist_ok=True); shutil.copy(src / "pack_blank_night.png", res / "drawable-night-nodpi/pack_blank.png")   # what a phone in dark mode takes instead
head = '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
files = {"appfilter.xml": head + '<iconback img1="pack_blank"/>\n<scale factor="0.6"/>\n' + "".join(f'<!-- {escape(r[1]).replace("--", "-")} -->\n<item component={quoteattr("ComponentInfo{" + r[0] + "}")} drawable="{name(r)}"/>\n' for r in rows) + "</resources>\n",
         "drawable.xml": head + '<version>1</version>\n<category title="Kamakura"/>\n' + "".join(f'<item drawable="{name(r)}"/>\n' for r in rows) + "</resources>\n"}
for n, t in files.items(): (res / "xml" / n).write_text(t); pathlib.Path("build/assets", n).write_text(t)
(res / "values/values.xml").write_text(head + '<string name="help">Tap a widget to add it to the home screen. %d icons: apply them in Theme Park.</string>\n<string name="open">Open Theme Park</string>\n<string name="add">Add to the home screen</string>\n<string name="weather">Show the weather (uses your rough location)</string>\n<string name="w_clock">Station clock</string>\n<string name="w_tram">Battery tram</string>\n<string name="w_month">Calendar</string>\n<string name="w_weather">Weather</string>\n<string-array name="icons">' + "".join(f"<item>{name(r)}</item>" for r in rows) + "</string-array>\n</resources>\n")
P
$tools/aapt2 compile --dir $out/res -o $out/res.zip; $tools/aapt2 compile --dir res -o $out/own.zip
$tools/aapt2 link $out/res.zip $out/own.zip -I $platform --manifest AndroidManifest.xml -A $out/assets --java $out/gen -o $out/raw.apk
$JAVA_HOME/bin/javac -nowarn -source 11 -target 11 -cp $platform -d $out/classes src/*.java $out/gen/app/kamakura/icons/R.java 2>&1 | { grep -v 'warning\|^Note' || true }
$tools/d8 --release --min-api 31 --lib $platform --output $out $out/classes/app/kamakura/icons/*.class
(cd $out && zip -qj raw.apk classes.dex)
$tools/zipalign -f 4 $out/raw.apk $out/aligned.apk
$tools/apksigner sign --ks ~/.android/debug.keystore --ks-pass pass:android --out kamakura-icons.apk $out/aligned.apk
rm -f kamakura-icons.apk.idsig; $tools/apksigner verify kamakura-icons.apk && ls -lh kamakura-icons.apk
[[ $1 != install ]] || $sdk/platform-tools/adb install -r kamakura-icons.apk
