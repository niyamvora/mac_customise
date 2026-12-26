# What every theme can do. A theme's own `theme` script goes to its folder, sets the names below, and then reads this file.
#   title       its name
#   needs       the oldest macOS it runs on, and chip=arm64 if it needs an Apple chip
#   parts       what it switches, in this order. wallpaper, folders and apps are here; for any other part X it brings on-X and off-X
#   data        where its files go
#   paintings   time=file.png@left,top,width (see wallpaper.swift), and blend: minutes in which one turns into the next
#   build       a function that makes everything in build/, with `pictures` for the wallpaper and the icons
set -e
shared=../../../shared
state=~/Library/"Application Support"/mac_customise   # for all themes together: which one is on, what carries our icons, and the wallpaper from before the first
theme=${PWD:h:t}
(( EUID )) || { echo "Run this without sudo. It asks for your password when it needs it."; exit 1 }

quiet() { "$@" 2> >(grep -v CoreSVG >&2) }   # macOS complains about one of the drawings, which comes out fine
pictures() {   # in the background: the caller waits for $pids
  { swiftc -O $shared/wallpaper.swift -o build/wallpaper-bin && build/wallpaper-bin build build/wallpaper.heic $blend $paintings } & pids+=($!)
  { swiftc -O $shared/icons.swift ../icons/look.swift -o build/icons-bin && quiet build/icons-bin build } & pids+=($!)
}

# Everything that needs you comes first, so that the rest can run on its own.
password() {
  (( ! $+theirs )) || return 0
  typeset -ga theirs=(/Applications/*.app(N/^U))   # from the App Store and from installers: only an administrator may change them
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
  [[ -f $state/previous-wallpaper ]] || build/wallpaper-bin now > $state/previous-wallpaper
  local new=$data/${data:t:l}-$(md5 -q build/wallpaper.heic).heic   # new pictures need a new name: macOS goes on showing its own copy of a file it knows
  cp build/wallpaper.heic $new; print -rn -- $new > $data/wallpaper   # Kamakura's widgets read the name from there
  rm -f $data/${data:t:l}*.heic(Nom[3,-1])   # keep only this one and the one before
  if build/wallpaper-bin set $new; then echo "wallpaper: on"; else echo "wallpaper: not changed. Go to your desktop and run: ${PWD}/theme on wallpaper"; fi
}
off-wallpaper() {
  [[ -f $state/previous-wallpaper ]] || return 0
  local old=$(<$state/previous-wallpaper)
  [[ -f $old ]] || old=$(readlink -f /System/Library/CoreServices/DefaultDesktop.heic)   # moved or deleted since, so take the one that macOS came with
  if build/wallpaper-bin set $old; then rm -f $state/previous-wallpaper; echo "wallpaper: off"; else echo "wallpaper: not changed. Go to your desktop and run: ${PWD}/theme off wallpaper"; fi
}
on-folders() { quiet build/icons-bin apply folders $state/icons.txt }
off-folders() { quiet build/icons-bin revert folders $state/icons.txt }
app_icons() {
  password
  quiet build/icons-bin $1 apps $state/icons.txt
  (( ! $#theirs )) || quiet sudo -n build/icons-bin $1 apps $state/icons.txt || true
  # the Dock keeps drawn icons in its own cache file and rebuilds it when missing
  rm -f "$(getconf DARWIN_USER_CACHE_DIR)com.apple.dock.iconcache"; killall Dock; echo "Dock restarted. If it covers a full-screen window, move the pointer over it and away."
}
on-apps() { app_icons apply }
off-apps() { app_icons revert }

each() {   # each on|off [part]
  [[ -z $2 ]] || (( $parts[(Ie)$2] )) || { echo "$title has no part called '$2'. It has: $parts"; exit 2 }
  local p; for p in ${2:-$parts}; do $1-$p; done
}
on() {
  local now=$(cat $state/theme 2>/dev/null)
  # another theme is on: it takes away what this one can't simply paint over
  [[ -n $1 || -z $now || $now == $theme || ! -x ../../$now/macbook/theme ]] || ../../$now/macbook/theme leave $parts
  each on $1
  [[ -n $1 ]] || print -r -- $theme > $state/theme
}
off() {
  local now=$(cat $state/theme 2>/dev/null)
  [[ -z $now || $now == $theme || $1 == code ]] || { echo "$title is not on, $now is."; exit 1 }
  each off $1
  [[ -z $1 ]] || return 0
  local from=$(cat $state/code 2>/dev/null); rm -f $state/theme $state/code
  [[ -z $from || $from == $theme ]] || ../../$from/macbook/theme off code
}
install() {
  (( ${$(sw_vers -productVersion)%%.*} >= needs )) || { echo "$title needs macOS $needs or newer. This Mac has $(sw_vers -productVersion)."; exit 1 }
  [[ -z $chip || $chip == $(uname -m) ]] || { echo "$title needs a Mac with an Apple chip."; exit 1 }
  if ! xcrun --find swiftc &>/dev/null; then
    xcode-select --install 2>/dev/null || true
    echo "Apple's command line tools are missing. Click Install in the window that just opened. This goes on by itself once they are there."
    until xcrun --find swiftc &>/dev/null; do sleep 5; done
  fi
  [[ -z ${(M)parts:#apps} ]] || password
  allowed
  echo "Drawing $title…"
  build
  on
  echo "\n$title is on. To take everything off again: ${PWD:h:h:h}/install off"
}

mkdir -p $data $state
case $1 in
  build) build; mkdir -p ../icons/mac; cp build/icons/apps/*.png ../icons/mac/ ;;   # the finished set, for anyone who only wants the icons
  install) install ;;
  on|off) [[ -x build/icons-bin && -x build/wallpaper-bin ]] || build; $1 $2 ;;
  leave)   # called by the theme that takes over, with its parts
    for p in $parts; do
      if (( ${@[(Ie)$p]} )) && [[ $p == (wallpaper|folders|apps) ]]; then continue   # it paints over these
      elif [[ $p == code ]] && (( ! ${@[(Ie)code]} )); then print -r -- $theme > $state/code   # VS Code keeps its colours until `off`, if the new theme has none for it
      else off-$p; fi
    done ;;
  *) echo "theme build            redraw everything after changing a list, a painting or a colour\ntheme on  [part]       apply (no part = everything)\ntheme off [part]       put back what was there before\nparts: $parts" ;;
esac
