#!/bin/zsh
# Installs, switches and removes themes in a pretend home with pretend apps, and looks at the result.
# macOS itself keeps it from writing to your real home and apps. Takes about half a minute.
# usage: shared/check.zsh [fresh] [switch] [copy] [refused]        no name = all four, side by side
(( $# )) || set -- fresh switch copy refused
if [[ -z $CHECK ]]; then
  pids=() bad=0
  for s in $@; do CHECK=$(mktemp -d) sandbox-exec -p "(version 1)(allow default)(deny file-write* (subpath \"$HOME\") (subpath \"/Applications\"))" ${0:A} $s & pids+=($!); done
  for p in $pids; do wait $p || bad=1; done
  (( bad )) && echo "NOT ALL OK" || echo "all ok"; exit $bad
fi

! touch $HOME/.check 2>/dev/null || { echo "not shut in, so nothing was tried"; exit 1 }
repo=${0:A:h:h} here=$CHECK/repo; export HOME=$CHECK/home CFFIXED_USER_HOME=$CHECK/home   # the second is what Swift goes by
mkdir -p $CHECK/{bin,cache,Applications} $HOME/{Desktop,Documents,Downloads,Pictures}
cp -cRp $repo $here 2>/dev/null || cp -Rp $repo $here
# the scripts see the pretend apps, and a pretend desktop picture
perl -i -pe 's{(?<![~\w])/Applications}{$ENV{CHECK}/Applications}g; s{build/wallpaper-bin (set|now)}{wallpaper $1}g' $here/shared/{theme.zsh,icons.swift} $here/themes/*/macbook/theme
# as if Google Chrome belonged to the administrator, so that it asks for the password
perl -i -pe 's{/\*\.app\(N/\^U\)}{/Google\\ Chrome.app(N)}' $here/shared/theme.zsh
perl -i -pe 's{a\[\.ownerAccountID\] as\? Int}{path.hasSuffix("Google Chrome.app") ? 0 : a[.ownerAccountID] as? Int}; s{getuid\(\) == 0 \?}{ProcessInfo.processInfo.environment["SUDO_UID"] != nil ?}' $here/shared/icons.swift

# stands in for every command that would change the real Mac, and writes down what it was asked
cat > $CHECK/bin/stub <<'E'
#!/bin/zsh
print -r -- "${0:t} $*" >> $CHECK/log
case ${0:t} in
  wallpaper) if [[ $1 == set ]]; then print -rn -- $2 > $CHECK/picture; else cat $CHECK/picture; fi ;;
  sudo) [[ $REFUSE != password ]] || exit 1; [[ $1 != -n || $2 == -v ]] || { shift; SUDO_UID=$UID exec "$@" } ;;
  getconf) echo $CHECK/cache/ ;;
  sleep) (( $1 < 10 )) || exec /bin/sleep $1 ;;   # short ones wait for the real apps, long ones hold back a loop
  code) case $1 in --install-extension) mkdir -p $HOME/.vscode/extensions/local.$2:t:r-1.0.0 ;; --uninstall-extension) rm -r $HOME/.vscode/extensions/$2-1.0.0 ;; esac ;;
  defaults) case $3 in "Default Window Settings") cat $CHECK/profile ;; "Window Settings") echo "name = Tanaka; name = Harbor;" ;; esac ;;
  osascript) if [[ "$*" == *exists* ]]; then echo true; elif [[ "$*" == *"default settings"* ]]; then print -rn -- $@[-1] > $CHECK/profile; fi ;;
esac
exit 0
E
chmod +x $CHECK/bin/stub
for c in wallpaper sudo getconf defaults osascript killall launchctl open sleep; do ln -s stub $CHECK/bin/$c; done
path=($CHECK/bin $path)
print -rn -- $CHECK/before.png > $CHECK/picture; touch $CHECK/before.png; print -rn Basic > $CHECK/profile

for a in "Google Chrome" "Visual Studio Code" "Not In The List" "With Its Own"; do mkdir -p $CHECK/Applications/$a.app/Contents; done
mkdir -p "$CHECK/Applications/Visual Studio Code.app/Contents/Resources/app/bin"; ln -s $CHECK/bin/stub "$CHECK/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
mkdir -p $HOME/Desktop/{Holiday,"With Its Own",Project/.git,Letter.rtfd}
icon=$'/Icon\r'; touch "$HOME/Desktop/With Its Own$icon" "$CHECK/Applications/With Its Own.app$icon"
settings=$HOME/Library/"Application Support"/Code/User/settings.json state=$HOME/Library/"Application Support"/mac_customise
mkdir -p ${settings:h}; print '{\n  // mine\n  "workbench.colorTheme": "Mine",\n  "editor.fontSize": 13\n}' > $settings; cp $settings $CHECK/settings

bad=0 name=$1
ok() { if eval "$2"; then echo "  $name: $1"; else echo "✗ $name: $1"; bad=1; fi }
run() { $here/install $1 >> $CHECK/out 2>&1; }
remove() { $here/uninstall $@ >> $CHECK/out 2>&1; }
themed() { [[ -f "$HOME/Desktop/Holiday$icon" && -f "$HOME/Documents$icon" && -f "$CHECK/Applications/Google Chrome.app$icon" && -f "$CHECK/Applications/Not In The List.app$icon" ]] }
clean() { [[ $(find $CHECK/Applications $HOME/{Desktop,Documents,Downloads,Pictures} -name $'Icon\r' | wc -l) -eq 2 && $(<$CHECK/picture) == $CHECK/before.png && $(<$CHECK/profile) == Basic ]] && cmp -s $settings $CHECK/settings || return 1
  local left=($HOME/Library/"Application Support"/{Kamkhoi,Tanaka,Harbor,mac_customise}(N) $HOME/.vscode/extensions/*(N) $HOME/Applications/*(N)); (( ! $#left )) }

case $1 in
fresh)
  ok "an unknown name is refused, with the list" '! run nothing && [[ "$(tail -1 $CHECK/out)" == *kamakura*kamkhoi* ]]'
  ok "uninstall without a theme does nothing" 'remove && clean'
  ok "kamkhoi goes on" 'run kamkhoi && themed && [[ $(print $state/on/*(:t)) == "apps folders wallpaper widgets" && $(sort -u $state/on/*) == kamkhoi && -d $HOME/Applications/Kamkhoi.app && $(<$CHECK/picture) == *Kamkhoi/kamkhoi-*.heic && -f $(<$CHECK/picture) ]]'
  ok "projects under git and documents get no icon" '[[ ! -e "$HOME/Desktop/Project$icon" && ! -e "$HOME/Desktop/Letter.rtfd$icon" ]]'
  ok "icons that somebody chose stay" '[[ ! -s "$HOME/Desktop/With Its Own$icon" && ! -s "$CHECK/Applications/With Its Own.app$icon" ]]'
  ok "a second time is fine too" 'run kamkhoi && themed'
  ok "uninstall and just Return changes nothing" 'print | remove && themed'
  ok "uninstall asks again after a wrong number, and takes off only what was picked" 'print "9\n2" | remove && [[ ! -e "$HOME/Documents$icon" && ! -e "$HOME/Desktop/Holiday$icon" && -f "$CHECK/Applications/Google Chrome.app$icon" && $(<$CHECK/picture) == *kamkhoi-* && $(print $state/on/*(:t)) == "apps wallpaper widgets" ]]'
  ok "without the sign, a painting picked by hand makes way for the one of the hour" 'print -rn $HOME/Applications/Kamkhoi.app/night.heic > $CHECK/picture; remove widgets && [[ $(<$CHECK/picture) == *Kamkhoi/kamkhoi-* && ! -e $HOME/Applications/Kamkhoi.app ]]'
  ok "uninstall all puts everything back and leaves nothing" 'print all | remove && clean' ;;
switch)
  ok "kamakura goes on" 'run kamakura && themed && [[ -d $HOME/Applications/Tanaka.app && $(<$CHECK/profile) == Tanaka ]] && grep -q "Tanaka Midnight" $settings'
  ok "Terminal takes changed colours, and otherwise opens no window" 't=$here/themes/kamakura/macbook; : > $CHECK/log; $t/theme on terminal >> $CHECK/out 2>&1 && ! grep -q "^open" $CHECK/log && print >> $t/build/Tanaka.terminal && $t/theme on terminal >> $CHECK/out 2>&1 && grep -q "^open .*Tanaka.terminal" $CHECK/log && [[ $(<$CHECK/profile) == Tanaka ]]'
  ok "kamkhoi takes over" 'run kamkhoi && themed && [[ $(<$state/on/apps) == kamkhoi && $(print $HOME/Applications/*.app(:t)) == Kamkhoi.app && $(<$CHECK/profile) == Basic ]]'
  ok "VS Code's colours are easy on the eyes" 'python3 $here/themes/kamakura/macbook/src/eyes.py >> $CHECK/out'
  ok "VS Code keeps its colours" 'grep -q "Tanaka Midnight" $settings && [[ $(<$state/on/code) == kamakura ]]'
  ok "uninstall takes only VS Code off" 'remove code && themed && cmp -s $settings $CHECK/settings && ! grep -q "no such file" $CHECK/out'
  ok "without the password, that app stays on the list" '! REFUSE=password remove all && [[ $(print $state/on/*(:t)) == apps && -f "$CHECK/Applications/Google Chrome.app$icon" && ! -e "$CHECK/Applications/Not In The List.app$icon" ]]'
  ok "with it, everything is back and nothing is left" ': > $CHECK/log; remove all && clean && grep -q "delete settings set" $CHECK/log'
  print '{\n  "workbench.iconTheme": null\n}' > $settings; cp $settings $CHECK/settings
  ok "file icons that were switched off are off again afterwards" '$here/themes/kamakura/macbook/theme on code >> $CHECK/out 2>&1 && grep -q "\"tanaka-icons\"" $settings && ! grep -q null $settings && remove code && clean' ;;
copy)   # a new theme made the way PLAYBOOK.md says
  cd $here/themes; name=harbor
  rsync -a --exclude build --exclude '*.apk' --exclude .DS_Store kamakura/ $name/
  cd $name
  grep -rIlE 'Tanaka|tanaka|TANAKA|Kamakura|kamakura' . | tr '\n' '\0' | xargs -0 perl -pi -e "s/Tanaka|Kamakura/${(C)name}/g; s/tanaka|kamakura/$name/g; s/TANAKA/${(U)name}/g"
  mv macbook/vscode/icons/tanaka-icons.json macbook/vscode/icons/$name-icons.json
  mkdir macbook/build; cp -cRp ../kamakura/macbook/build/clips macbook/build/ 2>/dev/null; touch macbook/build/clips/*(N); name=copy   # drawing the clips again takes a minute
  ok "kamakura goes on" 'run kamakura && themed'
  ok "the copy takes over, with nothing left of the old one" 'run harbor && themed && [[ ! -e $HOME/Applications/Tanaka.app && -d $HOME/Applications/Harbor.app && $(<$CHECK/profile) == Harbor ]] && grep -q "Harbor Midnight" $settings && ! grep -qi tanaka $settings'
  ok "uninstall all puts everything back and leaves nothing" 'remove all && clean' ;;
refused)
  chmod a-w "$CHECK/Applications/Visual Studio Code.app"   # as if macOS did not let this Terminal change apps
  mv "$CHECK/Applications/Visual Studio Code.app" $CHECK/Applications/A.app
  export REFUSE=password
  ok "it goes on without a password and without the apps" 'print -n s | script -q $CHECK/out $here/install kamkhoi >/dev/null; [[ $(print $state/on/*(:t)) == "folders wallpaper widgets" ]] && grep -q "Going on without it" $CHECK/out && grep -q "App Management" $CHECK/out'
  ok "folders and wallpaper are on, apps are not" '[[ -f "$HOME/Documents$icon" && $(<$CHECK/picture) == *kamkhoi-* && ! -e "$CHECK/Applications/Not In The List.app$icon" ]]'
  ok "uninstall all puts everything back and leaves nothing" 'remove all && clean' ;;
*) echo "no check called '$1'"; exit 2 ;;
esac
(( ! bad )) || echo "  what it said: $CHECK/out"
exit $bad
