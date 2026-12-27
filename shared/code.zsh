# VS Code's settings: reads or changes one of them and leaves every other line and comment alone. For themes with VS Code colours, and for fonts.zsh.
# Text is given and returned without its quotes. Numbers and null (for "no file icons") are written as they are.
settings=~/Library/"Application Support"/Code/User/settings.json
code="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"

# Leaves $k (where the setting starts) and @v (where its value starts and ends). Only at the top level: the same name inside "[markdown]": { … } is another setting
code_find='my ($d, $k, @v) = 0;
  while (/\G(?:[^"{}\[\]\/]+|\/\/[^\n]*|\/\*.*?\*\/|\/|([{\[])|([}\]])|"((?:[^"\\]|\\.)*)")/gcs) {
    if (defined $1) { $d++ } elsif (defined $2) { $d-- }
    elsif (defined $3 && $d == 1 && $3 eq $ENV{K}) { my $s = $-[0]; if (/\G\s*:\s*("(?:[^"\\]|\\.)*"|[-+.\w]+)/gc) { ($k, @v) = ($s, $-[1], $+[1]); last } }
  }'
code_get() { [[ ! -f $settings ]] || K=$1 perl -0777 -ne $code_find'if (@v) { $_ = substr($_, $v[0], $v[1] - $v[0]); s/\\(.)/$1/g if s/^"(.*)"$/$1/s; print }' $settings }
code_set() {
  [[ -s $settings ]] || { mkdir -p ${settings:h}; print '{\n}' > $settings }
  K=$1 V=$2 perl -0777 -i -pe $code_find'my $n = $ENV{V}; $n = "\"" . ($n =~ s/(["\\])/\\$1/gr) . "\"" unless $n =~ /^(null|-?\d+(\.\d+)?)$/;
    if (@v) { substr($_, $v[0], $v[1] - $v[0]) = $n } else { s/^(\s*\{)\n?/$1\n  "$ENV{K}": $n,\n/m }' $settings
}
code_drop() { [[ ! -f $settings ]] || K=$1 perl -0777 -i -pe $code_find'if (@v) { substr($_, $k, $v[1] - $k) = "\0"; s/^[ \t]*\0[ \t]*,?[ \t]*\n|\0\s*,?//m }' $settings }
