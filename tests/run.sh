#!/bin/sh
#
# Test crttest.com under DOSBox-X, on its 8086 CPU.
#
# Each session runs one batch file (steps.bat) in a headless DOSBox-X
# emulating one display adapter, and the results are checked on the
# host afterwards.  Step N records crttest's exit status in RN.TXT (via
# rc.bat) and its standard output in ON.TXT, or both standard output
# and standard error in ON.TXT when run under err2out.com.  rc.bat uses
# goto rather than "if errorlevel N echo ... >file" because the
# DOSBox-X shell opens the redirection even when the test is false.
#
# The keys are typed by keys.com, a TSR that answers INT 16h reads from
# a script and, before each one, appends a record of the display to
# SNAP.BIN: the mode, and in mode 13h the colour of the screen and
# whether anything else is on it.  Each session first puts the cursor
# somewhere a mode set would not (row 10, column 33) with snap.com, which
# records the display as it is before crttest starts.  After crttest
# exits, snap.com records it again and saves the text screen in
# SCREEN.BIN, to check that the original mode, text and cursor are back.
# Nothing between the two writes to the screen.  See tests/snap.inc.
#
# To add a test: add a step to a session's steps.bat (command, then
# "call rc N") and the matching rc/expect/check lines below it.
#
# Usage: tests/run.sh path/to/crttest.com FIXTURE-DIR
#        FIXTURE-DIR holds keys.com, snap.com and err2out.com
# Environment: DOSBOX (default dosbox-x), KEEP=1 to keep the work
#              directory.

set -u

top=$(cd "$(dirname "$0")/.." && pwd)
prog=${1:-$top/crttest.com}
fixtures=${2:-$top/tests}
DOSBOX=${DOSBOX:-dosbox-x}
version=$(cat "$top/VERSION")

command -v "$DOSBOX" >/dev/null || { echo "$DOSBOX not found" >&2; exit 2; }
for f in "$prog" "$fixtures/keys.com" "$fixtures/snap.com" "$fixtures/err2out.com"; do
    [ -f "$f" ] || { echo "$f not found" >&2; exit 2; }
done
prog=$(cd "$(dirname "$prog")" && pwd)/$(basename "$prog")
fixtures=$(cd "$fixtures" && pwd)

work=$(mktemp -d "${TMPDIR:-/tmp}/crttest.XXXXXX")
pass=0
fail=0
LC_ALL=C
export LC_ALL

ok()     { pass=$((pass + 1)); }
not_ok() { echo "FAIL: $*"; fail=$((fail + 1)); }

# session NAME MACHINE < steps.bat: run the steps in a new directory
# $work/NAME on DOSBox-X's MACHINE, and change to that directory
session() {
    dir=$work/$1
    mkdir "$dir" || exit 2
    cp "$prog" "$dir/crttest.com" &&
    cp "$fixtures/keys.com" "$fixtures/snap.com" "$fixtures/err2out.com" "$dir" ||
        exit 2
    cat > "$dir/rc.bat" <<'EOS'
@echo off
if errorlevel 3 goto rc3
if errorlevel 2 goto rc2
if errorlevel 1 goto rc1
echo rc0 >c:\r%1.txt
goto end
:rc1
echo rc1 >c:\r%1.txt
goto end
:rc2
echo rc2 >c:\r%1.txt
goto end
:rc3
echo rc3 >c:\r%1.txt
:end
EOS
    { printf '@echo off\r\n'; sed 's/$/\r/'; } > "$dir/steps.bat"
    (cd "$dir" &&
        SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy timeout 300 \
        "$DOSBOX" -defaultconf -silent -nogui -nomenu \
        -set "dosbox machine=$2" \
        -set "cputype=8086" -set "core=normal" \
        -set "cpu cycles=max" \
        -c "mount c \"$dir\"" -c "c:" \
        -c "steps.bat" -c "exit" >dosbox.log 2>&1)
    cd "$dir" || exit 2
    current=$1
}

# check NAME COMMAND...
check() {
    name=$1
    shift
    if "$@"; then ok; else not_ok "$current: $name"; fi
}

# rc STEP EXPECTED-STATUS
rc() {
    got=$(tr -d ' \r' < "R$1.TXT" 2>/dev/null | sed 's/^rc//')
    if [ "$got" = "$2" ]; then
        ok
    else
        not_ok "$current: step $1: exit status ${got:-missing}, expected $2"
    fi
}

# expect STEP < expected-lines; compares ON.TXT with CRs removed
expect() {
    tr -d '\r' < "O$1.TXT" 2>/dev/null > got.txt
    cat > want.txt
    if cmp -s got.txt want.txt; then
        ok
    else
        not_ok "$current: step $1: output differs"
        diff want.txt got.txt | sed 's/^/    /'
    fi
}

# screens < expected-lines: the records in SNAP.BIN, one a line:
#   red, green, blue, white, black, grey  mode 13h, the screen all one
#                                          colour, from the DAC values
#                                          of that pattern
#   help                                   mode 13h, black with text
#   mode XX at ROW,COLUMN                  any other mode, and the
#                                          cursor of its active page
screens() {
    od -An -v -tu1 -w10 SNAP.BIN 2>/dev/null | awk '
        $1 != 19 { printf "mode %02x at %d,%d\n", $1, $9, $10; next }
        {
            pix = $2; rgb = $3 "," $4 "," $5; other = $7 + 256 * $8
            if (pix == 0 && rgb == "0,0,0" && other > 0) { print "help"; next }
            name = "?"
            if (rgb == "63,0,0")   name = "red"
            if (rgb == "0,63,0")   name = "green"
            if (rgb == "0,0,63")   name = "blue"
            if (rgb == "63,63,63") name = "white"
            if (rgb == "0,0,0")    name = "black"
            if (rgb == "32,32,32") name = "grey"
            if (pix != 1 || other != 0 || name == "?")
                name = "pixel " pix " rgb " rgb " other " other
            print name
        }' > got.txt
    cat > want.txt
    if cmp -s got.txt want.txt; then
        ok
    else
        not_ok "$current: screens differ"
        diff want.txt got.txt | sed 's/^/    /'
    fi
}

# text TEXT: SCREEN.BIN's characters (every other byte) start with TEXT
text() {
    got=$(od -An -v -tu1 SCREEN.BIN 2>/dev/null | tr -s ' ' '\n' | grep . |
        awk -v n=${#1} 'NR % 2 == 1 && NR < 2 * n { printf "%c", $1 }')
    if [ "$got" = "$1" ]; then
        ok
    else
        not_ok "$current: screen starts '$got', not '$1'"
    fi
}

# ------------------------------------------------------------------
# options, and Esc at once, on the default SVGA

session options svga_s3 <<'EOS'
crttest --help >o1.txt
call rc 1
crttest -h >o2.txt
call rc 2
crttest -? >o3.txt
call rc 3
crttest /? >o4.txt
call rc 4
crttest --version >o5.txt
call rc 5
crttest --help extra >o6.txt
call rc 6
>o7.txt err2out crttest.com --bogus
call rc 7
>o8.txt err2out crttest.com extra
call rc 8
>o9.txt err2out crttest.com -
call rc 9
crttest --HELP >o10.txt
call rc 10
cls
echo MARKER
snap c0A21
keys 1B
crttest >o11.txt
call rc 11
snap
EOS

rc 1 0
check "help" grep -q '^Usage: crttest' O1.TXT
check "help names the keys" grep -q 'Esc  *exit' O1.TXT
for n in 2 3 4 6; do
    rc $n 0
    check "step $n: same as --help" cmp -s O1.TXT O$n.TXT
done
rc 5 0
expect 5 <<EOS
crttest (dos-crttest16) $version
EOS
rc 7 1
expect 7 <<'EOS'
crttest: unrecognized option '--bogus'
Try 'crttest --help' for more information.
EOS
rc 8 1
expect 8 <<'EOS'
crttest: extra operand 'extra'
Try 'crttest --help' for more information.
EOS
rc 9 1
check "step 9: '-' is an option" grep -q "unrecognized option '-'" O9.TXT
rc 10 1
expect 10 < /dev/null

rc 11 0
expect 11 < /dev/null
screens <<'EOS'
mode 03 at 10,33
help
mode 03 at 10,33
EOS
text MARKER

# ------------------------------------------------------------------
# every key, on the default SVGA (an S3 with a VGA BIOS)
#
# The help comes first.  Right, Left, Space and any other key leave it
# for the current pattern (red at the start); a digit, for that one.

session keys svga_s3 <<'EOS'
cls
echo MARKER
snap c0A21
keys 4D00 4D00 4D00 4D00 4D00 4D00 4D00 4B00 31 32 33 34 35 36 20 68 61 61 4B00 3B00 30 3F 4D00 48 4DE0 4DE0 1B
crttest >o1.txt
call rc 1
snap
EOS

rc 1 0
expect 1 < /dev/null
screens <<'EOS'
mode 03 at 10,33
help
red
green
blue
white
black
grey
red
grey
red
green
blue
white
black
grey
red
help
red
red
grey
help
grey
help
grey
help
grey
red
mode 03 at 10,33
EOS
text MARKER

# ------------------------------------------------------------------
# a plain VGA, started in 40-column mode 01h

session vgaonly vgaonly <<'EOS'
snap m01
echo MARKER
snap c0A21
keys 34 1B
crttest >o1.txt
call rc 1
snap
EOS

rc 1 0
expect 1 < /dev/null
screens <<'EOS'
mode 01 at 0,0
mode 01 at 10,33
help
white
mode 01 at 10,33
EOS
text MARKER
check "40-column screen restored" test "$(wc -c < SCREEN.BIN)" -eq 2048

# Ctrl+C exits as Esc does
session ctrlc svga_s3 <<'EOS'
snap c0A21
keys 32 2E03
crttest >o1.txt
call rc 1
snap
EOS

rc 1 0
screens <<'EOS'
mode 03 at 10,33
help
green
mode 03 at 10,33
EOS

# ------------------------------------------------------------------
# MCGA

session mcga mcga <<'EOS'
cls
echo MARKER
snap c0A21
keys 33 1B
crttest >o1.txt
call rc 1
snap
EOS

rc 1 0
expect 1 < /dev/null
screens <<'EOS'
mode 03 at 10,33
help
blue
mode 03 at 10,33
EOS
text MARKER

# ------------------------------------------------------------------
# unsupported adapters: a message, status 2, and the screen untouched

# DOSBox-X's Hercules BIOS reports mode 03h and has no memory at B800h,
# so there only the message and status are checked.
for m in ega cga hercules; do
    session $m $m <<'EOS'
cls
echo MARKER
snap c0A21
keys 31 1B
>o1.txt err2out crttest.com
call rc 1
snap
EOS
    rc 1 2
    expect 1 <<'EOS'
crttest: needs a VGA or MCGA with a colour display
EOS
    [ $m = hercules ] && continue
    screens <<'EOS'
mode 03 at 10,33
mode 03 at 10,33
EOS
    text MARKER
done

# ------------------------------------------------------------------

echo "$pass passed, $fail failed"
if [ "$fail" -ne 0 ] || [ "${KEEP:-0}" = 1 ]; then
    echo "work directory: $work"
else
    rm -rf "$work"
fi
[ "$fail" -eq 0 ]
