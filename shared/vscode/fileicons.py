"""Draws a theme's VS Code file icons into its macbook/vscode/icons.  usage: python3 shared/vscode/fileicons.py [theme]…   (no name = all of them; then: theme on code)
Which file gets which icon is the same everywhere and stands here. What it looks like is in themes/<theme>/icons/files.py:
  C, CUT      the colours by name, and what is cut out of a shape: each (on the dark theme, on the light one)
  SHAPES      its own drawings, {c} and {k} stand for those two. It has to bring readme, secret and archive, and can replace any other shape or logo
  logo        only if needed: (path of the logo, its name) -> drawing
  letter      only if needed: (path of a letter, drawn around the middle of 24 x 24) -> drawing
  folder      (kind of folder, is it open, 0 dark or 1 light) -> drawing
The logos are from Simple Icons. Some have a licence of their own: they stand in shared/licenses/logos.md, and publish.py checks that. Never add one that forbids changes or selling (ND, NC): draw a letter instead"""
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
    "table": FRAME + line("M1.5 9.300h21M1.5 14.800h21M9 9.300v11", 1.7), "subtitles": FRAME + line("M5.500 12h8M5.500 16.200h5M14 16.200h4.500", 1.9),
    "lock": '<path fill="none" stroke="{c}" stroke-width="2.600" d="M7.500 11V7.500a4.500 4.500 0 0 1 9 0V11"/><rect fill="{c}" x="4" y="10" width="16" height="12" rx="2.500"/><circle fill="{k}" cx="12" cy="16" r="2"/>',
    "gear": '<path fill="none" stroke="{c}" stroke-width="4.400" stroke-dasharray="4.320 3.750" d="M12 1.900a10.100 10.100 0 1 1-.01 0"/><circle fill="none" stroke="{c}" stroke-width="4" cx="12" cy="12" r="6.200"/>',
    "braces": draw("M8.500 3C5 3 6.500 8 5.500 10 5 11.200 3 12 3 12s2 .8 2.500 2c1 2-.5 7 3 7M15.500 3c3.500 0 2 5 3 7 .5 1.200 2.500 2 2.500 2s-2 .8-2.500 2c-1 2 .5 7-3 7"),
    "tag": draw("M7 6l-5.500 6L7 18M17 6l5.500 6-5.500 6M14 4l-4 16", 2.4),
    "data": '<path fill="{c}" d="M3 5.500C3 3.300 7 2 12 2s9 1.300 9 3.500v13c0 2.200-4 3.500-9 3.500s-9-1.300-9-3.500z"/>' + line("M3.500 6.500C5 8.500 19 8.500 20.500 6.500M3 12.500c2 2.500 16 2.500 18 0", 1.7),
    "shell": '<rect fill="{c}" x="1.500" y="3" width="21" height="18" rx="3"/>' + line("m6 8.500 4 3.500-4 3.500M12.500 16H18", 2.3),
    "font": draw("M4 20.500 12 3.500l8 17M7 14.500h10", 3), "flask": draw("M9 2.500h6M10 2.500v6.500L3.900 19a1.700 1.700 0 0 0 1.500 2.500h13.200A1.700 1.700 0 0 0 20.100 19L14 9V2.500", 2.2) + '<path fill="{c}" d="M7.500 15h9l2.800 5H4.700z"/>',
    "robot": '<path fill="{c}" d="M11 4.500V2h2v2.500h5a3 3 0 0 1 3 3V18a3 3 0 0 1-3 3H6a3 3 0 0 1-3-3V7.500a3 3 0 0 1 3-3z"/><circle fill="{k}" cx="8.300" cy="11" r="1.900"/><circle fill="{k}" cx="15.700" cy="11" r="1.900"/>' + line("M8.500 16.500h7", 1.8),
    "chip": '<rect fill="{c}" x="5" y="5" width="14" height="14" rx="2"/><rect fill="{k}" x="9" y="9" width="6" height="6" rx="1"/>' + draw("M9 2v3M15 2v3M9 19v3M15 19v3M2 9h3M2 15h3M19 9h3M19 15h3", 1.8),
    "cube": '<path fill="{c}" d="M12 1.200 21.500 6.600v10.800L12 22.800 2.500 17.400V6.600z"/>' + line("M3 7l9 5.200L21 7M12 12.200V22", 1.8),
    "shader": '<circle fill="{c}" cx="12" cy="12" r="10.300"/><path fill="{k}" opacity=".45" d="M13.500 1.800a10.300 10.300 0 1 1-11 14.200 11.500 11.500 0 0 0 11-14.200z"/>',
    "globe": '<circle fill="{c}" cx="12" cy="12" r="10.300"/>' + line("M2 12h20M12 2c-5.200 5.500-5.200 14.500 0 20M12 2c5.200 5.500 5.200 14.500 0 20", 1.6),
    "check": '<path fill="{c}" d="M12 1.200 21 4.600v6.900c0 5.600-3.800 9.500-9 11.300-5.200-1.800-9-5.700-9-11.300V4.600z"/>' + line("m7.500 12 3.200 3.200 5.800-6.200", 2.6),
    "openjdk": draw("M3.500 9h13v6a5.500 5.500 0 0 1-5.500 5.500H9A5.500 5.500 0 0 1 3.500 15zM16.500 10.500H18a3 3 0 0 1 0 6h-1.800M7.500 2.500v2.700M12.500 2.500v2.700", 2.4),   # a cup
}
LETTERS = dict(r="M7 19V5h6a4 4 0 0 1 0 8H7M12.500 13l5 6", zig="M6.500 5h11L6.500 19h11", groovy="M17.300 7.400A7 7 0 1 0 19 12.500H13", vue="M5.500 5.500 12 18.500l6.500-13", sass="M17 7.800C16.300 6 14.300 5 12 5 9 5 7 6.500 7 8.500 7 13 17 11 17 15.500c0 2-2 3.500-5 3.500-2.500 0-4.600-1.100-5.300-3",
               csharp="M11 8.200a4.700 4.700 0 1 0 0 7.600M15.700 7.500l-1.200 9M19.700 7.500l-1.200 9M13.200 10.500h7.300M12.800 13.700h7.300", autohotkey="M5.500 19 12 5l6.500 14M8 14.500h8", heroku="M7 5v14M17 5v14M7 12h10")

# icon: (shape, letter or logo, colour, extensions, exact file names). A name that ends with .* stands for that name with every ending a config can have
CONFIG = "js cjs mjs ts cts mts json jsonc json5 yaml yml toml".split()
FILES = {
    "ts": ("typescript", "blue", "ts mts cts", ""), "dts": ("typescript", "grey", "d.ts d.mts d.cts tsbuildinfo", ""), "tsconfig": ("typescript", "sky", "", "tsconfig.json tsconfig.base.json tsconfig.build.json tsconfig.node.json tsconfig.app.json tsconfig.lib.json tsconfig.spec.json tsconfig.test.json tsconfig.eslint.json"),
    "tsx": ("react", "sky", "tsx", ""), "jsx": ("react", "yellow", "jsx", ""), "js": ("javascript", "yellow", "js mjs cjs", "jsconfig.json"),
    "test": ("flask", "sage", " ".join(f"{k}.{e}" for k in ("test", "spec") for e in ("ts", "tsx", "js", "jsx", "mjs", "cjs", "mts", "cts")) + " e2e.ts e2e-spec.ts snap exs feature", ".rspec"),
    "json": ("braces", "yellow", "json jsonc json5 jsonl ndjson jsonld geojson har webmanifest", ""), "yaml": ("gear", "red", "yml yaml", ""), "config": ("gear", "grey", "toml ini cfg conf cnf config properties plist xcconfig entitlements service desktop", ".editorconfig .npmrc .tool-versions .yardopts makefile gnumakefile justfile .justfile taskfile.yml taskfile.yaml tauri.conf.json .browserslistrc browserslist .watchmanconfig"),
    "map": ("braces", "grey", "map", ""), "proto": ("braces", "sage", "proto fbs avsc thrift capnp", "buf.yaml buf.gen.yaml"), "node": ("nodedotjs", "green", "node", ".nvmrc .node-version nodemon.json"),
    "md": ("markdown", "sky", "md markdown rdoc rst adoc", ""), "mdx": ("mdx", "orange", "mdx mdoc", ""), "readme": ("readme", "paper", "", "readme.md readme readme.txt readme.markdown readme.rdoc readme.rst"),
    "changelog": ("text", "yellow", "", "changelog.md changelog changelog.txt changes.md changes history.md releases.md"), "contributing": ("text", "sage", "", "contributing.md contributing code_of_conduct.md authors authors.md contributors.md support.md"), "todo": ("check", "yellow", "todo", "todo.md todo roadmap.md"), "security": ("check", "red", "", "security.md security.txt"),
    "claude": ("claude", "orange", "", "claude.md claude.local.md .mcp.json"), "agents": ("robot", "sage", "", "agents.md skill.md llms.txt llms-full.txt"), "gemini": ("googlegemini", "sky", "", "gemini.md .geminiignore .aiexclude"), "cursor": ("cursor", "paper", "mdc", ".cursorrules .cursorignore .cursorindexingignore"), "robots": ("robot", "grey", "", "robots.txt humans.txt"),
    "license": ("seal", "yellow", "", "license license.md license.txt licence licence.md copying notice unlicense"), "cert": ("seal", "sage", "crt cer der p7b csr pub gpg asc sig", ""), "env": ("secret", "yellow", "env pem p8 p12 pfx keystore jks", ".env .env.local .env.example .env.sample .env.template .env.defaults .env.prod .env.production .env.production.local .env.development .env.development.local .env.dev .env.test .env.test.local .env.staging .envrc"),
    "lock": ("lock", "grey", "lock", "package-lock.json npm-shrinkwrap.json pnpm-lock.yaml yarn.lock bun.lockb bun.lock cargo.lock gemfile.lock podfile.lock composer.lock migration_lock.toml pipfile.lock flake.lock package.resolved .terraform.lock.hcl gradle.lockfile"),
    "html": ("html5", "orange", "html htm xhtml erb eex heex leex", ""), "css": ("css", "blue", "css", ""), "sass": ("sass", "blush", "scss sass", ""), "less": ("less", "blue", "less", ""), "stylus": ("stylus", "sage", "styl", ""), "postcss": ("postcss", "orange", "pcss postcss", "postcss.config.* .postcssrc .postcssrc.*"), "tailwind": ("tailwindcss", "sky", "", "tailwind.config.*"), "unocss": ("unocss", "grey", "", "uno.config.* unocss.config.*"),
    "pug": ("pug", "brick", "pug jade", ""), "handlebars": ("handlebarsdotjs", "orange", "hbs handlebars mustache", ""), "ejs": ("ejs", "yellow", "ejs", ""), "jinja": ("jinja", "red", "jinja jinja2 j2 njk twig liquid", ""),
    "xml": ("tag", "orange", "xml xsd xsl xslt dtd storyboard xib xaml resx", ""), "svg": ("svg", "yellow", "svg", ""), "sql": ("data", "sky", "sql db sqlite sqlite3 db3 duckdb dump mdb", ""), "model": ("data", "blush", "parquet arrow feather pkl pickle npy npz h5 hdf5 onnx safetensors gguf pt pth ckpt", ""), "prisma": ("prisma", "green", "prisma", "prisma.config.*"), "graphql": ("graphql", "blush", "graphql gql", ".graphqlrc .graphqlrc.* graphql.config.* codegen.ts codegen.yml"), "drizzle": ("drizzle", "sage", "", "drizzle.config.*"),
    "i18n": ("globe", "sage", "strings stringsdict xcstrings po pot mo xlf xliff arb ftl", ""), "shader": ("shader", "blush", "glsl hlsl wgsl vert frag geom comp tesc tese metal shader cginc fx", ""), "3d": ("cube", "sky", "glb gltf obj fbx stl usdz usd dae 3ds step stp ply", ""), "blender": ("blender", "orange", "blend blend1", ""), "godot": ("godotengine", "blue", "gd tscn tres godot gdshader", ""),
    "shell": ("shell", "green", "sh bash zsh fish command bat cmd ksh nu", ".zshrc .bashrc .zprofile .zshenv .bash_profile .profile .bash_aliases .aliases"), "powershell": ("shell", "blue", "ps1 psm1 psd1", ""), "vim": ("vim", "green", "vim", ".vimrc .gvimrc .ideavimrc"),
    "docker": ("docker", "blue", "dockerfile", "dockerfile .dockerignore docker-compose.yml docker-compose.yaml docker-compose.dev.yml docker-compose.prod.yml docker-compose.override.yml compose.yml compose.yaml containerfile docker-bake.hcl"), "terraform": ("terraform", "blue", "tf tfvars tfstate hcl tofu", ""), "kubernetes": ("kubernetes", "blue", "", "k8s.yml k8s.yaml kustomization.yaml kustomization.yml skaffold.yaml"), "helm": ("helm", "sky", "", "chart.yaml chart.lock values.yaml .helmignore helmfile.yaml"), "ansible": ("ansible", "paper", "", "ansible.cfg playbook.yml playbook.yaml site.yml"), "vagrant": ("vagrant", "blue", "", "vagrantfile"), "pulumi": ("pulumi", "blush", "", "pulumi.yaml pulumi.yml"),
    "py": ("python", "blue", "py pyi pyc pyw pyx pxd", "requirements.txt requirements-dev.txt pyproject.toml pipfile setup.cfg .python-version tox.ini manifest.in environment.yml"), "ipynb": ("jupyter", "orange", "ipynb", ""), "poetry": ("poetry", "blue", "", "poetry.lock poetry.toml"), "uv": ("uv", "blush", "", "uv.lock uv.toml"), "ruff": ("ruff", "yellow", "", "ruff.toml .ruff.toml"), "pytest": ("pytest", "sky", "", "pytest.ini conftest.py"), "django": ("django", "green", "", "manage.py"),
    "swift": ("swift", "orange", "swift swiftinterface playground", "package.swift .swiftlint.yml .swiftformat .swift-version"), "xcode": ("xcode", "blue", "pbxproj xcscheme xcworkspacedata xcprivacy xctestplan modulemap", ""), "kotlin": ("kotlin", "blush", "kt kts", ""), "java": ("openjdk", "red", "java jar class war jsp", "pom.xml"),
    "gradle": ("gradle", "sage", "gradle gradle.kts", "gradlew gradlew.bat gradle.properties gradle-wrapper.properties"), "groovy": ("groovy", "sky", "groovy gvy", "jenkinsfile"), "scala": ("scala", "red", "scala sc sbt", ""), "clojure": ("clojure", "green", "clj cljs cljc edn", ""), "android": ("android", "sage", "apk aab dex aar", "androidmanifest.xml"),
    "go": ("go", "sky", "go", "go.mod go.sum go.work go.work.sum"), "rust": ("rust", "brick", "rs", "cargo.toml rustfmt.toml .rustfmt.toml clippy.toml rust-toolchain rust-toolchain.toml"), "zig": ("zig", "orange", "zig zon", ""), "nim": ("nim", "yellow", "nim nims nimble", ""), "crystal": ("crystal", "paper", "cr", ""), "c": ("c", "blue", "c m", ""), "h": ("c", "grey", "h hpp hh hxx", ""), "cpp": ("cplusplus", "blue", "cc cpp cxx mm ino", ""), "cmake": ("cmake", "red", "cmake", "cmakelists.txt cmakepresets.json"), "asm": ("chip", "sage", "asm s nasm", ""), "fortran": ("fortran", "blush", "f f90 f95 f03 for", ""),
    "csharp": ("csharp", "green", "cs csx cshtml razor", ""), "fsharp": ("fsharp", "sky", "fs fsi fsx", ""), "dotnet": ("dotnet", "blush", "csproj fsproj vbproj sln slnx slnf vb nupkg nuspec", "nuget.config global.json directory.build.props directory.packages.props"),
    "haskell": ("haskell", "blush", "hs lhs cabal", "cabal.project stack.yaml"), "ocaml": ("ocaml", "orange", "ml mli opam", "dune dune-project"), "elm": ("elm", "sky", "elm", "elm.json"), "erlang": ("erlang", "red", "erl hrl", "rebar.config"), "elixir": ("elixir", "blush", "ex elixir", "mix.exs config.exs runtime.exs dev.exs prod.exs .formatter.exs .credo.exs"), "nix": ("nixos", "sky", "nix", ""),
    "r": ("r", "blue", "r rmd rproj qmd", ".rprofile"), "julia": ("julia", "blush", "jl", ""), "perl": ("perl", "sky", "pl pm raku", ""), "latex": ("latex", "sage", "tex latex cls sty bib ltx typ", ""), "solidity": ("solidity", "grey", "sol", ""), "coffee": ("coffeescript", "brick", "coffee", ""), "autohotkey": ("autohotkey", "green", "ahk", ""),
    "ruby": ("ruby", "red", "rb rbs rbi rake ru podspec", "rakefile podfile fastfile appfile matchfile brewfile .ruby-version"), "gem": ("rubygems", "red", "gem gemspec", "gemfile"), "php": ("php", "blue", "php blade.php phtml", "composer.json phpunit.xml"), "laravel": ("laravel", "red", "", "artisan"), "dart": ("dart", "sky", "dart", "analysis_options.yaml"), "flutter": ("flutter", "sky", "", "pubspec.yaml .metadata"), "lua": ("lua", "blue", "lua luau", ".luarc.json stylua.toml .luacheckrc"),
    "vue": ("vue", "green", "vue", "vue.config.*"), "nuxt": ("nuxt", "green", "", "nuxt.config.* .nuxtrc .nuxtignore"), "svelte": ("svelte", "orange", "svelte svelte.ts svelte.js", "svelte.config.*"), "astro": ("astro", "blush", "astro", "astro.config.*"), "angular": ("angular", "red", "component.ts", "angular.json .angular-cli.json"), "nest": ("nestjs", "red", "", "nest-cli.json"), "remix": ("remix", "paper", "", "remix.config.*"), "gatsby": ("gatsby", "blush", "", "gatsby-config.* gatsby-node.* gatsby-browser.* gatsby-ssr.*"), "wasm": ("webassembly", "blue", "wasm wat", ""),
    "npm": ("npm", "red", "", "package.json .npmignore"), "pnpm": ("pnpm", "yellow", "", "pnpm-workspace.yaml .pnpmfile.cjs"), "yarn": ("yarn", "sky", "", ".yarnrc.yml .yarnrc"), "bun": ("bun", "paper", "", "bunfig.toml"), "deno": ("deno", "paper", "", "deno.json deno.jsonc deno.lock"),
    "next": ("nextdotjs", "paper", "", "next.config.* next-env.d.ts"), "vite": ("vite", "yellow", "", "vite.config.*"), "vitest": ("vitest", "sage", "", "vitest.config.* vitest.workspace.* vitest.setup.ts"), "jest": ("jest", "red", "", "jest.config.* jest.setup.js jest.setup.ts"), "playwright": ("flask", "green", "", "playwright.config.*"), "cypress": ("cypress", "sage", "cy.ts cy.tsx cy.js cy.jsx", "cypress.config.* cypress.json"), "mocha": ("mocha", "brick", "", ".mocharc.*"),
    "webpack": ("cube", "blue", "", "webpack.config.* webpack.common.* webpack.dev.* webpack.prod.*"), "rollup": ("rollupdotjs", "red", "", "rollup.config.* rolldown.config.*"), "babel": ("babel", "yellow", "", ".babelrc .babelrc.* babel.config.*"), "esbuild": ("esbuild", "yellow", "", "esbuild.config.* esbuild.js esbuild.mjs"), "gulp": ("gulp", "red", "", "gulpfile.*"), "bazel": ("bazel", "green", "bazel bzl", ".bazelrc .bazelversion"), "lerna": ("lerna", "paper", "", "lerna.json"), "nx": ("nx", "blue", "", "nx.json .nxignore"), "turbo": ("turborepo", "red", "", "turbo.json turbo.jsonc"),
    "eslint": ("eslint", "blue", "", "eslint.config.* .eslintrc .eslintrc.* .eslintignore"), "prettier": ("prettier", "blush", "", ".prettierrc .prettierignore .prettierrc.* prettier.config.*"), "biome": ("biome", "sky", "", "biome.json biome.jsonc"), "stylelint": ("stylelint", "paper", "", ".stylelintrc .stylelintrc.* .stylelintignore stylelint.config.*"), "linter": ("check", "sage", "", "commitlint.config.* .commitlintrc .commitlintrc.* .lintstagedrc .lintstagedrc.* lint-staged.config.* lefthook.yml .pre-commit-config.yaml .markdownlint.json .markdownlint.jsonc .markdownlint.yaml knip.json knip.ts .oxlintrc.json .shellcheckrc .golangci.yml"), "rubocop": ("check", "red", "", ".rubocop.yml .rubocop_todo.yml"),
    "vercel": ("vercel", "paper", "vercelignore", "vercel.json vercel.ts .vercelignore"), "netlify": ("netlify", "sky", "", "netlify.toml _redirects _headers"), "cloudflare": ("cloudflare", "orange", "", "wrangler.toml wrangler.json wrangler.jsonc"), "fly": ("flydotio", "blush", "", "fly.toml"), "railway": ("railway", "paper", "", "railway.json railway.toml"), "heroku": ("heroku", "blush", "", "procfile"),
    "expo": ("expo", "paper", "", "eas.json app.json app.config.js app.config.ts metro.config.js metro.config.ts .easignore"), "electron": ("electron", "sky", "", "electron-builder.* electron.vite.config.* forge.config.*"), "capacitor": ("capacitor", "sky", "", "capacitor.config.*"), "ionic": ("ionic", "blue", "", "ionic.config.json"),
    "shadcn": ("shadcnui", "paper", "", "components.json"), "storybook": ("storybook", "red", "stories.tsx stories.ts stories.jsx stories.js stories.mdx", ""), "openapi": ("openapiinitiative", "green", "", "openapi.json openapi.yaml openapi.yml"), "swagger": ("swagger", "sage", "", "swagger.json swagger.yaml swagger.yml"), "sentry": ("sentry", "blush", "", "sentry.client.config.* sentry.server.config.* sentry.edge.config.* sentry.properties .sentryclirc"), "codecov": ("codecov", "blush", "", "codecov.yml .codecov.yml codecov.yaml"), "renovate": ("renovate", "sky", "", "renovate.json renovate.json5 .renovaterc .renovaterc.json"),
    "git": ("git", "brick", "patch diff", ".gitignore .gitattributes .gitmodules .gitkeep .gitconfig .git-blame-ignore-revs .mailmap"), "github": ("github", "paper", "", "codeowners funding.yml dependabot.yml pull_request_template.md"), "gitlab": ("gitlab", "orange", "", ".gitlab-ci.yml"), "travis": ("travisci", "red", "", ".travis.yml"), "vscode": ("gear", "blue", "code-workspace code-snippets", ".vscodeignore launch.json tasks.json extensions.json"),
    "nginx": ("nginx", "green", "", "nginx.conf"), "supabase": ("supabase", "green", "", "supabase.ts supabase.js"), "firebase": ("firebase", "yellow", "", "firebase.json .firebaserc firestore.rules storage.rules firestore.indexes.json google-services.json googleservice-info.plist"),
    "figma": ("figma", "red", "fig", ""), "sketch": ("sketch", "yellow", "sketch", ""), "excalidraw": ("excalidraw", "blush", "excalidraw", ""), "mermaid": ("mermaid", "blush", "mmd mermaid", ""),
    "sheet": ("table", "green", "xlsx xls xlsm csv tsv numbers ods", ""), "word": ("text", "blue", "doc docx pages rtf odt epub", ""), "slides": ("text", "orange", "ppt pptx key odp", ""), "pdf": ("text", "red", "pdf", ""), "txt": ("text", "grey", "txt log", ""), "subtitles": ("subtitles", "sage", "srt vtt ass ssa", ""),
    "image": ("image", "blush", "png jpg jpeg webp gif ico icns avif heic heif bmp tiff tif jxl raw cr2 nef dng xcf psd psb ai eps", ""), "video": ("video", "red", "mp4 mov mkv webm avi m4v flv ogv wmv 3gp", ""), "audio": ("audio", "yellow", "wav mp3 m4a aac flac ogg opus aiff aif caf mid midi", ""), "font": ("font", "paper", "ttf otf woff woff2 eot otc ttc", ""),
    "archive": ("archive", "sky", "zip gz tar tgz rar 7z dmg vsix bundle xz bz2 zst iso pkg deb rpm whl egg", ""), "binary": ("chip", "grey", "o so dylib a bin beam rlib rmeta exe dll pcm msi dat hex dia swiftmodule swiftdoc swiftdeps swiftsourceinfo nib car", ""), "file": ("page", "grey", "", ""),
}
LANGS = dict(typescript="ts", typescriptreact="tsx", javascript="js", javascriptreact="jsx", json="json", jsonc="json", jsonl="json", yaml="yaml", markdown="md", mdx="mdx", html="html", css="css", scss="sass", sass="sass", less="less", stylus="stylus", xml="xml", xsl="xml", sql="sql", shellscript="shell", bat="shell", powershell="powershell", dockerfile="docker", dockercompose="docker", python="py", swift="swift", kotlin="kotlin", java="java", scala="scala", groovy="groovy", clojure="clojure",
             go="go", rust="rust", zig="zig", nim="nim", c="c", cpp="cpp", csharp="csharp", fsharp="fsharp", vb="dotnet", razor="csharp", ruby="ruby", php="php", perl="perl", r="r", julia="julia", lua="lua", dart="dart", elixir="elixir", erlang="erlang", haskell="haskell", ocaml="ocaml", elm="elm", nix="nix", coffeescript="coffee", latex="latex", tex="latex", bibtex="latex", solidity="solidity", vue="vue", svelte="svelte", astro="astro", graphql="graphql", prisma="prisma", terraform="terraform", hcl="terraform",
             handlebars="handlebars", jade="pug", jinja="jinja", twig="jinja", hlsl="shader", glsl="shader", wgsl="shader", shaderlab="shader", proto3="proto", proto="proto", viml="vim", cmake="cmake", ignore="git", diff="git", toml="config", dotenv="env", makefile="config", ini="config", properties="config", plaintext="txt", log="txt") | {"git-commit": "git", "git-rebase": "git", "objective-c": "c", "objective-cpp": "cpp", "pip-requirements": "py"}

# kind of folder: names
FOLDERS = {
    "folder": "",
    "code": "src app lib core sources internal pkg packages apps code cmd modules module main frontend client web mobile desktop ios android macos windows linux java kotlin swift python js ts javascript typescript",
    "ui": "components component ui sections view views pages page layout layouts widget widgets features screens styles theme themes style css scss sass stylesheets blocks templates template partials dashboard",
    "docs": "docs doc content blog legal documentation guides guide references reference articles posts wiki notes i18n locales locale lang translations",
    "tests": "test tests __tests__ spec specs e2e fixtures examples example testing mocks __mocks__ __snapshots__ snapshots integration unit cypress playwright samples sample demo demos benchmarks benchmark",
    "media": "public assets images image img static media screenshots icons fonts audio video videos pic photos pics resources res sounds sfx music graphics svg textures thumbnails drawable",
    "tools": "scripts script bin tools .github workflows ci infra terraform deploy plugins docker .claude .vscode .cursor .claude-plugin skills config configs .config settings .husky .circleci .gitlab .devcontainer k8s kubernetes helm charts ansible agents prompts .agents .codex .gemini issue_template tooling",
    "shared": "utils util hooks helpers shared common types typings @types interfaces constants context contexts providers store stores redux functions composables mixins include includes",
    "server": "api server db database prisma data model models schema schemas migrations auth mcp routes services backend controllers controller middleware middlewares handlers repositories entities dto domain graphql trpc lambda jobs workers queues events supabase",
    "quiet": "node_modules dist build out .next .turbo cache .cache .git coverage vendor tmp temp logs .gstack target pods obj .idea .gradle .venv venv __pycache__ .pytest_cache .mypy_cache .ruff_cache .vercel .netlify .expo .nuxt .output .svelte-kit .astro .dart_tool deriveddata .build .mix ebin deps archive archives backup backups bower_components .terraform",
}

NUMBER = r"[-+]?(?:\d+\.?\d*|\.\d+)(?:e[-+]?\d+)?"
ARC = re.compile(rf"\s*,?\s*({NUMBER})\s*,?\s*({NUMBER})\s*,?\s*({NUMBER})\s*,?\s*([01])\s*,?\s*([01])\s*,?\s*({NUMBER})\s*,?\s*({NUMBER})")
def arcs(d):   # logos write arcs as short as they can ("a1 1 0 01.5.5"), and macOS, which draws them in the Themes app, can't read that
    return re.sub(r"([aA])([^a-zA-Z]+)", lambda m: m[1] + ARC.sub(lambda n: " " + " ".join(n.groups()), m[2]).strip(), d)
assert arcs("M1 2a1 1 0 01.5.5 1-1 0 10-2 3z") == "M1 2a1 1 0 0 1 .5 .5 1 -1 0 1 0 -2 3z"
def svg(body): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-1 -1 26 26">{body}</svg>'
def make(name):
    look = runpy.run_path(str(themes / name / "icons/files.py"), dict(line=line, draw=draw))
    letter = look.get("letter", lambda d: '<rect fill="{c}" x="1" y="1" width="22" height="22" rx="4"/>' + line(d, 2.8))
    C, CUT, shapes, logo = look["C"], look["CUT"], SHAPES | {k: letter(d) for k, d in LETTERS.items()} | look["SHAPES"], look.get("logo", lambda d, art: f'<path fill="{{c}}" d="{d}"/>')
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
        drawing = shapes[art] if art in shapes else logo(arcs(re.search(r'<path d="([^"]+)"', (here / f"logos/{art}.svg").read_text()).group(1)), art)
        put(icon, [drawing.replace("{c}", C[color][i]).replace("{k}", CUT[i]) for i in (0, 1)])
        for e in exts.split(): link("fileExtensions", e, icon)
        for n in names.split():
            for full in [n[:-1] + e for e in CONFIG] if n.endswith(".*") else [n]: link("fileNames", full, icon)
    for kind, names in FOLDERS.items():
        for tail, is_open in (("", False), ("-open", True)): put(kind + tail, [look["folder"](kind, is_open, i) for i in (0, 1)])
        for n in names.split(): link("folderNames", n, kind); link("folderNamesExpanded", n, kind + "-open")
    light["languageIds"] = {k: v + "-light" for k, v in LANGS.items()}
    theme["light"] = {"file": "file-light", "folder": "folder-light", "folderExpanded": "folder-open-light", **light}
    target.write_text(json.dumps(theme, indent=1))
    print(f"{name}: {len(FILES)} file icons and {len(FOLDERS)} kinds of folder, covering {len(theme['fileExtensions'])} extensions, {len(theme['fileNames'])} file names, {len(theme['folderNames'])} folder names")

assert set(LANGS.values()) <= set(FILES)
if __name__ == "__main__":
    for name in sys.argv[1:] or sorted(p.parent.parent.name for p in themes.glob("*/icons/files.py")): make(name)
