"""Scores the VS Code colours for how easy they are on the eyes, out of 100.  usage: python3 shared/vscode/eyes.py [theme]…   (no name = all of them; a line under 90 fails)
Every line counts as its worst colour, the total is the average. It is a yardstick, not a medical test. The limits:
  readable   4.5:1 for text, 3:1 for marks and icons, 7:1 for the main text (WCAG 2)
  no glare   13:1 at most. Pure white on black is 21:1, and blurs for eyes with astigmatism
  calm bars  3:1 at most right beside the code, 10:1 further away (DGUV, ANSI/IES RP-1)
  soft       strong colours seem to shake on a dark ground (Material Design). The line is ours, in OKLCH chroma:
             the strongest colour of Nord, Everforest and VS Code's own dark theme has about .12, that of Monokai .24
  even       no colour far lighter or darker than the rest: at most .08 apart in Solarized, .19 in Monokai
  apart      soft must not mean all the same"""
import itertools, json, math, pathlib, re, statistics, sys
themes = pathlib.Path(__file__).resolve().parent.parent.parent / "themes"

def rgb(h, ground=()):   # a see-through colour is laid on its ground
    v = [int(h[i:i + 2], 16) / 255 for i in range(1, len(h), 2)]
    return [a * v[3] + b * (1 - v[3]) for a, b in zip(v, ground)] if len(v) == 4 else v
def linear(v): return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in v]
def ratio(a, b):
    a, b = sorted(sum(k * x for k, x in zip((.2126, .7152, .0722), linear(v))) for v in (a, b))
    return (b + .05) / (a + .05)
def lab(v):   # OKLab: lightness, then two axes. The further from 0 on those, the stronger the colour
    r, g, b = linear(v)
    l, m, s = map(math.cbrt, (.4122214708 * r + .5363325363 * g + .0514459929 * b, .2119034982 * r + .6806995451 * g + .1073969566 * b, .0883024619 * r + .2817188376 * g + .6299787005 * b))
    return .2104542553 * l + .7936177850 * m - .0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + .4505937099 * s, .0259040371 * l + .7827717662 * m - .8086757660 * s
def strength(v): return math.hypot(*lab(v)[1:])
def points(x, good, bad): return 100 * min(1, max(0, (x - bad) / (good - bad)))

MARK = re.compile(r"LineNumber\.fore|Cursor|Icon|Graph|LightBulb|Ruler|editor(Error|Warning|Info)|activityBar\.|titleBar\.inactive")   # seen, not read
def score(code, name, tail):
    theme = json.loads((code / f"themes/{name}.json").read_text()); c = theme["colors"]
    page, side, panel = (rgb(c[k + ".background"]) for k in ("editor", "sideBar", "panel"))
    rules = {r["scope"][0]: rgb(r["settings"]["foreground"]) for r in theme["tokenColors"]}
    brackets = {f"bracket {i}": rgb(c[f"editorBracketHighlight.foreground{i}"]) for i in (1, 2, 3)}   # VS Code's own are pure gold, orchid and electric blue
    words = {k: rules[k] for k in ("keyword", "string", "constant.numeric", "entity.name.function", "entity.name.type", "variable.parameter")}
    middle = statistics.median(lab(v)[0] for v in (words | brackets).values())

    seen = []   # everything written or drawn, with what is behind it
    for k in c:
        if re.search("foreground", k, re.I):
            behind = [b for b in (k.replace("foreground", "background").replace("Foreground", "Background"), k.split(".")[0] + ".background") if b in c]
            for g in [rgb(c[behind[0]], page)] if behind else [page, side, panel]: seen.append((k, rgb(c[k], g), g))
    seen += [(k, rgb(c["statusBar.foreground"]), rgb(c[k])) for k in ("statusBar.debuggingBackground", "statusBar.noFolderBackground")] + [("button.hoverBackground", rgb(c["button.foreground"]), rgb(c["button.hoverBackground"]))]
    seen += [(k, v, page) for k, v in (rules | brackets).items()]
    ansi = {k: rgb(v) for k, v in c.items() if k.startswith("terminal.ansi") and k != "terminal.ansiBlack"}   # black is a ground
    marked = {k: rgb(c[k], page) for k in c if re.fullmatch(r"editor\.(selection|lineHighlight|findMatch|findMatchHighlight|wordHighlight|wordHighlightStrong)Background|diffEditor\.(inserted|removed)TextBackground", k)}
    bars = {k: ratio(rgb(c[k]), page) for k in c if re.fullmatch(r"(sideBar|panel|activityBar|statusBar|editorGroupHeader|titleBar|tab|statusBarItem)\.\w*[bB]ackground", k)}
    icons = {f"{f.name} {h}": strength(rgb(h)) for f in (code / "icons").glob("*.svg") if f.stem.endswith("-light") == bool(tail) for h in re.findall(r'"(#\w{6})"', f.read_text())}

    lines = {
        "main text is clear, nothing glares": [(points(ratio(rgb(c["editor.foreground"]), page), 7, 1), "main text")] + [(points(ratio(v, g), 13, 21), k) for k, v, g in seen],
        "code colours are soft": [(points(strength(v), .12, .24), k) for k, v in (rules | brackets).items()],
        "code colours are equally bright": [(points(abs(lab(v)[0] - middle), .08, .24), k) for k, v in (words | brackets).items()],
        "code colours are easy to tell apart": [(points(math.dist(lab(a), lab(b)), .05, .02), f"{j} / {k}") for (j, a), (k, b) in itertools.combinations((words | {"main text": rules["variable"]}).items(), 2)],
        "everything can be read": [(points(ratio(v, g), 3 if MARK.search(k) else 4.5, 1), k) for k, v, g in seen],
        "selected and found words can be read": [(points(ratio(v, g), 4.5, 1), f"{k} on {m}") for m, g in marked.items() for k, v in (rules | brackets).items()],
        "bars beside the code are calm": [(points(x, 3, 10), k) for k, x in bars.items()],
        "buttons, badges and marks are soft": [(points(strength(rgb(v[:7])), .12, .24), k) for k, v in c.items() if not k.startswith("terminal.ansi") and (len(v) == 7 or v[7:] >= "80")],
        "the terminal is soft and readable": [(min(points(ratio(v, panel), 4.5, 1), points(ratio(v, panel), 13, 21), points(strength(v), .12, .24)), k) for k, v in ansi.items()],
        "file icons are soft": [(points(x, .12, .24), k) for k, x in icons.items()],
    }
    return {k: min(v) for k, v in lines.items()}

if __name__ == "__main__":
    bad = False
    for theme in sys.argv[1:] or sorted(p.parent.parent.name for p in themes.glob("*/macbook/vscode")):
        for name, tail in (("night", ""), ("day", "-light")):
            lines = score(themes / theme / "macbook/vscode", name, tail); bad |= min(lines.values())[0] < 90
            print(f"{theme}, {name}: {statistics.mean(p for p, _ in lines.values()):.0f} of 100")
            for k, (p, worst) in lines.items(): print(f"  {p:3.0f}  {k:38s} {'' if p > 99.5 else worst}")
    sys.exit(bad)
