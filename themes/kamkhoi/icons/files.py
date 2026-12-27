"""Kamkhoi's VS Code file icons: every language is a tag with a pup's ears, and in every folder sits the pup. Only its ears show until you open it. Read by shared/vscode/fileicons.py."""
C = dict(green=("#63A287", "#3A7F65"), yellow=("#DDB368", "#94702A"), red=("#D67F73", "#A95649"), blue=("#7E9CCB", "#47689C"), sky=("#8FBACD", "#3D7B91"),
         sage=("#A3B98B", "#637A45"), blush=("#E0AFAA", "#A8646A"), brick=("#C08D65", "#93613A"), paper=("#DCCFAE", "#82724A"), grey=("#94939F", "#78736C"), orange=("#E5A06B", "#A9622C"))
CUT = ("#17181D", "#FAF6EC")   # details cut out of a shape
COAT, FUR, NOSE = ("#737A8C", "#424754"), ("#EFE6D3", "#FFFBF2"), ("#23252D", "#2A2E35")

ears = lambda c: f'<path fill="{c}" stroke="{c}" stroke-width="3" stroke-linejoin="round" d="M4.300 9 5.500 2.200 9.300 5.500V9zM19.700 9 18.500 2.200 14.700 5.500V9z"/>'
tag = lambda inside: ears("{c}") + '<rect fill="{c}" x=".8" y="5.300" width="22.400" height="17.900" rx="4.600"/>' + inside
letters = lambda d, w=2.3: tag(line(d, w))
letter = lambda d: tag(f'<g transform="translate(2.880 5.180) scale(.76)">{line(d, 3)}</g>')
paw = lambda x, y, s: f'<g transform="translate({x} {y}) scale({s})"><circle cx="-3.500" cy="0" r="1.300"/><circle cx="-1.250" cy="-1.900" r="1.450"/><circle cx="1.250" cy="-1.900" r="1.450"/><circle cx="3.500" cy="0" r="1.300"/><path d="M0 .3c1.600 0 3.100 2.300 3.100 3.600 0 1.400-1.500 1.300-3.100 1.300s-3.100.1-3.100-1.300C-3.100 2.600-1.600.3 0 .3z"/></g>'
M, S = "M4.500 18.200V11.200l3.100 3.900 3.100-3.900v7", "c-.5-1.100-1.500-1.600-2.700-1.600-1.500 0-2.600.8-2.600 2 0 2.900 5.500 1.400 5.500 4.300 0 1.300-1.200 2.100-2.800 2.100-1.400 0-2.500-.6-3-1.800"
SHAPES = {
    "typescript": letters("M4.700 11h6.400M7.900 11v7.200M19 12.500" + S), "javascript": letters("M9.300 11v5c0 1.500-.8 2.300-2.100 2.300-1.100 0-1.900-.6-2.200-1.700M18.500 12.500" + S),
    "css": letters("M10.300 10.300 8.800 18.700M15.200 10.300l-1.500 8.400M6.800 12.800h11M6.200 16.200h11", 1.9), "webassembly": letters("m4 11.200 1.700 7 2.100-6 2.100 6 1.700-7M13.600 18.200l2.900-7 2.900 7M14.600 16h3.800", 1.9),
    "markdown": letters(M + "M16.700 11.200v6.500M13.900 15.300l2.800 2.800 2.800-2.800", 2.1), "mdx": letters(M + "M14 12.300l5.200 5.900M19.200 12.300 14 18.200", 2.1),
    "go": letters("M10.700 12.600a3.300 3.500 0 1 0 .3 3.300v-1H8.300M16.700 11.200a3 3.500 0 1 0 .01 0", 2.1), "openjdk": letters("M7 10.700h8.500v4a3.500 3.500 0 0 1-3.500 3.500h-1.500A3.500 3.500 0 0 1 7 14.700zM15.500 11.700h1.300a1.600 1.600 0 0 1 0 3.200h-1.300", 2),
    "robot": tag('<circle fill="{k}" cx="7.600" cy="12.500" r="1.700"/><circle fill="{k}" cx="16.400" cy="12.500" r="1.700"/><path fill="{k}" d="M9.600 15.200h4.800c.6 0 .9.7.5 1.200l-2 2.200a1.200 1.200 0 0 1-1.800 0l-2-2.200c-.4-.5-.1-1.200.5-1.200z"/>'),   # its own face
    "page": '<path fill="{c}" d="M5 1.500h9.500L20 7v13.500a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-17a2 2 0 0 1 2-2z"/><path fill="{k}" opacity=".45" d="M14.500 1.500 20 7h-5.500z"/><g fill="{k}">' + paw(11.5, 14, 1.1) + "</g>",
    "readme": '<path fill="{c}" stroke="{c}" stroke-width="1.600" stroke-linejoin="round" d="M12 2.300 22.500 11H20v10.500H4V11H1.500z"/><path fill="{k}" d="M7.700 22.300v-5.500a4.300 4.300 0 0 1 8.600 0v5.500z"/>',   # the dog house
    "secret": draw("M3.500 4.500C4 13 20 13 20.500 4.500", 3) + '<circle fill="{c}" cx="12" cy="16.500" r="6"/><path fill="{k}" d="M12 13.200a1.800 1.800 0 0 1 .9 3.350l.5 3.150h-2.800l.5-3.150a1.800 1.800 0 0 1 .9-3.350z"/>',   # what hangs on the collar
    "archive": '<path fill="{c}" d="M5 11h14l3.300 8.700A2 2 0 0 1 20.400 22.300H3.600A2 2 0 0 1 1.700 19.700z"/><circle fill="{c}" cx="8" cy="7.600" r="2.500"/><circle fill="{c}" cx="13" cy="5.300" r="2.500"/><circle fill="{c}" cx="16.300" cy="8.300" r="2"/>' + line("M8.500 16.700h7", 2.6),   # a full bowl
    "chip": '<path fill="{c}" transform="rotate(-38 12 12)" d="M6.500 9.300h11a3.300 3.300 0 1 1 4.700 2.700 3.300 3.300 0 1 1-4.700 2.700h-11A3.300 3.300 0 1 1 1.800 12a3.300 3.300 0 1 1 4.700-2.700z"/>',   # a bone
}
BACK = dict(swift='<rect fill="{k}" x="1" y="1" width="22" height="22" rx="6"/>', npm='<rect fill="{k}" x="1" y="1" width="22" height="22"/>', nextdotjs='<circle fill="{k}" cx="12" cy="12" r="11.800"/>', yarn='<circle fill="{k}" cx="12" cy="12" r="11.800"/>', ruff='<rect fill="{k}" x="1" y="1" width="22" height="22" rx="3"/>')
def logo(d, art):   # cut out of the tag. A logo that is itself a filled square or circle becomes one with the tag, so that only what is in it shows
    s = {"react": .7, "graphql": .66, "jest": .66, "figma": .66, "firebase": .64, "swift": .74, "npm": .74, "nextdotjs": .74, "yarn": .74, "ruff": .74}.get(art, .58)
    return tag(f'<g transform="translate({12 - 12 * s:.2f} {14.300 - 12 * s:.2f}) scale({s})">{BACK.get(art, "")}<path fill="{{{"c" if art in BACK else "k"}}}" d="{d}"/></g>')

pen = lambda d: f'<path fill="none" stroke="{{k}}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="{d}"/>'
KINDS = dict(   # kind of folder: colour, and what is on the front, around the middle
    folder=("green", paw(0, -.8, 1.15)), code=("orange", pen("m-3-3-3 3 3 3M3-3l3 3-3 3")), ui=("sky", '<path d="M-5.700-4.200h4.700v8.400h-4.700zM.8-4.200h4.900V-.7H.8zM.8.900h4.900v3.300H.8z"/>'), docs=("paper", pen("M-5-3H5M-5 0H5M-5 3h5")), tests=("sage", pen("m-4.300.2 3 2.800 5.600-6")),
    media=("blush", '<circle cx="-3.500" cy="-2.300" r="1.600"/><path d="m-6 4 4.200-4.200L.4 2 3-1.500 6.200 4z"/>'), tools=("brick", pen("M-2.800-2.800 2.800 2.800") + '<circle cx="-3.600" cy="-1.600" r="1.500"/><circle cx="-1.600" cy="-3.600" r="1.500"/><circle cx="3.600" cy="1.600" r="1.500"/><circle cx="1.600" cy="3.600" r="1.500"/>'),
    shared=("red", pen("M-2 0h4") + '<circle cx="-4" cy="0" r="2.500"/><circle cx="4" cy="0" r="2.500"/>'), server=("blue", pen("M-1.500-2.200H5M-1.500 2.200H5") + '<circle cx="-4.500" cy="-2.200" r="1.300"/><circle cx="-4.500" cy="2.200" r="1.300"/>'), quiet=("grey", pen("M-2.600-3h5.200l-5.200 6h5.200")))

def folder(kind, is_open, i):
    (color, sign), coat = KINDS[kind], COAT[i]
    eye = lambda x: f'<circle fill="{NOSE[i]}" cx="{x}" cy="7.900" r="1.250"/>'
    pup = ears(coat) if not is_open else (ears(coat) + f'<path fill="{coat}" d="M2.800 13V7.500C3.500 4.800 7.500 4 12 4s8.500.8 9.200 3.500V13z"/>'   # up it comes
        f'<path fill="{FUR[i]}" d="M4.800 13c-.8-3.700.3-7 3-7 1.900 0 3 1.100 3.400 3.300h1.600C13.200 7.100 14.300 6 16.200 6c2.700 0 3.800 3.300 3 7z"/>' + eye(8) + eye(16) + f'<path fill="{NOSE[i]}" d="M10.500 9.700h3c.8 0 1.100.8.6 1.300L12 13l-2.100-2c-.5-.5-.2-1.300.6-1.300z"/>')
    top = 12.3 if is_open else 7.2
    return pup + f'<rect fill="{C[color][i]}" x=".8" y="{top}" width="22.400" height="{22.8 - top:.1f}" rx="2"/><g fill="{CUT[i]}" transform="translate(12 {(top + 22.8) / 2:.2f}) scale({.8 if is_open else 1})">' + sign.replace("{k}", CUT[i]) + "</g>"
