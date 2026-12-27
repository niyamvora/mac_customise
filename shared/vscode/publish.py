"""Copies the VS Code part of every theme into the public repo, under the theme's own name.  usage: python3 shared/vscode/publish.py <folder of niyam-vscode>
Only colours, icons, licences and package.json. README, CHANGELOG, pictures and the version number are kept over there. Raise the version there, or the Marketplace takes nothing new.
It never deletes anything: files that a theme no longer uses are named at the end, for you to remove."""
import json, pathlib, re, sys
from fileicons import FILES, LETTERS, SHAPES, here, themes
repo, url = pathlib.Path(sys.argv[1]), "https://github.com/niyamvora/niyam-vscode"
assert (repo / ".github/workflows/publish.yml").exists(), f"{repo} is not the public repo"

logos = {p.stem for p in (here / "logos").glob("*.svg")}; used = {art for art, *_ in FILES.values()} - set(SHAPES) - set(LETTERS) - {"readme", "secret", "archive"}
notes = (here.parent / "licenses/logos.md").read_text(); listed = set(re.findall(r"^\| ([a-z0-9]+) \|", notes, re.M))
assert used == logos, f"logos without a file or a use: {used ^ logos}"
assert listed <= logos, f"in logos.md, but gone: {listed - logos}"

for name in sorted(p.parent.parent.name for p in themes.glob("*/icons/files.py")):
    source, out, title = themes / name / "macbook/vscode", repo / name, name.title()
    package = json.loads((source / "package.json").read_text()); old = package["displayName"]   # Kamakura is called Tanaka in the app, and only there
    rename = lambda text: text.replace(old, title).replace(old.lower(), name)
    have = json.loads((out / "package.json").read_text()) if (out / "package.json").exists() else {}
    written = set()
    for f in [*(source / "icons").iterdir(), *(source / "themes").iterdir()]:
        if f.suffix not in (".svg", ".json"): continue
        to = out / f.parent.name / rename(f.name); to.parent.mkdir(parents=True, exist_ok=True); to.write_text(rename(f.read_text())); written.add(to)
    package = json.loads(rename(json.dumps(package))) | {
        "version": have.get("version", "1.0.0"), "publisher": "niyamvora", "license": "SEE LICENSE IN LICENSE", "icon": "icon.png", "categories": ["Themes"],
        "keywords": ["theme", "color-theme", "icon-theme", "file icons", "dark", "light", "soft", "eye comfort", name], "homepage": f"{url}/tree/main/{name}#readme",
        "repository": {"type": "git", "url": f"{url}.git", "directory": name}, "bugs": {"url": f"{url}/issues"}} | {k: have[k] for k in ("description", "galleryBanner") if k in have}
    (out / "package.json").write_text(json.dumps(package, indent=2, ensure_ascii=False) + "\n")
    (out / "LICENSE").write_text((repo / "LICENSE").read_text()); (out / "LOGOS.md").write_text(notes)

    contributes = package["contributes"]; icons = out / contributes["iconThemes"][0]["path"]
    for path in [out / t["path"] for t in contributes["themes"]] + [icons.parent / d["iconPath"] for d in json.loads(icons.read_text())["iconDefinitions"].values()]: assert path.exists(), path
    assert old == title or not any(old.lower() in f.read_text().lower() for f in written if f.suffix == ".json"), f"{old} is still in there"
    print(f"{title} {package['version']}: {len(FILES)} file icons, {', '.join(t['label'] for t in contributes['themes'])}")
    if stale := sorted(str(f) for part in ("icons", "themes") for f in (out / part).iterdir() if f not in written and f.name != ".DS_Store"): print("  no longer used, remove by hand:", *stale)
