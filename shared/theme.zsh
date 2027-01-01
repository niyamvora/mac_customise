# What every theme can do. A theme's own `theme` script goes to its folder, sets the names below, and then reads this file.
#   title       its name
#   about       what it is, in a few words
#   needs       the oldest macOS it runs on, and chip=arm64 if it needs an Apple chip
#   parts       what it switches, in this order. wallpaper, folders, widgets, apps and code are here; for any other part X it brings on-X and off-X
#   data        where its files go
#   app, id     only with widgets: the app that shows them, named like the folder in `data`, and its identifier
#   paintings   time=file.png@left,top,width (see wallpaper.swift), and blend: minutes in which one turns into the next
#   build       a function that makes everything in build/, with `pictures` for the wallpaper and the icons, `stills` for its paintings and `vsix` for VS Code
#   sources     only if needed: files outside the theme that build/ is also made from
#   leftovers   only if needed: a function that throws away what its parts keep for the next time
# An on-X or off-X that could not do it says why and sets stuck=1. One that changes what Finder shows sets stale=1.
set -e
shared=../../../shared; source $shared/code.zsh
# For all themes together: on/X names the theme that part X comes from, icons.txt lists what carries our icons, previous-wallpaper is your own from before,
# and wallpaper is a note about the one that is on, for whichever widgets are on: its theme, its file, and time=picture for each painting
state=~/Library/"Application Support"/mac_customise
yours=~/Pictures/Themes   # your own pictures, see themes/yours
theme=${PWD:h:t}
(( EUID )) || { echo "Run this without sudo. It asks for your password when it needs it."; exit 1 }

quiet() { "$@" 2> >(grep -v CoreSVG >&2) }   # macOS complains about one of the drawings, which comes out fine
compile() {   # program source…   for this Mac, or for every kind of Mac that a download is for: app/dmg names their chips in $CHIPS
  local c all=()
  for c in ${=CHIPS}; do [[ ${chip:-$c} != $c ]] || { swiftc -O -target $c-apple-macos$needs.0 ${@[2,-1]} -o $1.$c; all+=($1.$c) }; done
  if (( $#all )); then lipo -create $all -output $1; rm -f $all; else swiftc -O ${@[2,-1]} -o $1; fi
}
pictures() {   # in the background: the caller waits for $pids
  { [[ -x build/wallpaper-bin && ! $shared/wallpaper.swift -nt build/wallpaper-bin ]] || compile build/wallpaper-bin $shared/wallpaper.swift; build/wallpaper-bin build build/wallpaper.heic $blend $paintings } & pids+=($!)
  if [[ -f ../icons/look.swift ]]; then { compile build/icons-bin $shared/icons.swift ../icons/look.swift; quiet build/icons-bin build } & pids+=($!); fi
}
stills() {   # each painting on its own, named after its picture: for the widgets that switch them, and for the Themes app
  local p pids=(); rm -rf build/paintings; mkdir -p build/paintings
  for p in $paintings; do build/wallpaper-bin still build/paintings/${${p%@*}:t:r}.heic ${p#*=} & pids+=($!); done
  for p in $pids; do wait $p; done
}
widgets() { compile build/widgets-bin $shared/{desk,practice}.swift src/widgets.swift & pids+=($!) }
bundle() {   # [key=text]…   makes the app from widgets-bin, build/paintings (each one on its own) and what the theme has put in its Resources, and lets it test itself
  local c=build/${app:t}/Contents name=${app:t:r} kv
  rm -rf build/preview; mkdir -p $c/{MacOS,Resources} build/preview; cp build/widgets-bin $c/MacOS/$name; cp -R build/paintings $shared/sounds $c/Resources/
  plutil -create xml1 $c/Info.plist
  for kv in CFBundleIdentifier=$id Theme=$theme CFBundleName=$name CFBundleExecutable=$name CFBundlePackageType=APPL CFBundleShortVersionString=1.1 $@; do plutil -insert ${kv%%=*} -string ${kv#*=} $c/Info.plist; done
  plutil -insert LSUIElement -bool true $c/Info.plist
  codesign --force --sign - -r="designated => identifier \"$id\"" build/${app:t} 2>/dev/null   # a fixed identity rule, so macOS keeps the permissions you grant across rebuilds
  $c/MacOS/$name --check build/preview ${paintings%%=*}
}

drawn() {   # is everything in build/ newer than what it is made from?
  [[ ! -e $shared/ready || ! -e build/.drawn || -n $sources ]] || return 0   # a downloaded app brings all of it, and the Mac it is on can't draw
  local f
  for f in theme src/**/*(N.) vscode/**/*(N.) ../icons/look.swift(N) ../pic*/*(N.) $sources $shared/{icons,wallpaper,desk,practice}.swift(N) $shared/*.(txt|ttf)(N) $shared/{glyphs,sounds}/*(N); do [[ $f -ot build/.drawn ]] || return 1; done
}
draw() { echo "Drawing $title…"; mkdir -p build; touch build/.begun; build; mv build/.begun build/.drawn }   # what changes meanwhile counts as newer

# Everything that needs you comes first, so that the rest can run on its own.
password() { [[ -n $asked ]] || { asked=1; $shared/password.zsh $1 || true } }   # apply | revert. Only the first time ever, see there
allowed() {
  ls ~/Desktop ~/Documents ~/Downloads &>/dev/null || true   # makes macOS ask now whether these may be opened
  local app=(/Applications/*.app(N/U[1])) key
  (( $#app )) && [[ -t 0 ]] || return 0
  while rmdir $app/.probe 2>/dev/null; ! mkdir $app/.probe 2>/dev/null; do
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles"
    echo "macOS does not let this window change other apps yet. In the settings that just opened, under App Management, switch on the app you are typing in (Terminal, for example)."
    echo "If macOS wants to quit it, let it, and then paste the same line again."
    read -k 1 "key?Press Return when it is on, or S to skip the app icons. "; echo
    [[ $key != [sS] ]] || { parts=(${parts:#apps}); return 0 }
  done
  rmdir $app/.probe
}

note() {   # the file that is on the desktop
  local p; rm -rf $data/paintings; [[ ! -d build/paintings ]] || cp -R build/paintings $data/
  { print -rl -- $theme "$1"; for p in $paintings; do p=${p%@*}
      if [[ -d $data/paintings ]]; then print -r -- "${p%%=*}=$data/paintings/${p:t:r}.heic"; else print -r -- $p; fi; done } > $state/wallpaper
}
ours() {   # is it still one of our pictures that is on the desktop? You may have chosen another wallpaper in System Settings since. That one is yours, and nothing writes over it
  local now=$(build/wallpaper-bin now)
  [[ ! $now =~ '/Library/Application Support/.+/[a-z]+-[0-9a-f]{32}\.heic$' ]] || return 0   # made by `on-wallpaper` of any theme: each Space has its own, and this one may still have the one from before
  [[ -f $state/wallpaper && -n $now ]] && { [[ $now == ($yours|$HOME/Applications)/* ]] || grep -qF -- "$now" $state/wallpaper }   # until December 2026 the signs took their paintings from ~/Applications
}
on-wallpaper() {
  ours || build/wallpaper-bin now > $state/previous-wallpaper
  local new=$data/${data:t:l}-$(md5 -q build/wallpaper.heic).heic   # new pictures need a new name: macOS goes on showing its own copy of a file it knows
  cp build/wallpaper.heic $new
  rm -f $data/${data:t:l}*.heic(Nom[3,-1])   # keep only this one and the one before
  build/wallpaper-bin set $new || { stuck=1; echo "wallpaper: not changed. Go to your desktop and run: ${PWD}/theme on wallpaper"; return 0 }
  note $new; echo "wallpaper: on"; moved=1
}
off-wallpaper() {
  local old=$(cat $state/previous-wallpaper 2>/dev/null)
  [[ -f $old && ${old:A} != ${PWD:A:h:h}/* ]] || old=$(readlink -f /System/Library/CoreServices/DefaultDesktop.heic)   # moved or deleted since, or a theme's own painting that somebody had put there by hand, so take the one that macOS came with
  ! ours || build/wallpaper-bin set $old || { stuck=1; echo "wallpaper: not changed. Go to your desktop and try again"; return 0 }
  rm -f $state/wallpaper; echo "wallpaper: off"; moved=1
}
on-folders() { stale=1; quiet build/icons-bin apply folders $state/icons.txt }
off-folders() { stale=1; quiet build/icons-bin revert folders $state/icons.txt || stuck=1 }
restart_widgets() { launchctl kickstart -k gui/$UID/$id 2>/dev/null || true }
stop_widgets() {
  launchctl bootout gui/$UID/$id 2>/dev/null || true
  # a painting that was picked by hand makes way for the wallpaper that follows the clock
  defaults delete $id pick 2>/dev/null || return 0
  ! ours || build/wallpaper-bin set "$(sed -n 2p $state/wallpaper)" || echo "wallpaper: still the painting you picked. Go to your desktop and put the wallpaper on again"
}
on-widgets() {   # an app that starts when you log in
  local agent=~/Library/LaunchAgents/$id.plist i
  stop_widgets; moved=
  mkdir -p ${app:h} ${agent:h}; rm -rf $app; ditto build/${app:t} $app
  plutil -create xml1 $agent
  plutil -insert Label -string $id $agent
  plutil -insert ProgramArguments -json "[\"$app/Contents/MacOS/${app:t:r}\"]" $agent
  plutil -insert RunAtLoad -bool true $agent
  plutil -insert LimitLoadToSessionType -string Aqua $agent
  # bootout finishes in the background, so the first bootstrap can lose the race
  for i in 1 2 3 4 5; do launchctl bootstrap gui/$UID $agent 2>/dev/null && break; sleep 1; done
  launchctl print gui/$UID/$id >/dev/null && echo "widgets: on"
}
off-widgets() { stop_widgets; moved=; rm -rf $app ~/Library/LaunchAgents/$id.plist; echo "widgets: off" }
app_icons() {
  password $1; stale=1
  quiet build/icons-bin $1 apps $state/icons.txt || [[ $1 == revert ]]   # what macOS did not let go is counted below
  # the Dock keeps drawn icons in its own cache file and rebuilds it when missing
  rm -f "$(getconf DARWIN_USER_CACHE_DIR)com.apple.dock.iconcache"; killall Dock; echo "Dock restarted. If it covers a full-screen window, move the pointer over it and away."
}
on-apps() { app_icons apply }
off-apps() {
  app_icons revert
  local left=$(grep -c '\.app$' $state/icons.txt); (( ! left )) || { stuck=1; echo "apps: $left icons are still on" }
}

# The folder vscode/ goes into VS Code as an extension. Its package.json has the names of the colour themes, the first one is what you get, and of the file icons
ext() { plutil -extract $1 raw vscode/package.json }
looks() { local i; for i in {1..$(ext contributes.themes)}; do ext contributes.themes.$(( i - 1 )).label; done }
vsix() {
  local name=$(ext name)
  rm -rf build/vsix build/$name.vsix; mkdir -p build/vsix; cp -R vscode build/vsix/extension
  print -r '<?xml version="1.0" encoding="utf-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="json" ContentType="application/json"/><Default Extension="svg" ContentType="image/svg+xml"/><Default Extension="vsixmanifest" ContentType="text/xml"/></Types>' > 'build/vsix/[Content_Types].xml'
  print -r '<?xml version="1.0" encoding="utf-8"?><PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011"><Metadata><Identity Language="en-US" Id="'$name'" Version="'$(ext version)'" Publisher="local"/><DisplayName>'$(ext displayName)'</DisplayName><Description>'$(ext description)'</Description></Metadata><Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation><Dependencies/><Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/></Assets></PackageManifest>' > build/vsix/extension.vsixmanifest
  (cd build/vsix && zip -qr ../$name.vsix .)
}
on-code() {
  [[ -x $code ]] || { stuck=1; echo "code: VS Code not found, skipped"; return 0 }
  local name=$(ext name) icons=$(ext contributes.iconThemes.0.id) looks=("${(@f)$(looks)}") list=~/.vscode/extensions/extensions.json
  local have=~/.vscode/extensions/local.$name-$(ext version) old_theme="$(code_get workbench.colorTheme)" old_icons="$(code_get workbench.iconTheme)"
  [[ -z $old_theme || -n $looks[(re)$old_theme] ]] || print -r -- $old_theme > $data/previous-code-theme
  [[ -z $old_icons || $old_icons == $icons ]] || print -r -- $old_icons > $data/previous-code-icons
  if ! { grep -q "\"${have:t}\"" $list && diff -rq vscode/themes $have/themes && diff -rq vscode/icons $have/icons } >/dev/null 2>&1; then
    [[ ! -f $settings ]] || cp $settings $data/settings.json.backup
    # an open window keeps the colours it has until they are gone, so they go first. VS Code drops the theme setting meanwhile
    ! grep -q "\"local.$name-[0-9]" $list 2>/dev/null || { "$code" --uninstall-extension local.$name >/dev/null 2>&1 || true; sleep 3 }
    "$code" --install-extension build/$name.vsix --force >/dev/null 2>&1; sleep 4
  fi
  [[ -n $looks[(re)$old_theme] ]] || old_theme=$looks[1]   # keep the other one if that is what you picked
  code_set workbench.colorTheme $old_theme; code_set workbench.iconTheme $icons
  echo "code: $(code_get workbench.colorTheme) + $(code_get workbench.iconTheme). If an open window keeps the old look, run 'Developer: Reload Window' in it"
}
off-code() {   # back to what it was: the old value, or no line at all if there was none
  local key was ours=("${(@f)$(looks)}" "$(ext contributes.iconThemes.0.id)")
  [[ -f $settings ]] || return 0
  for key was in workbench.colorTheme $data/previous-code-theme workbench.iconTheme $data/previous-code-icons; do
    if [[ -s $was ]]; then code_set $key "$(<$was)"; rm $was; elif [[ -n $ours[(re)$(code_get $key)] ]]; then code_drop $key; fi
  done
  echo "code: as before"
}
code_forget() {
  local name=$(ext name) have=(~/.vscode/extensions/local.$(ext name)-*(N))
  (( ! $#have )) || { sleep 2; "$code" --uninstall-extension local.$name >/dev/null 2>&1 || true }   # VS Code needs a moment to leave the colours first
}

turn() {   # on|off part
  local from=$(cat $state/on/$2 2>/dev/null) stuck=
  if [[ $1 == on ]]; then
    # the same part of another theme goes off first. Pictures and icons are simply painted over
    [[ -z $from || $from == $theme || $2 == (wallpaper|folders|apps) ]] || ../../$from/macbook/theme off $2
    on-$2; [[ -n $stuck ]] || print -r -- $theme > $state/on/$2
  elif [[ $from != $theme ]]; then echo "$2: not on"
  else off-$2; [[ -n $stuck ]] || rm $state/on/$2; fi
}
finish() {
  local t=$(cat $state/on/widgets 2>/dev/null)
  [[ -z $stale ]] || { killall Finder 2>/dev/null || true; echo "Finder restarted, because it goes on showing the icons it knows." }   # after the change, or it learns the old ones again
  [[ -z $moved || -z $t ]] || ../../$t/macbook/theme follow   # the widgets that are on, whichever theme they come from, take over the times and paintings of the wallpaper
}
on() {   # [part]…
  local f p
  (( $# || $#parts == 1 )) || for f in $state/on/*(N); do   # what another theme has and this one hasn't goes off. Only VS Code keeps its colours, and fonts belong to no theme
    p=${f:t}; (( $parts[(Ie)$p] )) || [[ $p == (code|fonts) ]] || ../../$(<$f)/macbook/theme off $p
  done
  for p in ${@:-$parts}; do turn on $p; done
  finish
}
off() { local p; for p in ${@:-$parts}; do turn off $p; done; finish }
fits() {   # can this Mac run it?
  (( ${$(sw_vers -productVersion)%%.*} >= needs )) || { echo "$title needs macOS $needs or newer. This Mac has $(sw_vers -productVersion)."; exit 1 }
  [[ -z $chip || $chip == $(uname -m) ]] || { echo "$title needs a Mac with an Apple chip."; exit 1 }
}
install() {
  fits
  [[ -z ${(M)parts:#apps} ]] || password apply
  allowed
  [[ -e $shared/ready ]] && drawn || draw
  on
  echo "\n$title is on. To take it off again, all of it or only some parts: ${PWD:h:h:h}/uninstall"
}

info() {   # what this theme is and has, for the Themes app: a fact on each line, its fields between tabs
  local p still t=$'\t'
  print -rl -- "title$t$title" "about$t$about" "needs$t$needs" "chip$t$chip" "parts$t$parts" "id$t$id"
  for p in $paintings; do   # as `stills` made it, or as it was painted, and then with the part that shows
    still=$PWD/build/paintings/${${p%@*}:t:r}.heic
    if [[ -f $still ]]; then print -r -- "painting$t${p%%=*}$t$still$t"; else print -r -- "painting$t${p%%=*}$t${${${p#*=}%@*}:A}$t${p##*@}"; fi
  done
  [[ -z ${(M)parts:#code} ]] || print -r -- "look$t$(code_get workbench.colorTheme)"
  ! drawn || print drawn
}
what=$1 which=(${@[2,-1]})
[[ $what != info ]] || { info; exit 0 }   # leaves nothing behind
mkdir -p $data $state/on
[[ $what != (on|off) || -z ${which:|parts} ]] || { echo "$title has no part called '${which:|parts}'. It has: $parts"; exit 2 }
# ponytail: only for a wallpaper that was put on before there was a note about it, in December 2026. Can go in a year
[[ $what == (note|build) || -f $state/wallpaper || ! -f $state/on/wallpaper ]] || ../../$(<$state/on/wallpaper)/macbook/theme note || true
case $what in
  build) draw; [[ ! -d build/icons ]] || { mkdir -p ../icons/mac; cp build/icons/apps/*.png ../icons/mac/ } ;;   # the finished set, for anyone who only wants the icons
  install) install ;;
  on) fits; want=(${which:-$parts}); (( ! $want[(Ie)apps] )) || password apply; drawn || draw; on $which ;;
  off) [[ -x build/wallpaper-bin && ( -x build/icons-bin || ! -f ../icons/look.swift ) ]] || { mkdir -p build; pids=(); pictures; wait }; off $which ;;
  note) [[ ! -f $data/wallpaper ]] || { drawn || draw; note "$(<$data/wallpaper)"; rm $data/wallpaper } ;;
  look) code_set workbench.colorTheme "$which"; echo "code: $which" ;;   # one of the colour themes in vscode/package.json
  hide)   # exactly these widgets, and all others show
    defaults write $id hidden -array $which; restart_widgets; echo "widgets: ${#which} hidden" ;;
  follow) defaults delete $id pick 2>/dev/null || true; if drawn; then on-widgets >/dev/null; else restart_widgets; fi ;;   # see `finish`
  forget)   # `uninstall`, once nothing is on any more
    (( ! $+functions[leftovers] )) || leftovers
    [[ -z ${(M)parts:#code} ]] || code_forget
    [[ -z $id ]] || { defaults delete $id 2>/dev/null || true; rm -rf ~/Library/{Caches,HTTPStorages}/$id }
    rm -rf ${data:?} ;;
  *) echo "theme build            redraw everything after changing a list, a painting or a colour\ntheme on  [part]…      apply (no part = everything), after redrawing what has changed\ntheme off [part]…      put back what was there before\ntheme hide [widget]…   show all widgets but these (no widget = show all)\nparts: $parts" ;;
esac
