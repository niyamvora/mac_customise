"""Kamakura's VS Code file icons: soft colours from the painting, a station sign for the readme, a level crossing for secrets, and folders painted like the barriers. Read by shared/vscode/fileicons.py."""
C = dict(green=("#5B9C7A", "#3A7B5B"), yellow=("#D7AB5E", "#9F7028"), red=("#D1766E", "#AF574D"), blue=("#7594CD", "#46659E"), sky=("#8EBED5", "#417E92"),
         sage=("#9BBF8E", "#5E7B52"), blush=("#E3BCAD", "#A76C5C"), brick=("#BB7160", "#9D5544"), paper=("#DBD1B0", "#857450"), grey=("#8A93AD", "#7A756B"), orange=("#E2A27C", "#AC613C"))
CUT = ("#0A0E19", "#F8F1E3")   # details cut out of a shape

SHAPES = {
    "readme": '<rect fill="{c}" x="1" y="3" width="22" height="14" rx="2.500"/><path fill="#2F7D5B" d="M1 11.500h22V14.500a2.500 2.500 0 0 1-2.500 2.500h-17A2.500 2.500 0 0 1 1 14.500z"/>' + line("M6.500 7.300h11", 2.2) + '<path fill="{c}" d="M5 17h2.200v5H5zM16.800 17H19v5h-2.200z"/>',
    "secret": '<path fill="none" stroke="{c}" stroke-width="5" d="m2.500 5 19 14M21.500 5l-19 14"/><path fill="none" stroke="{k}" stroke-width="5" stroke-dasharray="1.500 4.200" stroke-dashoffset="-3.200" opacity=".85" d="m2.500 5 19 14M21.500 5l-19 14"/><circle fill="{c}" cx="12" cy="12" r="2.600"/>',
    "archive": '<path fill="{c}" d="M8 1.500h8l2.500 3v15l-2.500 3H8l-2.500-3v-15z"/>' + line("M5.500 6h13M5.500 18h13", 1.6),
}
KINDS = dict(folder=("green", "plain"), code=("yellow", "hazard"), ui=("sky", "plain"), docs=("paper", "plain"), tests=("sage", "plain"), media=("blush", "plain"), tools=("brick", "plain"), shared=("red", "barber"), server=("blue", "plain"), quiet=("grey", "plain"))   # colour and band

def folder(kind, is_open, i):
    color, band = KINDS[kind]
    c, k, cream = C[color][i], CUT[i], (C["paper"][0], "#FFF9EA")[i]
    if color == "paper": cream = C["green"][i]
    front = "M4.200 9.500h18.300a1 1 0 0 1 .97 1.260l-2.300 8.900A1.800 1.800 0 0 1 19.400 21H3.200a1.500 1.500 0 0 1-1.450-1.900l2.450-9.600z" if is_open else "M1.500 8.500h21v10.700A1.800 1.800 0 0 1 20.700 21H3.300a1.800 1.800 0 0 1-1.800-1.800z"
    y, h = 12.6, 3.6
    stripes = {"hazard": k, "barber": C["blue"][i]}.get(band)
    s = f'<clipPath id="f"><path d="{front}"/></clipPath><path fill="{c}" d="M1.500 5A1.800 1.800 0 0 1 3.300 3.200h5.200l2.200 2.600h9a1.800 1.800 0 0 1 1.800 1.800V19h-20z"/><path fill="{k}" opacity=".38" d="M1.500 5A1.800 1.800 0 0 1 3.300 3.200h5.200l2.200 2.600h9a1.800 1.800 0 0 1 1.800 1.800V19h-20z"/><path fill="{c}" d="{front}"/><g clip-path="url(#f)"><path fill="{cream if band != "hazard" else c}" d="M0 {y}h24v{h}H0z"/>'
    if stripes: s += "".join(f'<path fill="{stripes}" d="M{x} {y + h}l3.400-{h}h2.600l-3.400 {h}z"/>' for x in range(-3, 24, 5))
    return s + "</g>"
