#!/bin/zsh
# The fonts in VS Code. No theme ever touches them: these are the ones you pick yourself, in the Themes app or here.
# usage: fonts.zsh                                 which ones are on: code or chat, font, size
#        fonts.zsh code="Geist Mono" chat=Geist    changes these and leaves the rest. Sizes are code-size=14 and chat-size=14
#        fonts.zsh off                             back to the ones from before
set -e
source ${0:A:h}/code.zsh
state=~/Library/"Application Support"/mac_customise
typeset -A keys=(code "editor.fontFamily chat.editor.fontFamily" chat chat.fontFamily code-size editor.fontSize chat-size chat.fontSize)
first() { local f=${1%%,*}; print -rn -- ${${f#[\'\"]}%[\'\"]} }   # the first of a list of fonts, without its quotes

if (( ! $# )); then
  print -r -- "code	$(first "$(code_get editor.fontFamily)")	$(code_get editor.fontSize)"
  print -r -- "chat	$(first "$(code_get chat.fontFamily)")	$(code_get chat.fontSize)"
elif [[ $1 == off ]]; then   # $state/fonts has a file for every setting we changed: what it was, and what we made of it
  for f in $state/fonts/*.font*(N); do
    was=("${(@f)$(<$f)}")
    [[ "$(code_get ${f:t})" != $was[2] ]] || if [[ -n $was[1] ]]; then code_set ${f:t} $was[1]; else code_drop ${f:t}; fi   # changed by hand since then, so it stays
  done
  rm -rf $state/fonts $state/on/fonts; echo "fonts: as before"
else
  for a in "$@"; do [[ -n $keys[${a%%=*}] && $a == *=?* && $a != *[\"\\]* && ( $a != *-size=* || $a == *=<6-72> ) ]] || { echo "Can't use '$a'. $(sed -n 4p $0 | cut -c3-)"; exit 2 }; done
  mkdir -p $state/{on,fonts}; [[ ! -f $settings ]] || cp $settings $state/fonts/settings.json.backup
  for a in "$@"; do for key in ${=keys[${a%%=*}]}; do
    old="$(code_get $key)" new=${a#*=} before=$state/fonts/$key
    if [[ $a != *-size=* ]]; then   # the fonts that stand in when this one is missing stay
      new="'$new'"; [[ $old != *,* ]] || new+=",${old#*,}"; [[ -n $old || $key != editor.* ]] || new+=", Menlo, Monaco, 'Courier New', monospace"
    fi
    if [[ -f $before && "$(sed -n 2p $before)" == $old ]]; then old="$(sed -n 1p $before)"; fi   # ours, so keep what was there before it
    code_set $key $new; print -rl -- "$old" "$new" > $before
  done; done
  print -r -- "your own choice" > $state/on/fonts
  echo "fonts: on. VS Code only finds a font you have just added after you quit and reopen it"
fi
