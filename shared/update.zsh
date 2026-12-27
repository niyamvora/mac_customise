#!/bin/zsh
# Is there something newer on GitHub? The Themes app looks once each time it opens.
#   update.zsh <version>        says what is new, a line for each change. Nothing = it is the newest, or GitHub can't be reached.
#                               <version> is the app's own: the commit it was built from, or the number of a download
#   update.zsh get <version>    gets it: builds the app again and opens it. For a download it opens the page with the new one
cd ${0:A:h:h}
where=niyamvora/mac_customise

if [[ ! -e .git ]]; then   # a download
  [[ $1 != get ]] || exec open https://github.com/$where/releases/latest
  new=$(curl -fsSL -m 10 https://api.github.com/repos/$where/releases/latest 2>/dev/null | plutil -extract tag_name raw -o - - 2>/dev/null) || exit 0
  autoload -Uz is-at-least; [[ ${new#v} != <->.* ]] || is-at-least ${new#v} $1 || echo "Version ${new#v}"
  exit 0
fi

# Only main, and only if all of it is on GitHub or older than what is there. Otherwise somebody is at work in this folder, and nothing gets in their way
export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=/usr/bin/false   # it never asks for a password: without access to the repo there is just no news
main() { [[ $(git branch --show-current) == main ]] && { git merge-base --is-ancestor HEAD origin/main || git merge-base --is-ancestor origin/main HEAD } }
old=$@[-1]; git cat-file -e $old^{commit} 2>/dev/null || old=HEAD
if [[ $1 != get ]]; then
  git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=10 fetch -q origin main 2>/dev/null && main 2>/dev/null || exit 0
  git log --format=%s $old..origin/main -- . ':!*.md' ':!themes/*/android' ':!shared/check.zsh' ':!app/dmg' ':!app/public'   # what changes nothing on a Mac is no news
  exit 0
fi
main || { echo "This folder has changes of its own, so the update has to be merged by hand: $PWD"; exit 1 }
git merge -q --ff-only origin/main || exit 1   # stops before it would touch a file that you have changed
on=$(cat ~/Library/"Application Support"/mac_customise/on/widgets 2>/dev/null)
if [[ -d themes/$on/macbook/src ]] && ! git diff --quiet $old HEAD -- shared/{desk,practice}.swift shared/sounds themes/$on/macbook/src; then themes/$on/macbook/theme on widgets; fi   # they run all the time, so they get the new ones now
exec app/make
