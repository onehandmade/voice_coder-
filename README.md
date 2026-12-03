# MAS Comfort Pack V2

Two small submods for **[Monika After Story](https://github.com/Monika-After-Story/MonikaModDev)** (the Doki Doki Literature Club mod) that make it calmer and less stressful to play.

> ## ⚠️ UNTESTED
> These submods were written from reading the Monika After Story source code, but they have **not been tested in the actual game yet**. Use them at your own risk.
> **Back up your save data first** (the `DDLC-...` folder in `%AppData%\RenPy`) and try them on a copy of the game, not your only save. Bug reports are welcome.

> ## 🤖 AI WARNING
> The code in this package was **written by an AI** (Claude, made by Anthropic), working from the public Monika After Story source code, with me (Dani) directing what it should do. AI-written code can contain mistakes that look correct, and it was only checked by reading the MAS source and by testing the logic outside the game, never inside MAS itself. Please read the two small `.rpy` files before you install them if you can, and keep your backup.

## What's inside

### No Scares
Turns off the scary content:
- jump scares inside the scary stories
- the Sayori / Yuri / Natsuki name scares
- the glitch greeting and the ghost greeting
- the scary stories themselves
- the random "Horror genre" topic

It edits no MAS files. It only sets MAS's own flags and locks MAS's own scary events every time MAS starts, so anything MAS unlocks later is locked again. Each part has its own switch in the game menu (see **Settings**), and switching a part off puts back what the submod had changed.

### Gentle Quit
Closing the game without telling Monika goodbye no longer costs affection and no longer creates an apology you have to give. This is for people who can't always say goodbye first, or who simply need to close the game quickly.

Note: with this installed, real crashes also get no special crash greeting.

Note: some MAS scenes close the game by themselves, such as the ghost greeting. Those already count as a normal close in MAS, so they never cost affection with or without this submod.

## Settings

Everything is controlled from the **Submods** page in the game menu. No file editing needed. Both submods are on by default.

| Submod | Switch |
|---|---|
| No Scares | Jump scares in the scary stories |
| No Scares | Name scares (Sayori / Yuri / Natsuki) |
| No Scares | Glitch and ghost greetings |
| No Scares | Scary stories |
| No Scares | Random horror topic |
| Gentle Quit | No affection loss when closing without a goodbye |
| Gentle Quit | Skip Monika's "you closed me suddenly" dialogue (off = she still mentions it, but nothing is lost) |

No Scares changes apply the next time you start the game.

## Install

1. Back up your save data (see the warning above).
2. Copy the `game` folder from this package into your Monika After Story folder (the one containing `DDLC.exe`) and let it merge.
3. Start MAS. You can install either submod or both, then open the **Submods** page in the game menu to change the options.

## Uninstall

Switch the options off in the Submods page first (this puts things back), then delete `game/Submods/NoScares` and/or `game/Submods/GentleQuit`.

## Compatibility

Written for **MAS 0.12.x** (Ren'Py 6 / Python 2). Newer Python 3 builds of MAS use a different submod header and are not supported yet.

## About

Made by **Dani**, who is mobility-impaired (*mozgássérült*), as part of building game-accessibility tools where game companies don't.
