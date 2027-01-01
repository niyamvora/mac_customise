#!/bin/zsh
# Installs, switches and removes themes in a pretend home with pretend apps, and looks at the result.
# macOS itself keeps it from writing to your real home and apps. Takes about a minute, and one more the first time.
# usage: shared/check.zsh [fresh] [switch] [mix] [yours] [app] [update] [dmg] [copy] [refused]        no name = all of them, side by side
(( $# )) || set -- fresh switch mix yours app update dmg copy refused
if [[ -z $CHECK ]]; then
  # Kamakura's 4K tram clips once for all: made in every scenario at the same time they take many minutes and most of the memory
  (cd ${0:A:h:h}/themes/kamakura/macbook && mkdir -p build && eval "$(sed -n '/^clips() {/,/^}/p' theme)" && clips) || { echo "the tram clips could not be made"; exit 1 }
  pids=() bad=0
  for s in $@; do CHECK=$(mktemp -d) sandbox-exec -p "(version 1)(allow default)(deny file-write* (subpath \"$HOME\") (subpath \"/Applications\") (subpath \"/Library\") (subpath \"/private/etc\"))" ${0:A} $s & pids+=($!); done
  for p in $pids; do wait $p || bad=1; done
  (( bad )) && echo "NOT ALL OK" || echo "all ok"; exit $bad
fi

! touch $HOME/.check 2>/dev/null || { echo "not shut in, so nothing was tried"; exit 1 }
repo=${0:A:h:h} here=$CHECK/repo; export HOME=$CHECK/home CFFIXED_USER_HOME=$CHECK/home   # the second is what Swift goes by
mkdir -p $CHECK/{bin,cache,Applications} $HOME/{Desktop,Documents,Downloads,Pictures}
cp -cRp $repo $here 2>/dev/null || cp -Rp $repo $here
# the scripts see the pretend apps, and a pretend desktop picture
perl -i -pe 's{(?<![~\w])/Applications}{$ENV{CHECK}/Applications}g; s{build/wallpaper-bin (set|now)}{wallpaper $1}g; s{/Library/PrivilegedHelperTools}{$ENV{CHECK}/tools}g; s{/etc/sudoers.d}{$ENV{CHECK}/rules}g' \
  $here/shared/{theme.zsh,code.zsh,password.zsh,icons.swift,helper.swift} $here/themes/*/macbook/theme $here/app/{*.swift,make} $here/uninstall
perl -i -pe 's{NSScreen\S*flatMap \{ NSWorkspace\.shared\.desktopImageURL\(for: \$0\) \}}{URL(fileURLWithPath: text(URL(fileURLWithPath: "$ENV{CHECK}/picture")))}' $here/app/model.swift
# as if Google Chrome belonged to the administrator, so that it asks for the password. There is no real administrator in here
perl -i -pe 's{/\*\.app\(N/\^U\)}{/Google\\ Chrome.app(N)}; s{ -o root -g wheel}{}' $here/shared/password.zsh
perl -i -pe 's{a\[\.ownerAccountID\] as\? Int}{path.hasSuffix("Google Chrome.app") ? 0 : a[.ownerAccountID] as? Int}' $here/shared/icons.swift

# stands in for every command that would change the real Mac, and writes down what it was asked
cat > $CHECK/bin/stub <<'E'
#!/bin/zsh
print -r -- "${0:t} $*" >> $CHECK/log
case ${0:t} in
  wallpaper) if [[ $1 == set ]]; then print -rn -- $2 > $CHECK/picture; else cat $CHECK/picture; fi ;;
  sudo) if [[ $1 == -n ]]; then shift; grep -q "NOPASSWD: $1 " $CHECK/rules/mac-customise 2>/dev/null || exit 1; else [[ $REFUSE != password ]] || exit 1; fi; exec "$@" ;;   # without the password only what the rule allows
  swiftc|swift|clang|xcrun|xcodebuild|git|python3) exit 1 ;;   # only for `dmg`: a Mac without Apple's tools
  getconf) echo $CHECK/cache/ ;;
  sleep) (( $1 < 10 )) || exec /bin/sleep $1 ;;   # short ones wait for the real apps, long ones hold back a loop
  code) case $1 in --install-extension) mkdir -p $HOME/.vscode/extensions/local.$2:t:r-1.0.0 ;; --uninstall-extension) rm -r $HOME/.vscode/extensions/$2-1.0.0 ;; esac ;;
  defaults) case $3 in "Default Window Settings") cat $CHECK/profile ;; "Window Settings") echo "name = Tanaka; name = Harbor;" ;; esac ;;
  osascript) if [[ "$*" == *"administrator privileges"* ]]; then [[ $REFUSE != password ]] && exec /bin/sh -c $@[-2] || exit 1; elif [[ "$*" == *exists* ]]; then echo true; elif [[ "$*" == *"default settings"* ]]; then print -rn -- $@[-1] > $CHECK/profile; fi ;;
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
run() { $here/install $@ >> $CHECK/out 2>&1; }
remove() { $here/uninstall $@ >> $CHECK/out 2>&1; }
on() { print $(for f in $state/on/*(N); do print -n "${f:t}=$(<$f) "; done) }
themed() { [[ -f "$HOME/Desktop/Holiday$icon" && -f "$HOME/Documents$icon" && -f "$CHECK/Applications/Google Chrome.app$icon" && -f "$CHECK/Applications/Not In The List.app$icon" ]] }
asked() { grep -c "administrator privileges" $CHECK/log }   # how often it wanted the password
g() { git -c user.name=x -c user.email=x -c commit.gpgsign=false -C $@ 2>> $CHECK/out }
clean() { [[ $(find $CHECK/Applications $HOME/{Desktop,Documents,Downloads,Pictures} -name $'Icon\r' | wc -l) -eq 2 && $(<$CHECK/picture) == $CHECK/before.png && $(<$CHECK/profile) == Basic ]] && cmp -s $settings $CHECK/settings || return 1
  local left=($HOME/Library/"Application Support"/{Kamkhoi,Tanaka,Harbor,mac_customise}(N) $HOME/.vscode/extensions/*(N) $HOME/Applications/*(N) $CHECK/Applications/Themes.app(N) $CHECK/{tools,rules}/*(N)); (( ! $#left )) }

case $1 in
fresh)
  ok "an unknown name is refused, with the list" '! run nothing && [[ "$(tail -1 $CHECK/out)" == *kamakura*kamkhoi* ]]'
  ok "uninstall without a theme does nothing" 'remove && clean'
  ok "kamkhoi goes on" 'run kamkhoi && themed && grep -q "Kamkhoi Night" $settings && [[ $(print $state/on/*(:t)) == "apps code folders wallpaper widgets" && $(sort -u $state/on/*) == kamkhoi && -d $HOME/Applications/Kamkhoi.app && $(<$CHECK/picture) == *Kamkhoi/kamkhoi-*.heic && -f $(<$CHECK/picture) ]]'
  ok "projects under git and documents get no icon" '[[ ! -e "$HOME/Desktop/Project$icon" && ! -e "$HOME/Desktop/Letter.rtfd$icon" ]]'
  ok "icons that somebody chose stay" '[[ ! -s "$HOME/Desktop/With Its Own$icon" && ! -s "$CHECK/Applications/With Its Own.app$icon" ]]'
  ok "a second time is fine too, and does not ask for the password again" 'run kamkhoi && themed && [[ $(asked) == 1 ]]'
  h=$CHECK/tools/local.mac-customise.icons a=$CHECK/Applications; mkdir -p $CHECK/x.app $a/Folder; ln -s $CHECK/x.app $a/Link.app
  ok "what may run without the password changes the icon of an app and nothing else" '[[ $(<$CHECK/rules/mac-customise) == "#$UID ALL=(root) NOPASSWD: $h \"\"" ]] && for n in ../x.app Link.app Folder .app None.app "Google Chrome.app/../../x.app" $'"'..\0.app'"'; do ! print -r -- $n$'"'\nxx'"' | $h 2>/dev/null || return 1; done; [[ -z $(ls -A $CHECK/x.app $a/Folder | grep -v ":$") ]] && rm $a/Link.app && rmdir $a/Folder'
  ok "uninstall and just Return changes nothing" 'print | remove && themed'
  ok "uninstall asks again after a wrong number, and takes off only what was picked" 'print "9\n2" | remove && [[ ! -e "$HOME/Documents$icon" && ! -e "$HOME/Desktop/Holiday$icon" && -f "$CHECK/Applications/Google Chrome.app$icon" && $(<$CHECK/picture) == *kamkhoi-* && $(print $state/on/*(:t)) == "apps code wallpaper widgets" ]]'
  ok "without the sign, a painting picked by hand makes way for the one of the hour" 'print -rn $HOME/Library/"Application Support"/Kamkhoi/paintings/night.heic > $CHECK/picture; remove widgets && [[ $(<$CHECK/picture) == *Kamkhoi/kamkhoi-* && ! -e $HOME/Applications/Kamkhoi.app ]]'
  ok "uninstall all puts everything back and leaves nothing" 'print all | remove && clean' ;;
switch)
  ok "kamakura goes on" 'run kamakura && themed && [[ -d $HOME/Applications/Tanaka.app && $(<$CHECK/profile) == Tanaka ]] && grep -q "Tanaka Midnight" $settings'
  ok "Terminal takes changed colours, and otherwise opens no window" 't=$here/themes/kamakura/macbook; : > $CHECK/log; $t/theme on terminal >> $CHECK/out 2>&1 && ! grep -q "^open" $CHECK/log && print >> $t/build/Tanaka.terminal && $t/theme on terminal >> $CHECK/out 2>&1 && grep -q "^open .*Tanaka.terminal" $CHECK/log && [[ $(<$CHECK/profile) == Tanaka ]]'
  ok "kamkhoi takes over" 'run kamkhoi && themed && [[ $(<$state/on/apps) == kamkhoi && $(print $HOME/Applications/*.app(:t)) == Kamkhoi.app && $(<$CHECK/profile) == Basic ]]'
  ok "VS Code's colours are easy on the eyes" 'python3 $here/shared/vscode/eyes.py >> $CHECK/out'
  ok "VS Code changes with it, and both looks stay in its list" 'grep -q "Kamkhoi Night" $settings && grep -q "\"kamkhoi-icons\"" $settings && ! grep -q anaka $settings && [[ $(<$state/on/code) == kamkhoi && -n $(echo $HOME/.vscode/extensions/local.{tanaka,kamkhoi}-*) ]]'
  ok "uninstall takes only VS Code off" 'remove code && themed && cmp -s $settings $CHECK/settings && ! grep -q "no such file" $CHECK/out'
  ok "without the password, that app stays on the list" 'rm -f $CHECK/rules/mac-customise; ! REFUSE=password remove all && [[ $(print $state/on/*(:t)) == apps && -f "$CHECK/Applications/Google Chrome.app$icon" && ! -e "$CHECK/Applications/Not In The List.app$icon" ]]'
  ok "with it, everything is back and nothing is left" ': > $CHECK/log; remove all && clean && grep -q "delete settings set" $CHECK/log'
  print '{\n  "workbench.iconTheme": null\n}' > $settings; cp $settings $CHECK/settings
  ok "file icons that were switched off are off again afterwards" '$here/themes/kamakura/macbook/theme on code >> $CHECK/out 2>&1 && grep -q "\"tanaka-icons\"" $settings && ! grep -q null $settings && remove code && clean' ;;
mix)
  ok "a part that a theme hasn't got is refused before anything changes" '! run apps=kamkhoi desktop=kamkhoi && ! run apps=nothing && clean'
  ok "icons from one theme, wallpaper and folders from the other" 'run apps=kamkhoi wallpaper=kamakura folders=kamakura && themed && [[ "$(on)" == "apps=kamkhoi folders=kamakura wallpaper=kamakura" && $(<$CHECK/picture) == */tanaka-*.heic ]]'
  ok "widgets are told which wallpaper is on" 'l=("${(@f)$(<$state/wallpaper)}"); [[ $l[1] == kamakura && -f $l[2] && $l[6] == 19:30=* && -f ${l[6]#*=} && -f ${l[5]#*=} && $#l == 6 ]]'
  ok "the pup's sign goes with it, and a painting picked there makes way for Kamakura's" 'run widgets=kamkhoi && print -rn ${l[6]#*=} > $CHECK/picture && $here/themes/kamkhoi/macbook/theme follow && [[ $(<$CHECK/picture) == */tanaka-*.heic ]] && remove widgets'
  ok "widgets start again when the wallpaper changes, and only then" 'run widgets=kamkhoi && : > $CHECK/log && run wallpaper=kamkhoi && grep -q "launchctl bootstrap.*kamkhoi" $CHECK/log && : > $CHECK/log && run folders=kamkhoi && ! grep -q launchctl $CHECK/log'
  ok "nothing is drawn again unless something changed" '[[ $(grep -c "^Drawing Kamkhoi" $CHECK/out) == 1 ]] && touch $here/themes/kamkhoi/icons/look.swift && run folders=kamkhoi && [[ $(grep -c "^Drawing Kamkhoi" $CHECK/out) == 2 ]]'
  ok "the other colour theme for VS Code stays when it is put on again" 'run code=kamakura && $here/themes/kamakura/macbook/theme look "Tanaka Day" >> $CHECK/out && run code=kamakura && grep -q "\"Tanaka Day\"" $settings'
  ok "widgets are hidden by name" ': > $CHECK/log; $here/themes/kamakura/macbook/theme hide clock tram >> $CHECK/out && grep -q "defaults write local.tanaka.widgets hidden -array clock tram" $CHECK/log'
  ok "fonts you pick stay when a theme goes on" '$here/shared/fonts.zsh code="Some Mono" code-size=16 >> $CHECK/out && run kamkhoi && grep -q "Some Mono" $settings && grep -q "\"editor.fontSize\": 16" $settings'
  ok "uninstall takes only the fonts off" 'remove fonts && ! grep -q "Some Mono" $settings && grep -q "\"editor.fontSize\": 13" $settings && [[ "$(on)" == "apps=kamkhoi code=kamkhoi folders=kamkhoi wallpaper=kamkhoi widgets=kamkhoi" ]]'
  ok "uninstall all puts everything back and leaves nothing" '$here/shared/fonts.zsh chat="Some Sans" >> $CHECK/out; remove all && clean' ;;
yours)
  mine=$CHECK/mine.png yours=$HOME/Pictures/Themes; touch $mine
  ok "without your say your wallpaper stays: widgets on, started again, and off" 'run widgets=kamkhoi && $here/themes/kamkhoi/macbook/theme follow && remove widgets && [[ $(<$CHECK/picture) == $CHECK/before.png ]] && clean'
  ok "one you choose yourself stays too, whatever goes off" 'run wallpaper=kamkhoi widgets=kamkhoi && print -rn $mine > $CHECK/picture && remove widgets && remove wallpaper && [[ $(<$CHECK/picture) == $mine && -z "$(on)" ]]'
  ok "and comes back after the next theme" 'run wallpaper=kamkhoi && print -rn $mine > $CHECK/picture && run wallpaper=kamakura && [[ $(<$CHECK/picture) == */tanaka-*.heic ]] && remove wallpaper && [[ $(<$CHECK/picture) == $mine ]]'
  ok "one that a theme has left on another Space is not yours, and does not take the place of yours" 'run wallpaper=kamkhoi && left=$(<$CHECK/picture) && run wallpaper=kamakura && print -rn $left > $CHECK/picture && run wallpaper=kamakura && [[ $(<$CHECK/picture) == */tanaka-*.heic ]] && print -rn $left > $CHECK/picture && remove wallpaper && [[ $(<$CHECK/picture) == $mine ]]'
  ok "a theme's painting that was there before is not yours either: then the one of macOS comes back" 'print -rn $here/themes/kamakura/pic/general.png > $CHECK/picture && run wallpaper=kamkhoi && remove wallpaper && [[ $(<$CHECK/picture) == $(readlink -f /System/Library/CoreServices/DefaultDesktop.heic) ]]'
  print -rn -- $CHECK/before.png > $CHECK/picture
  ok "without pictures of your own there is no wallpaper of them" '! run wallpaper=yours && [[ "$(tail -1 $CHECK/out)" == "There are no pictures"* ]] && remove; clean'
  mkdir $yours; for p in morning night; do sips -s format jpeg -Z 900 $here/themes/kamkhoi/pics/$p.png --out "$yours/my $p@2x=1.jpg" >/dev/null; done; cp $yours/*night* $CHECK/third.jpg
  ok "your pictures go on, spread over the day, and nothing else goes off" 'run apps=kamkhoi widgets=kamkhoi && run yours && [[ "$(on)" == "apps=kamkhoi wallpaper=yours widgets=kamkhoi" && $(<$CHECK/picture) == */yours-*.heic ]] && l=("${(@f)$(<$state/wallpaper)}") && [[ $l[1] == yours && -f $l[2] && $l[3] == "6:00=$yours/my morning@2x=1.jpg" && $l[4] == "15:00=$yours/my night@2x=1.jpg" && $#l == 4 ]]'
  ok "a third one joins them" 'old=$(<$CHECK/picture); mv $CHECK/third.jpg $yours/third.JPG && run wallpaper=yours && [[ $(<$CHECK/picture) != $old && $(wc -l < $state/wallpaper) -eq 5 ]] && grep -q "^18:00=.*third.JPG" $state/wallpaper'
  ok "one that the sign brought up counts as ours" 'print -rn $yours/third.JPG > $CHECK/picture && run wallpaper=kamkhoi && [[ $(<$state/previous-wallpaper) == $CHECK/before.png ]]'
  ok "a wallpaper from before there were notes gets one" 'd=$HOME/Library/"Application Support"/Kamkhoi; print -r -- $(<$CHECK/picture) > $d/wallpaper; rm $state/wallpaper; run widgets=kamakura && [[ "$(head -1 $state/wallpaper)" == kamkhoi && ! -e $d/wallpaper && $(<$state/previous-wallpaper) == $CHECK/before.png ]]'
  ok "uninstall all puts everything back and leaves nothing but your pictures" 'remove all && clean && [[ $(print -l $yours/* | wc -l) -eq 3 ]]' ;;
app)   # what its buttons do is at the end of app/app.swift, in `trial`
  ok "the Themes app puts a mixture with your own picture on, and takes all of it off again" '$here/app/make check >> $CHECK/out 2>&1 && clean && [[ $(asked) == 1 ]]'
  t=$CHECK/Applications/Themes.app; mkdir -p $HOME/Applications/Themes.app
  ok "install without a name puts the app with the others, only once, and opens it" 'run && [[ -x $t/Contents/MacOS/Themes && ! -e $HOME/Applications/Themes.app && ! -e $here/app/build/Themes.app ]] && grep -q "^open .*Themes.app" $CHECK/log'
  ok "it keeps its own icon, and the password is not asked again while it is there" ': > $CHECK/log; run apps=kamkhoi folders=kamkhoi && themed && [[ ! -e $t$icon ]] && remove apps folders && run apps=kamkhoi && remove apps && [[ $(asked) == 1 && -z "$(on)" ]]'
  ok "uninstall takes it off again" '[[ -d $t ]] && print 1 | remove && clean' ;;
update)   # from a pretend GitHub
  g $here checkout -qB main && g $here add -A && g $here commit -qm base && g $here remote set-url origin $CHECK/github && g $CHECK clone -q --bare repo github && g $CHECK clone -q github other
  new() { print -r -- "// $1" >> $CHECK/other/$2; g $CHECK/other commit -qam $1; g $CHECK/other push -q }   # what it is called, the file it changes
  news() { $here/shared/update.zsh $(g $here rev-parse HEAD) }
  old=$(g $here rev-parse HEAD); run widgets=kamkhoi
  ok "without anything new it says nothing" '[[ -z "$(news)" ]]'
  new "New window" app/stage.swift; new "Better sign" themes/kamkhoi/macbook/src/widgets.swift; new "Only words" README.md; new "Only the download" app/dmg
  ok "what is new is listed, without what changes nothing" '[[ "$(news)" == $'"'Better sign\nNew window'"' ]]'
  ok "the update comes in, the widgets that are on get the new ones, and the app opens again" ': > $CHECK/log; $here/shared/update.zsh get $old >> $CHECK/out 2>&1 && [[ -z "$(news)" && -x $CHECK/Applications/Themes.app/Contents/MacOS/Themes ]] && grep -q "launchctl bootstrap.*kamkhoi" $CHECK/log && grep -q "^open .*Themes.app" $CHECK/log && [[ "$($here/shared/update.zsh $old)" == "Better sign"* ]]'
  new "Another window" app/stage.swift; print "// mine" >> $here/app/stage.swift
  ok "a file that you have changed is not touched" '[[ "$(news)" == "Another window" ]] && ! $here/shared/update.zsh get $old >> $CHECK/out 2>&1 && [[ "$(tail -1 $here/app/stage.swift)" == "// mine" ]]'
  ok "and with changes of your own there is no news" 'g $here commit -qam mine && [[ -z "$(news)" ]] && ! $here/shared/update.zsh get $old >> $CHECK/out 2>&1 && [[ "$(tail -1 $here/app/stage.swift)" == "// mine" ]]'
  ok "without a network there is none either" 'mv $CHECK/github $CHECK/gone && [[ -z "$(news)" ]]' ;;
dmg)   # the download, on a Mac that has neither this folder nor Apple's tools
  t=$here/app/build/Themes.app kit=$HOME/Library/"Application Support"/Themes
  g $here checkout -qB main && g $here add -A && g $here commit -qm base
  ok "it is built from what is committed" 'print "// mine" >> $here/app/icon.swift && ! $here/app/dmg app >> $CHECK/out 2>&1 && g $here checkout -q app/icon.swift && $here/app/dmg app >> $CHECK/out 2>&1 && codesign --verify --deep --strict $t'
  sed -n 's/^~\/\(Desktop\/[^|]*[^ |]\) *|.*/\1/p' $repo/shared/folders.txt | grep -v '\*' > $CHECK/words; tr / _ < $CHECK/words > $CHECK/names; print -r -- ${repo:h} >> $CHECK/words
  ok "nothing of this Mac is in it" '[[ $(wc -l < $CHECK/words) -gt 5 ]] && ! grep -raqFf $CHECK/words $t && ! find $t | grep -qFf $CHECK/names'
  mkdir $CHECK/none; for c in swiftc swift clang xcrun xcodebuild git python3; do ln -s ../bin/stub $CHECK/none/$c; done; path=($CHECK/none $path); : > $CHECK/log
  ok "it puts a mixture on and takes it off again" '$t/Contents/MacOS/Themes --check >> $CHECK/out 2>&1 && clean && [[ -f $kit/shared/ready && ! -e $kit/app && $(asked) == 1 ]]'
  ok "all of Kamakura goes on from there, and off again" '$kit/install kamakura >> $CHECK/out 2>&1 && themed && [[ -d $HOME/Applications/Tanaka.app && $(<$CHECK/profile) == Tanaka ]] && $kit/uninstall all >> $CHECK/out 2>&1 && clean'
  mkdir $kit/themes/harbor; print old > $kit/shared/ready; print -n > $kit/themes/kamkhoi/macbook/theme
  ok "a newer one replaces what it brought, and leaves a theme that you have added" 'env -u CHECK $t/Contents/MacOS/Themes --check >> $CHECK/out 2>&1 && [[ -d $kit/themes/harbor && -s $kit/themes/kamkhoi/macbook/theme ]] && cmp -s $kit/shared/ready $t/Contents/Resources/kit/shared/ready'
  ok "and none of it needed Apple's tools" '! grep -E "^(swiftc|swift|clang|xcrun|xcodebuild|git|python3) " $CHECK/log' ;;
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
if (( bad )); then echo "  what it said: $CHECK/out"; else cd /; chmod -R u+w "${CHECK:?}"; rm -rf "${CHECK:?}"; fi   # half a gigabyte each
exit $bad
