# What every theme can do. A theme's own `theme` script goes to its folder, sets the names below, and then reads this file.
#   title       its name
#   needs       the oldest macOS it runs on, and chip=arm64 if it needs an Apple chip
#   parts       what it switches, in this order. wallpaper, folders, widgets and apps are here; for any other part X it brings on-X and off-X
#   data        where its files go
#   app, id     only with widgets: the app that shows them, named like the folder in `data`, and its identifier
#   paintings   time=file.png@left,top,width (see wallpaper.swift), and blend: minutes in which one turns into the next
#   build       a function that makes everything in build/, with `pictures` for the wallpaper and the icons
#   leftovers   only if needed: a function that throws away what its parts keep for the next time
# An on-X or off-X that could not do it says why and sets stuck=1. One that changes what Finder shows sets stale=1.
set -e
shared=../../../shared
state=~/Library/"Application Support"/mac_customise   # for all themes together: on/X names the theme that part X comes from, icons.txt lists what carries our icons, previous-wallpaper is the one from before
theme=${PWD:h:t}
(( EUID )) || { echo "Run this without sudo. It asks for your password when it needs it."; exit 1 }

quiet() { "$@" 2> >(grep -v CoreSVG >&2) }   # macOS complains about one of the drawings, which comes out fine
pictures() {   # in the background: the caller waits for $pids
  { swiftc -O $shared/wallpaper.swift -o build/wallpaper-bin && build/wallpaper-bin build build/wallpaper.heic $blend $paintings } & pids+=($!)
  { swiftc -O $shared/icons.swift ../icons/look.swift -o build/icons-bin && quiet build/icons-bin build } & pids+=($!)
}
widgets() { swiftc -O $shared/desk.swift src/widgets.swift -o build/widgets-bin & pids+=($!) }
bundle() {   # [key=text]…   makes the app from widgets-bin, build/paintings (each one on its own) and what the theme has put in its Resources, and lets it test itself
  local c=build/${app:t}/Contents name=${app:t:r} kv
  mkdir -p $c/{MacOS,Resources} build/preview; cp build/widgets-bin $c/MacOS/$name; cp -R build/paintings $c/Resources/
  plutil -create xml1 $c/Info.plist
  for kv in CFBundleIdentifier=$id CFBundleName=$name CFBundleExecutable=$name CFBundlePackageType=APPL CFBundleShortVersionString=1.1 $@; do plutil -insert ${kv%%=*} -string ${kv#*=} $c/Info.plist; done
  plutil -insert LSUIElement -bool true $c/Info.plist
  codesign --force --sign - -r="designated => identifier \"$id\"" build/${app:t} 2>/dev/null   # a fixed identity rule, so macOS keeps the permissions you grant across rebuilds
  $c/MacOS/$name --check build/preview ${paintings%%=*}
}

# Everything that needs you comes first, so that the rest can run on its own.
password() {   # apply | revert
  (( ! $+theirs )) || return 0
  typeset -ga theirs=(/Applications/*.app(N/^U))   # from the App Store and from installers: only an administrator may change them
  local ours=(${(f)"$(cat $state/icons.txt 2>/dev/null)"})
  [[ $1 != revert ]] || theirs=(${theirs:*ours})
  (( $#theirs )) || return 0
  echo "$#theirs of your apps need your Mac password before their icon can change. Type it once; nothing shows while you do. Control-C goes on without them."
  trap : INT   # Control-C ends the question, not everything
  if sudo -v; then while sleep 50 && kill -0 $$ 2>/dev/null; do sudo -n -v || break; done &>/dev/null &   # keeps it valid until we are done
  else echo "\nGoing on without it. Those apps stay as they are."; theirs=(); fi
  trap - INT
}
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

on-wallpaper() {
  [[ -f $state/on/wallpaper ]] || build/wallpaper-bin now > $state/previous-wallpaper
  local new=$data/${data:t:l}-$(md5 -q build/wallpaper.heic).heic   # new pictures need a new name: macOS goes on showing its own copy of a file it knows
  cp build/wallpaper.heic $new; print -rn -- $new > $data/wallpaper   # Kamakura's widgets read the name from there
  rm -f $data/${data:t:l}*.heic(Nom[3,-1])   # keep only this one and the one before
  if build/wallpaper-bin set $new; then echo "wallpaper: on"; else stuck=1; echo "wallpaper: not changed. Go to your desktop and run: ${PWD}/theme on wallpaper"; fi
}
off-wallpaper() {
  local old=$(cat $state/previous-wallpaper 2>/dev/null)
  [[ -f $old ]] || old=$(readlink -f /System/Library/CoreServices/DefaultDesktop.heic)   # moved or deleted since, so take the one that macOS came with
  if build/wallpaper-bin set $old; then echo "wallpaper: off"; else stuck=1; echo "wallpaper: not changed. Go to your desktop and try again"; fi
}
on-folders() { stale=1; quiet build/icons-bin apply folders $state/icons.txt }
off-folders() { stale=1; quiet build/icons-bin revert folders $state/icons.txt || stuck=1 }
stop_widgets() {
  launchctl bootout gui/$UID/$id 2>/dev/null || true
  # a painting that was picked by hand is a file in the app, so go back to the one that follows the clock
  ! defaults delete $id pick 2>/dev/null || [[ "$(cat $state/on/wallpaper 2>/dev/null)" != $theme ]] || build/wallpaper-bin set "$(<$data/wallpaper)" ||
    echo "wallpaper: still the painting you picked. Go to your desktop and run: ${PWD}/theme on wallpaper"
}
on-widgets() {   # an app that starts when you log in
  local agent=~/Library/LaunchAgents/$id.plist i
  stop_widgets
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
off-widgets() { stop_widgets; rm -rf $app ~/Library/LaunchAgents/$id.plist; echo "widgets: off" }
app_icons() {
  password $1; stale=1
  quiet build/icons-bin $1 apps $state/icons.txt || [[ $1 == revert ]]   # what macOS did not let go is counted below
  (( ! $#theirs )) || quiet sudo -n build/icons-bin $1 apps $state/icons.txt || true
  # the Dock keeps drawn icons in its own cache file and rebuilds it when missing
  rm -f "$(getconf DARWIN_USER_CACHE_DIR)com.apple.dock.iconcache"; killall Dock; echo "Dock restarted. If it covers a full-screen window, move the pointer over it and away."
}
on-apps() { app_icons apply }
off-apps() {
  app_icons revert
  local left=$(grep -c '\.app$' $state/icons.txt); (( ! left )) || { stuck=1; echo "apps: $left icons are still on" }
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
redraw() { [[ -z $stale ]] || { killall Finder 2>/dev/null || true; stale=; echo "Finder restarted, because it goes on showing the icons it knows." } }   # after the change, or it learns the old ones again
on() {   # [part]…
  local f p
  (( $# )) || for f in $state/on/*(N); do   # what another theme has and this one hasn't goes off. Only VS Code keeps its colours
    p=${f:t}; (( $parts[(Ie)$p] )) || [[ $p == code ]] || ../../$(<$f)/macbook/theme off $p
  done
  for p in ${@:-$parts}; do turn on $p; done
  redraw
}
off() { local p; for p in ${@:-$parts}; do turn off $p; done; redraw }
install() {
  (( ${$(sw_vers -productVersion)%%.*} >= needs )) || { echo "$title needs macOS $needs or newer. This Mac has $(sw_vers -productVersion)."; exit 1 }
  [[ -z $chip || $chip == $(uname -m) ]] || { echo "$title needs a Mac with an Apple chip."; exit 1 }
  if ! xcrun --find swiftc &>/dev/null; then
    xcode-select --install 2>/dev/null || true
    echo "Apple's command line tools are missing. Click Install in the window that just opened. This goes on by itself once they are there."
    until xcrun --find swiftc &>/dev/null; do sleep 5; done
  fi
  [[ -z ${(M)parts:#apps} ]] || password apply
  allowed
  echo "Drawing $title…"
  build
  on
  echo "\n$title is on. To take it off again, all of it or only some parts: ${PWD:h:h:h}/uninstall"
}

mkdir -p $data $state/on
what=$1 which=(${@[2,-1]})
[[ $what != (on|off) || -z ${which:|parts} ]] || { echo "$title has no part called '${which:|parts}'. It has: $parts"; exit 2 }
case $what in
  build) build; mkdir -p ../icons/mac; cp build/icons/apps/*.png ../icons/mac/ ;;   # the finished set, for anyone who only wants the icons
  install) install ;;
  on) [[ -x build/icons-bin && -x build/wallpaper-bin ]] || build; on $which ;;
  off) [[ -x build/icons-bin && -x build/wallpaper-bin ]] || { mkdir -p build; pids=(); pictures; wait }; off $which ;;
  forget)   # `uninstall`, once nothing is on any more
    (( ! $+functions[leftovers] )) || leftovers
    [[ -z $id ]] || { defaults delete $id 2>/dev/null || true; rm -rf ~/Library/{Caches,HTTPStorages}/$id }
    rm -rf ${data:?} ;;
  *) echo "theme build            redraw everything after changing a list, a painting or a colour\ntheme on  [part]…      apply (no part = everything)\ntheme off [part]…      put back what was there before\nparts: $parts" ;;
esac
