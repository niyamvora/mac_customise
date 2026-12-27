// The only thing in here that ever runs as administrator. It puts a finished icon on one app in /Applications, or takes it off again:
// apps from the App Store and from installers belong to the administrator, so nobody else can change their icon.
// password.zsh puts it where only an administrator can change it, and lets your account run it without asking again. So it has to stay harmless, whoever runs it:
// it opens nothing that it is told about, follows no links, and touches only the one file at the top of an app that holds its icon.
// stdin: the app's name, a line end, and the icon as macOS keeps it in the resource fork of "Icon\r". Without an icon, the one that is there goes.
//        Nothing at all: it only says which version it is. "uninstall" and a line end: it takes itself and its permission away.
import Darwin

func stop(_ why: String) -> Never { fputs("\(why)\n", stderr); exit(1) }

umask(0o022)   // everybody may see the icon
var said: [UInt8] = [], some = [UInt8](repeating: 0, count: 1 << 16)
while case let n = read(0, &some, some.count), n > 0 { said += some[..<n]; if said.count > 4 << 20 { stop("too big for an icon") } }   // they have about 0.3 MB
guard let end = said.firstIndex(of: 10) else { print("1"); exit(0) }   // the version. password.zsh wants the same one, and asks for the password again if it changes
let name = said[..<end], icon = Array(said[(end + 1)...])

if name.elementsEqual("uninstall".utf8) {
    unlink("/etc/sudoers.d/mac-customise"); unlink("/Library/PrivilegedHelperTools/local.mac-customise.icons"); exit(0)
}
// one name, not a path: no "/" and no hidden end in the middle, so that it can't lead out of /Applications
guard name.count > 4, name.count < 256, name.suffix(4).elementsEqual(".app".utf8), !name.contains(47), !name.contains(0) else { stop("not the name of an app") }
let all = open("/Applications", O_RDONLY | O_DIRECTORY), app = openat(all, name.map { CChar(bitPattern: $0) } + [0], O_RDONLY | O_DIRECTORY | O_NOFOLLOW)
guard all >= 0, app >= 0 else { stop("no such app") }

guard unlinkat(app, "Icon\r", 0) == 0 || errno == ENOENT else { stop("macOS keeps the icon") }
func mark(_ file: Int32, _ flag: UInt8, _ on: Bool) -> Bool {   // Finder's marks: 0x40 = out of sight, 0x04 = has an icon of its own
    var info = [UInt8](repeating: 0, count: 32); fgetxattr(file, XATTR_FINDERINFO_NAME, &info, 32, 0, 0)
    info[8] = on ? info[8] | flag : info[8] & ~flag
    return fsetxattr(file, XATTR_FINDERINFO_NAME, info, 32, 0, 0) == 0
}
if !icon.isEmpty {
    let file = openat(app, "Icon\r", O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o644)
    guard file >= 0, fsetxattr(file, XATTR_RESOURCEFORK_NAME, icon, icon.count, 0, 0) == 0, mark(file, 0x40, true) else { unlinkat(app, "Icon\r", 0); stop("macOS does not take the icon") }
}
guard mark(app, 0x04, !icon.isEmpty) else { stop("macOS does not take the icon") }
