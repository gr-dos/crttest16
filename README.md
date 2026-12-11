# crttest16

Full-screen colour patterns for testing a CRT monitor from DOS: solid
red, green, blue, white, black and grey, for checking colour purity
before and after degaussing, on real hardware with a VGA or MCGA.

`CRTTEST.COM` is 8086 assembly built with NASM, about 1.5 KB, with no
runtime, data files, TSR, mouse or network. It is part of the
[gr-dos](https://github.com/gr-dos) utilities and follows
[hello16](https://github.com/gr-dos/hello16)'s conventions in its
layout 2 (assembly only). The project is `crttest16`; on DOS the
program is `CRTTEST.COM`, without the 16.

## Usage

    crttest              run the test (starts on the key help)
    crttest --help       show help (also -h, -?, /?)
    crttest --version    show version

| Key | Action |
|---|---|
| Right, Space | next pattern |
| Left | previous pattern |
| 1 to 6 | red, green, blue, white, black, grey |
| H, ?, F1 | the key help |
| Esc (or Ctrl+C) | exit, back to the original video mode |

crttest starts on its help screen, so nothing bright appears until you
ask for it. From the help, a digit shows that pattern, and any other
key (Right, Space, Enter, ...) shows the current one: red at the start,
otherwise the last one shown. The patterns wrap around: Right after grey
is red, Left from red is grey.

The patterns are the whole screen in one colour, with no text, cursor
or other marks on them. The help is a separate screen.

The exit status is 0 after a test, 1 for a bad option or operand (with
a message on standard error, GNU style, as in the other gr-dos
utilities), and 2 when the display is not supported (below).

## Patterns

Each pattern is drawn in VGA mode 13h by setting one entry of the DAC
(the VGA's colour table) to these values, out of 63, and filling the
screen with it:

| Key | Pattern | Red | Green | Blue |
|---|---|---:|---:|---:|
| 1 | red | 63 | 0 | 0 |
| 2 | green | 0 | 63 | 0 |
| 3 | blue | 0 | 0 | 63 |
| 4 | white | 63 | 63 | 63 |
| 5 | black | 0 | 0 | 0 |
| 6 | grey | 32 | 32 | 32 |

So the primaries are full intensity on one gun and nothing on the other
two, and white is all three at full intensity. Grey is half the DAC's
output voltage on each gun, which looks darker than half as bright
because of the CRT's gamma.

The border (overscan) stays black: it shows DAC entry 0, which crttest
never changes. On most monitors it is a few pixels wide and hidden under
the bezel once the picture is sized to fill the tube.

## Supported adapters and modes

crttest asks the video BIOS for its display combination
(`INT 10h AX=1A00h`) and runs only when the active display is

- a VGA with a colour (analogue) display (code 08h): any VGA or SVGA,
  such as the eBox-2300's, or
- an MCGA with a colour display (code 0Ch): the IBM PS/2 Model 25 and
  30.

It uses one mode, the standard BIOS mode 13h: 320x200 in 256 colours,
shown as 400 lines at 70 Hz with a 31.5 kHz line rate. That is a
standard VGA and MCGA timing, which VGA and MCGA displays take, as do
multisync monitors whose range covers those scan rates (check the
monitor's specification if it is not sold as VGA compatible). crttest
never programs a timing of its own: the only modes it sets are 13h and,
on exit, the mode it started in, both through the BIOS.

Anything else, crttest refuses without changing the screen and exits
with status 2:

    crttest: needs a VGA or MCGA with a colour display

This covers MDA, Hercules, CGA, EGA, and a VGA or MCGA driving a
monochrome display, on which the colour patterns would mean nothing.
CGA and EGA patterns, with their more limited palettes, and higher
resolution VESA modes are planned (see [Not yet](#not-yet)).

## What is put back on exit

On Esc, crttest sets the BIOS video mode it started in. If that was a
colour text mode (modes 0 to 3) it also puts back the text that was on
the screen and the cursor position, so the DOS prompt comes back as it
was. Limitations:

- Only the active page's text is kept, and it is put back on page 0.
- Setting the mode resets the font, the palette and the number of rows
  to that mode's defaults. A 43- or 50-line screen comes back as 25
  lines, and then its text is not put back (it is a different size).
  Run `MODE CO80,50` (or your usual command) again afterwards.
- A graphics mode is set again, but its picture is not put back: the
  program that drew it has to redraw it.
- Ctrl+Break is not handled specially: crttest reads the keyboard
  through the BIOS and calls DOS only to exit, after it has put the
  screen back.

## Checking colour purity

Colour purity is whether each gun's beam lands only on its own colour
of phosphor. On a CRT that has been magnetised (moved, turned, or near
a speaker or magnet), a solid colour shows blotches of another colour,
usually near the corners. On an aperture grille tube such as a
Trinitron the stripes are vertical, so a purity error often shows as a
vertical band of the wrong tint.

1. Let the monitor warm up for 15 to 30 minutes. Purity and convergence
   drift while it does.
2. Face the monitor the way it will be used; the earth's field matters.
   Move speakers, transformers and other monitors away.
3. Run `crttest` and press `1` for red. Look for patches that are not
   pure red: orange or yellow (green landing) or magenta (blue landing).
   Red is the usual first check.
4. Press `2` and `3` for green and blue and look in the same way.
5. Press `4` for white: it should be the same tint all over. A tinted
   patch here, with the primaries clean, can still be purity that
   changes with beam current (white drives all three guns hard), heat
   (the mask or grille warming and moving), or a uniformity or white
   balance problem. Let the monitor settle on white for a few minutes
   and look again. A solid field says little about convergence, which
   shows at edges and in fine detail: check it with a grid or fine
   text, not with these patterns.
6. Degauss: use the monitor's degauss button or menu, or a degaussing
   coil, then wait about 20 minutes before degaussing again (the
   built-in coil's thermistor has to cool). Repeat steps 3 to 5 and
   compare. Photographs of each colour before and after, from the same
   spot, make the comparison easier.
7. `5` (black) shows the raster and any glow or retrace lines with the
   brightness and contrast as set; `6` (grey) shows uniformity at mid
   brightness, where blotches are easier to see on some tubes than at
   full white.

If degaussing does not remove a purity error, the tube may need its
purity rings adjusted, or the shadow mask or aperture grille may be
damaged; that is service work inside the monitor, with high voltage.

Do not leave a bright pattern, white especially, on the screen longer
than you need: return to the help screen (`H`) or exit between checks.
A static bright field ages the phosphor evenly, which matters less than
a static image, but it is still wear for no gain, and it heats the
shadow mask (or grille), which itself shifts purity on a long session.

## Requirements

- An 8086 or later. `crttest.asm` is assembled with `cpu 8086`, so NASM
  refuses any later instruction, and the tests run on DOSBox-X's 8086
  CPU.
- DOS 2.0 or later.
- A VGA or MCGA with a colour display (above).
- Memory: the 1.5 KB program, its 256-byte PSP and an 8 KB buffer for
  the text screen, about 10 KB, plus its stack.

## Building and testing

On Linux, with GNU make, NASM and DOSBox-X:

    make            build crttest.com
    make test       run tests/run.sh under DOSBox-X
    make clean

`VERSION` holds the version, compiled in and printed by `--version`:

    crttest (dos-crttest16) 0.01

There is no C reference program, so `tests/run.sh` is the
specification. It runs crttest in headless DOSBox-X sessions on the 8086
CPU, emulating an S3 SVGA, a plain VGA, an MCGA, an EGA, a CGA and a
Hercules card. Keys are typed by `tests/keys.asm`, a TSR that answers the
BIOS keyboard reads from a script and, before each one, records the
display: the mode, and in mode 13h the DAC colour of the screen and
whether anything else is on it. Before crttest starts, `tests/snap.asm`
puts the cursor where no mode set would (row 10, column 33) and records
the display; after it exits, it records the display again and saves the
text screen, to check that the mode, text and cursor are back. `tests/err2out.asm` (from hello16)
captures standard error. `KEEP=1` keeps the work directory.

What the tests cannot see is the picture on a real monitor: they check
what crttest asks the hardware to show, not how a monitor shows it. See
[Validation](#validation).

The hello16 conventions apply:

- `main` is protected: it changes only by a pull request whose `test`
  check (`.github/workflows/ci.yml`) passes, with no bypass for
  administrators, force pushes or deletion.
- Versions are MS-DOS style: 0.01, 0.02, ... 1.00.
- `.github/workflows/release.yml` runs on every push to `main`. When
  `VERSION` names a version without a complete release (the tag
  `v<VERSION>`, a published release and `crttest.com` attached), it
  builds and tests that commit and `scripts/release` adds what is
  missing. A failed release is recovered by re-running the workflow;
  see hello16's README, rule 7, for the details. Because GitHub's list
  of releases can lag a change by a few seconds, the script looks again
  for up to about 30 seconds after creating the release or uploading
  before it decides the change is missing.
  `tests/release.sh` tests `scripts/release` with stub `git` and `gh`,
  and CI runs it.

## Validation

| Where | Status |
|---|---|
| DOSBox-X, S3 SVGA, VGA, MCGA (8086 CPU) | `make test`: every key, patterns, help, exit and restore |
| DOSBox-X, EGA, CGA, Hercules | `make test`: refused, screen untouched |
| eBox-2300 (VGA) | not yet tested |
| NuXT / phaistos (VGA) | not yet tested |

## Not yet

Planned after this first version, from
[issue #1](https://github.com/gr-dos/crttest16/issues/1):

- greyscale ramps, colour bars and gradients;
- white crosshatch and dots for convergence, a geometry grid, border and
  aspect-correct circle, and fine text for focus;
- adjustable intensity for the patterns where it makes sense;
- CGA and EGA support, with their palette limits documented;
- VESA SVGA modes, chosen only from the modes the BIOS lists as
  supported, for high-resolution multisync monitors.

## Files

- `crttest.asm`: the program
- `Makefile`: the NASM build (`make`, `make test`, `make clean`)
- `VERSION`: the version, compiled in and printed by `--version`
- `tests/run.sh`: the test suite, run under DOSBox-X by `make test`
- `tests/keys.asm`, `tests/snap.asm`, `tests/snap.inc`: fixtures that
  type keys and record the display
- `tests/err2out.asm`: fixture that captures standard error
- `scripts/release`: decide on and carry out a release (run by
  `release.yml`)
- `tests/release.sh`: tests of `scripts/release`, run by CI
- `.github/workflows/ci.yml`: build and test on PRs and pushes to `main`
- `.github/workflows/release.yml`: tag and release when `VERSION` names
  a version without a complete release

## License

MIT. See `LICENSE`.
