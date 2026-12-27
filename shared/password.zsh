#!/bin/zsh
# Asks for your password once, so that nothing ever has to ask for it again.
# Apps from the App Store and from installers belong to the administrator, and only an administrator may change their icon. With your password, helper.swift goes
# where nobody else can change it, and macOS lets your account run that one program without a password. It can do nothing but change the icon of an app.
#   password.zsh           asks, unless that has been done or no app needs it
#   password.zsh revert    the same, for taking icons off: only if one of those apps has an icon of ours
#   password.zsh off       takes the program and the permission away again. Does not ask
cd ${0:A:h}
helper=/Library/PrivilegedHelperTools/local.mac-customise.icons rule=/etc/sudoers.d/mac-customise
ready() { [[ "$(sudo -n $helper </dev/null 2>/dev/null)" == 1 ]] }   # the version in helper.swift
if [[ $1 == off ]]; then ! ready || print uninstall | sudo -n $helper; exit 0; fi

theirs=(/Applications/*.app(N/^U)) ours=(${(f)"$(cat ~/Library/"Application Support"/mac_customise/icons.txt 2>/dev/null)"})
[[ $1 != revert ]] || theirs=(${theirs:*ours})
(( $#theirs )) && ! ready || exit 0
[[ -x build/helper && ! helper.swift -nt build/helper ]] || { mkdir -p build && swiftc -O helper.swift -o build/helper } || exit 1

# ponytail: one account. A second one on the same Mac takes the permission over, and the first is asked again. A file for each account if that ever happens
install='set -e; umask 022; mkdir -p "${1%/*}" "${2%/*}"; /usr/bin/install -o root -g wheel -m 755 "$3" "$1"
umask 227; echo "#$4 ALL=(root) NOPASSWD: $1 \"\"" > "$2.new"; /usr/sbin/visudo -cqf "$2.new"; mv -f "$2.new" "$2"'   # sudo does not read files with a dot in their name
why="$#theirs of your apps came from the App Store or an installer, and only an administrator may change their icon."
if [[ -t 0 ]]; then
  echo "$why Type your Mac password, only this one time. Nothing shows while you do. Control-C goes on without them."
  trap : INT; sudo /bin/sh -c $install sh $helper $rule $PWD/build/helper $UID; trap - INT   # Control-C ends the question, not everything
else   # from the Themes app: macOS asks in a window of its own
  echo "macOS asks for your password, only this one time…"
  osascript -e 'on run a' -e 'do shell script (item 1 of a) with prompt (item 2 of a) with administrator privileges' -e 'end run' \
    "/bin/sh -c ${(qq)install} sh ${(qq)helper} ${(qq)rule} ${(qq)PWD}/build/helper $UID" "$why Themes needs your password for that, only this one time." &>/dev/null
fi
ready || { echo "Going on without it. Those apps stay as they are."; exit 1 }
