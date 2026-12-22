# tegami 手紙

**Letters to your future self, sealed until their day.**

Write a letter to the person you'll be in a year, or next spring, or on New Year's Day. tegami seals it in wax and keeps it in a box on a lamplit desk, with each envelope showing how long it has left to wait. On the day, its envelope starts to glow. Press enter, and the seal cracks, the flap lifts, the letter slides out, and your own words from long ago are typed onto the page.

![three letters in the box: one ready, two still sealed](docs/preview.png)

![breaking the seal](docs/opening.png)

![a letter from a year ago](docs/letter.png)

## Install

**macOS 13 or later**, Apple Silicon or Intel, in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/tegami/main/install.sh | sh
tegami write
```

**Windows 10 or 11**, in PowerShell or Windows Terminal:

```powershell
irm https://raw.githubusercontent.com/binaryofbaaj/tegami/main/install.ps1 | iex
```

On Windows, letters open in Notepad unless you set `EDITOR`.

**From source:** `git clone https://github.com/binaryofbaaj/tegami && cd tegami && make install` (on Windows, with [Swift](https://www.swift.org/install/windows/) installed: `.\build.ps1`)

**Uninstall:** `rm ~/.local/bin/tegami`. Your letters stay in `~/.local/state/tegami` until you remove that folder too. (on Windows: `Remove-Item -Recurse $env:LOCALAPPDATA\Programs\tegami`)

## Use

```sh
tegami write                        # write in your editor, then choose when it opens
tegami write --open "in 1 year"     # or choose up front
echo "Did the basil survive?" | tegami write --open "next summer"
tegami                              # the box: ←→ choose, enter opens one that's ready
tegami list                         # when each letter opens
tegami read 1                       # read one you've already opened
tegami --line                       # ✉ 3 sealed · next opens in 6 months
```

When it opens: `in 1 year`, `in 6 months`, `in 3 weeks`, `in ten days`, `tomorrow`, `next week`, `next month`, `next year`, `next spring` (also summer, autumn, winter), `new year`, or a date such as `2027-06-01`. Letters open at 8 in the morning on their day.

`tegami write` opens `$VISUAL` or `$EDITOR` (nano if neither is set). Save and close to seal; leave it empty to change your mind.

To hear about a letter on the day, put `tegami --line` in your shell's startup file. On a day one is waiting, it says *✉ a letter from 1 year ago is ready to open*.

## How sealed is sealed?

You can't open a letter in tegami before its day, and the text isn't stored in plain sight, so you won't spoil it by glancing into the folder. It isn't encrypted, though: it's your own letter on your own Mac, and you could read it early if you tried. The seal is a promise to yourself, which is the point. Nothing ever leaves your Mac.

## Build

```sh
make            # .build/tegami
make install    # ~/.local/bin/tegami
make dist       # universal release package: dist/tegami-macos.tar.gz
.\build.ps1 -Package   # Windows release package: dist\tegami-windows-x64.zip
```
