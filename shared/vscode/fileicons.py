"""Draws a theme's VS Code file icons into its macbook/vscode/icons.  usage: python3 shared/vscode/fileicons.py [theme]…   (no name = all of them; then: theme on code)
Which file gets which icon is the same everywhere and stands here. What it looks like is in themes/<theme>/icons/files.py:
  C, CUT      the colours by name, and what is cut out of a shape: each (on the dark theme, on the light one)
  SHAPES      its own drawings, {c} and {k} stand for those two. It has to bring readme, secret and archive, and can replace any other shape or logo
  logo        only if needed: (path of the logo, its name) -> drawing
  folder      (kind of folder, is it open, 0 dark or 1 light) -> drawing"""
import json, pathlib, re, runpy, shutil, sys
from eyes import ratio, rgb
here = pathlib.Path(__file__).resolve().parent
themes = here.parent.parent / "themes"

PAGE = '<path fill="{c}" d="M5 1.5h9.5L20 7v13.5a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-17a2 2 0 0 1 2-2z"/><path fill="{k}" opacity=".45" d="M14.5 1.5 20 7h-5.5z"/>'
line = lambda d, w=2: f'<path fill="none" stroke="{{k}}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" d="{d}"/>'
draw = lambda d, w=2.6: f'<path fill="none" stroke="{{c}}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round" d="{d}"/>'
FRAME = '<rect fill="{c}" x="1.5" y="3.5" width="21" height="17" rx="3"/>'
SHAPES = {
    "page": PAGE, "text": PAGE + line("M7 11.5h9M7 15h9M7 18.5h5"), "seal": PAGE + '<circle cx="11.5" cy="14" r="4" fill="{k}"/><circle cx="11.5" cy="14" r="1.6" fill="{c}"/>',
    "image": FRAME + '<circle fill="{k}" cx="7.5" cy="9" r="2"/><path fill="{k}" d="m4 18 5.5-6 3.5 3.5 3-3 4.5 5.5z"/>', "video": FRAME + '<path fill="{k}" d="M9.5 8v8l7-4z"/>',
    "audio": '<path fill="{c}" d="M9 3.5 20.5 1.5v14.2a3.6 3.2 0 1 1-2.6-3V7L11.600 8.200v10a3.600 3.200 0 1 1-2.600-3z"/>',
    "table": FRAME + line("M1.5 9.300h21M1.5 14.800h21M9 9.300v11", 1.7),
    "lock": '<path fill="none" stroke="{c}" stroke-width="2.600" d="M7.500 11V7.500a4.500 4.500 0 0 1 9 0V11"/><rect fill="{c}" x="4" y="10" width="16" height="12" rx="2.500"/><circle fill="{k}" cx="12" cy="16" r="2"/>',
    "gear": '<path fill="none" stroke="{c}" stroke-width="4.400" stroke-dasharray="4.320 3.750" d="M12 1.900a10.100 10.100 0 1 1-.01 0"/><circle fill="none" stroke="{c}" stroke-width="4" cx="12" cy="12" r="6.200"/>',
    "braces": draw("M8.500 3C5 3 6.500 8 5.500 10 5 11.200 3 12 3 12s2 .8 2.500 2c1 2-.5 7 3 7M15.500 3c3.500 0 2 5 3 7 .5 1.200 2.500 2 2.500 2s-2 .8-2.500 2c-1 2 .5 7-3 7"),
    "tag": draw("M7 6l-5.500 6L7 18M17 6l5.500 6-5.500 6M14 4l-4 16", 2.4),
    "data": '<path fill="{c}" d="M3 5.500C3 3.300 7 2 12 2s9 1.300 9 3.500v13c0 2.200-4 3.500-9 3.500s-9-1.300-9-3.500z"/>' + line("M3.500 6.500C5 8.500 19 8.500 20.500 6.500M3 12.500c2 2.500 16 2.500 18 0", 1.7),
    "shell": '<rect fill="{c}" x="1.500" y="3" width="21" height="18" rx="3"/>' + line("m6 8.500 4 3.500-4 3.500M12.500 16H18", 2.3),
    "font": draw("M4 20.500 12 3.500l8 17M7 14.500h10", 3), "flask": draw("M9 2.500h6M10 2.500v6.500L3.900 19a1.700 1.700 0 0 0 1.500 2.500h13.200A1.700 1.700 0 0 0 20.100 19L14 9V2.500", 2.2) + '<path fill="{c}" d="M7.500 15h9l2.800 5H4.700z"/>',
    "robot": '<path fill="{c}" d="M11 4.500V2h2v2.500h5a3 3 0 0 1 3 3V18a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V7.500a3 3 0 0 1 3-3z"/><circle fill="{k}" cx="8.300" cy="11" r="1.900"/><circle fill="{k}" cx="15.700" cy="11" r="1.900"/>' + line("M8.500 16.500h7", 1.8),
    "chip": '<rect fill="{c}" x="5" y="5" width="14" height="14" rx="2"/><rect fill="{k}" x="9" y="9" width="6" height="6" rx="1"/>' + draw("M9 2v3M15 2v3M9 19v3M15 19v3M2 9h3M2 15h3M19 9h3M19 15h3", 1.8),
}

# icon: (shape or logo, colour, extensions, exact file names)
FILES = {
    "ts": ("typescript", "blue", "ts mts cts", ""), "dts": ("typescript", "grey", "d.ts d.mts tsbuildinfo", ""), "tsconfig": ("typescript", "sky", "", "tsconfig.json tsconfig.base.json tsconfig.build.json tsconfig.node.json tsconfig.app.json"),
    "tsx": ("react", "sky", "tsx", ""), "jsx": ("react", "yellow", "jsx", ""), "js": ("javascript", "yellow", "js mjs cjs", "jsconfig.json"),
    "test": ("flask", "sage", " ".join(f"{k}.{e}" for k in ("test", "spec") for e in ("ts", "tsx", "js", "jsx", "mjs")) + " snap exs", ".rspec"),
    "json": ("braces", "yellow", "json jsonc json5 jsonl webmanifest", ""), "yaml": ("gear", "red", "yml yaml", ""), "config": ("gear", "grey", "toml ini cfg conf properties plist xcconfig entitlements", ".editorconfig .npmrc .nvmrc .node-version .tool-versions .yardopts makefile"),
    "md": ("markdown", "sky", "md markdown rdoc", ""), "mdx": ("mdx", "orange", "mdx", ""), "readme": ("readme", "paper", "", "readme.md readme readme.txt readme.markdown readme.rdoc"),
    "claude": ("claude", "orange", "", "claude.md claude.local.md .mcp.json"), "agents": ("robot", "sage", "", "agents.md gemini.md skill.md .cursorrules"),
    "license": ("seal", "yellow", "", "license license.md license.txt licence copying notice"), "env": ("secret", "yellow", "env pem", ".env .env.local .env.example .env.prod .env.production .env.development .env.test .env.staging"),
    "lock": ("lock", "grey", "lock", "package-lock.json pnpm-lock.yaml yarn.lock bun.lockb cargo.lock gemfile.lock podfile.lock composer.lock migration_lock.toml"),
    "html": ("html5", "orange", "html htm erb eex heex", ""), "css": ("css", "blue", "css", ""), "sass": ("sass", "blush", "scss sass", ""), "tailwind": ("tailwindcss", "sky", "", "tailwind.config.ts tailwind.config.js postcss.config.mjs postcss.config.js"),
    "xml": ("tag", "orange", "xml xsd xsl storyboard xib", ""), "svg": ("svg", "yellow", "svg", ""), "sql": ("data", "sky", "sql db sqlite sqlite3 dump", ""), "prisma": ("prisma", "green", "prisma", "prisma.config.ts"), "graphql": ("graphql", "blush", "graphql gql", ""), "drizzle": ("drizzle", "sage", "", "drizzle.config.ts"),
    "shell": ("shell", "green", "sh bash zsh fish command ps1 bat", ".zshrc .bashrc .zprofile"), "docker": ("docker", "blue", "dockerfile", "dockerfile .dockerignore docker-compose.yml docker-compose.yaml compose.yml"), "terraform": ("terraform", "blue", "tf tfvars tfstate hcl", ""),
    "py": ("python", "blue", "py pyi pyc", "requirements.txt pyproject.toml pipfile"), "ipynb": ("jupyter", "orange", "ipynb", ""), "swift": ("swift", "orange", "swift", "package.swift"), "kotlin": ("kotlin", "blush", "kt kts", ""), "java": ("openjdk", "red", "java jar class", ""),
    "gradle": ("gradle", "sage", "gradle gradle.kts", "gradlew gradlew.bat"), "android": ("android", "sage", "apk aab", "androidmanifest.xml"), "go": ("go", "sky", "go", "go.mod go.sum"), "rust": ("rust", "brick", "rs", "cargo.toml"), "c": ("c", "blue", "c m", ""), "h": ("c", "grey", "h hpp hh", ""), "cpp": ("cplusplus", "blue", "cc cpp cxx mm", ""),
    "ruby": ("ruby", "red", "rb rbs rake ru", "rakefile"), "gem": ("rubygems", "red", "gem gemspec", "gemfile"), "php": ("php", "blue", "php blade.php", "composer.json"), "elixir": ("elixir", "blush", "ex elixir", ""), "dart": ("dart", "sky", "dart", ""), "flutter": ("flutter", "sky", "", "pubspec.yaml"), "lua": ("lua", "blue", "lua", ""),
    "vue": ("vuedotjs", "green", "vue", ""), "svelte": ("svelte", "orange", "svelte", ""), "astro": ("astro", "blush", "astro", ""), "wasm": ("webassembly", "blue", "wasm", ""),
    "npm": ("npm", "red", "", "package.json .npmignore"), "pnpm": ("pnpm", "yellow", "", "pnpm-workspace.yaml .pnpmfile.cjs"), "yarn": ("yarn", "sky", "", ".yarnrc.yml .yarnrc"), "bun": ("bun", "paper", "", "bunfig.toml"),
    "next": ("nextdotjs", "paper", "", "next.config.ts next.config.js next.config.mjs next-env.d.ts"), "vite": ("vite", "yellow", "", "vite.config.ts vite.config.js"), "vitest": ("vitest", "sage", "", "vitest.config.ts vitest.config.mts"), "jest": ("jest", "red", "", "jest.config.js jest.config.ts"),
    "eslint": ("eslint", "blue", "", "eslint.config.mjs eslint.config.js .eslintrc.json .eslintrc .eslintignore"), "prettier": ("prettier", "blush", "", ".prettierrc .prettierignore .prettierrc.json prettier.config.js"), "biome": ("biome", "sky", "", "biome.json"), "turbo": ("turborepo", "red", "", "turbo.json"), "vercel": ("vercel", "paper", "vercelignore", "vercel.json vercel.ts .vercelignore"),
    "shadcn": ("shadcnui", "paper", "", "components.json"), "storybook": ("storybook", "red", "stories.tsx stories.ts", ""), "git": ("git", "brick", "patch diff", ".gitignore .gitattributes .gitmodules .gitkeep"), "nginx": ("nginx", "green", "", "nginx.conf"), "supabase": ("supabase", "green", "", ""), "firebase": ("firebase", "yellow", "", "firebase.json .firebaserc"), "cloudflare": ("cloudflare", "orange", "", "wrangler.toml wrangler.jsonc"), "rubocop": ("rubocop", "red", "", ".rubocop.yml .rubocop_todo.yml"),
    "figma": ("figma", "red", "fig", ""), "sheet": ("table", "green", "xlsx xls csv tsv numbers", ""), "word": ("text", "blue", "doc docx pages rtf", ""), "slides": ("text", "orange", "ppt pptx key", ""), "pdf": ("text", "red", "pdf", ""), "txt": ("text", "grey", "txt log", ""),
    "image": ("image", "blush", "png jpg jpeg webp gif ico icns avif heic bmp tiff", ""), "video": ("video", "red", "mp4 mov mkv webm avi m4v", ""), "audio": ("audio", "yellow", "wav mp3 m4a aac flac ogg", ""), "font": ("font", "paper", "ttf otf woff woff2", ""),
    "archive": ("archive", "sky", "zip gz tar tgz rar 7z dmg vsix bundle", ""), "binary": ("chip", "grey", "o so dylib a bin beam rlib rmeta exe dll pcm", ""), "file": ("page", "grey", "", ""),
}
LANGS = dict(typescript="ts", typescriptreact="tsx", javascript="js", javascriptreact="jsx", json="json", jsonc="json", yaml="yaml", markdown="md", mdx="mdx", html="html", css="css", scss="sass", xml="xml", sql="sql", shellscript="shell", dockerfile="docker", python="py", swift="swift", kotlin="kotlin", java="java", go="go", rust="rust", c="c", cpp="cpp", ruby="ruby", php="php", dotenv="env", makefile="config", ini="config", properties="config", plaintext="txt", log="txt")

# kind of folder: names
FOLDERS = {
    "folder": "",
    "code": "src app lib core sources internal pkg packages apps code",
    "ui": "components component ui sections view views pages page layout layouts widget widgets features screens styles theme themes",
    "docs": "docs doc content blog legal",
    "tests": "test tests __tests__ spec specs e2e fixtures examples example",
    "media": "public assets images image img static media screenshots icons fonts audio video videos pic photos",
    "tools": "scripts script bin tools .github workflows ci infra terraform deploy plugins docker .claude .vscode .cursor .claude-plugin skills",
    "shared": "utils util hooks helpers shared common",
    "server": "api server db database prisma data model models schema schemas migrations auth mcp routes services",
    "quiet": "node_modules dist build out .next .turbo cache .cache .git coverage vendor tmp temp logs .gstack target pods",
}

def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-1 -1 26 26">{body}</svg>'
def make(name):
    look = runpy.run_path(str(themes / name / "icons/files.py"), dict(line=line, draw=draw))
    C, CUT, shapes, logo = look["C"], look["CUT"], SHAPES | look["SHAPES"], look.get("logo", lambda d, art: f'<path fill="{{c}}" d="{d}"/>')
    root = themes / name / "macbook/vscode"
    target = root / json.loads((root / "package.json").read_text())["contributes"]["iconThemes"][0]["path"]; out = target.parent
    for color, pair in C.items():
        for hue, mode in zip(pair, ("night", "day")):
            side = json.loads((root / f"themes/{mode}.json").read_text())["colors"]["sideBar.background"]
            assert ratio(rgb(hue), rgb(side)) >= 3, f"{name}: {color} is too faint on the {mode} side bar"

    shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True)
    theme = {"hidesExplorerArrows": False, "iconDefinitions": {}, "file": "file", "folder": "folder", "folderExpanded": "folder-open", "fileExtensions": {}, "fileNames": {}, "languageIds": LANGS, "folderNames": {}, "folderNamesExpanded": {}}
    light = {k: {} for k in ("fileExtensions", "fileNames", "languageIds", "folderNames", "folderNamesExpanded")}
    def put(icon, bodies):
        for body, tail in zip(bodies, ("", "-light")):
            (out / f"{icon}{tail}.svg").write_text(svg(body)); theme["iconDefinitions"][icon + tail] = {"iconPath": f"./{icon}{tail}.svg"}
    def link(table, key, icon):
        assert key not in theme[table], f"{key} is listed twice in {table}"
        theme[table][key] = icon; light[table][key] = icon + "-light"
    for icon, (art, color, exts, names) in FILES.items():
        drawing = shapes[art] if art in shapes else logo(re.search(r'<path d="([^"]+)"', (here / f"logos/{art}.svg").read_text()).group(1), art)
        put(icon, [drawing.replace("{c}", C[color][i]).replace("{k}", CUT[i]) for i in (0, 1)])
        for e in exts.split(): link("fileExtensions", e, icon)
        for n in names.split(): link("fileNames", n, icon)
    for kind, names in FOLDERS.items():
        for tail, is_open in (("", False), ("-open", True)): put(kind + tail, [look["folder"](kind, is_open, i) for i in (0, 1)])
        for n in names.split(): link("folderNames", n, kind); link("folderNamesExpanded", n, kind + "-open")
    light["languageIds"] = {k: v + "-light" for k, v in LANGS.items()}
    theme["light"] = {"file": "file-light", "folder": "folder-light", "folderExpanded": "folder-open-light", **light}
    target.write_text(json.dumps(theme, indent=1))
    print(f"{name}: {len(FILES)} file icons and {len(FOLDERS)} kinds of folder, covering {len(theme['fileExtensions'])} extensions, {len(theme['fileNames'])} file names, {len(theme['folderNames'])} folder names")

assert set(LANGS.values()) <= set(FILES)
for name in sys.argv[1:] or sorted(p.parent.parent.name for p in themes.glob("*/icons/files.py")): make(name)
