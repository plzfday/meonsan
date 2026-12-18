# meonsan

**English** | [한국어](README.ko.md)

**A 20-20-20 eye-break reminder for macOS that uses no memory while it waits, because nothing is running.**

Every 20 minutes, meonsan reminds you to look at something at least 20 feet (6 m) away for 20 seconds.
Between reminders there is no process at all: no daemon, no menu bar icon, no background timer.

The name is Korean. *Meon san* (먼 산) means "a distant mountain", and "looking at the distant mountains" is the Korean phrase for staring into the distance.

<p align="center"><img src="docs/notice.png" width="300" alt="The meonsan notice window"></p>

```sh
curl -fsSL https://raw.githubusercontent.com/plzfday/meonsan/main/install.sh | sh
```

That is the whole setup. The first reminder appears 20 minutes later.
The notice is in English or Korean, following your system language.

## Why

When you look at a screen for a long time, your eyes stay focused at a short distance and you blink less.
The 20-20-20 rule is the simplest habit that breaks this.

A team at Aston University sent 20-20-20 reminders to 29 symptomatic computer users for two weeks.
Their digital eye strain and dry eye symptoms decreased.
One week after the reminders stopped, the improvement was gone.[^1]

Knowing the rule is not enough. The reminder has to **stay on** for the effect to last.
So meonsan's first goal is to cost nothing when it runs all day, every day.

## Features

- **Zero resources while waiting.** `launchd`, which macOS already runs, starts meonsan every 20 minutes.
- **33 KB of hand-written arm64 assembly.** The binary starts, shows the notice, and exits. A run usually takes under 0.01 s, and a cold start from disk took no more than 0.3 s.
- **The notice closes itself.** The window disappears after exactly 20 seconds. When it closes, go back to your screen. You do not need to click anything.
- **Quiet when you are away.** If there was no keyboard or mouse input for more than 5 minutes, meonsan skips the notice. You do not come back from a meeting to a stack of windows.
- **Pausing undoes itself.** When you must turn it off, for a talk or a screen share, `meonsan-pause 60` turns it off for 60 minutes only. You cannot forget to turn it back on.
- **No permissions.** meonsan needs no notification permission, no Accessibility permission, and no app bundle.
- **One command to install, one to remove.** No compiler, no Homebrew, and no administrator password.

## Design: the best optimization is a process that does not exist

The project started with one goal: "the program that uses the fewest resources in the world."
The obvious approach is a tiny daemon in assembly.
But macOS does not support static binaries. Whatever the language, a running process holds memory for `dyld` and the system libraries.

So meonsan does not wait at all.

```
launchd (already running on macOS)
   │  every 1200 s
   ▼
meonsan ──▶ any input in the last 5 min? ──no──▶ exit
               │ yes
               ▼
          request a notice with CFUserNotification (closes after 20 s) ──▶ exit immediately
```

macOS's UserNotificationCenter shows and closes the window.
meonsan only sends the request and exits, so it is not running even while the window is on screen.

## Measurements

Does the assembly actually matter? I measured it.
meonsan, a Rust version with the same behavior (`no_std`, `opt-level="z"`, LTO; in `bench/rust`), and empty programs ran 25 times, interleaved, on an Apple Silicon Mac.
The values are medians.

| Program | Max RSS | Memory footprint | Instructions retired | File size |
|---|---|---|---|---|
| **meonsan (arm64 assembly)** | **5,168 KB** | **1,504 KB** | **21.6M** | **33 KB** |
| Rust `no_std` version, same behavior | 5,232 KB | 1,552 KB | 21.7M | 49 KB |
| Empty `main()` + CoreFoundation + IOKit | 5,072 KB | 1,504 KB | 20.8M | |
| Empty `main()` (libSystem only) | 1,648 KB | 1,120 KB | 11.2M | |

96% of the cost of a run is an empty program loading CoreFoundation.
meonsan's own code accounts for about 0.8M instructions and about 96 KB of memory.

Assembly beat Rust on every metric, and for max RSS and footprint the two ranges never overlapped across the 25 runs.
Still, the gap is only 64 KB of max RSS, 48 KB of footprint, and 16 KB of file size.

Removing the resident process saves far more than changing the language.
And all of this cost happens once every 20 minutes, usually for less than 0.01 s.
These measurements ran without the icon.
With the icon, as installed, max RSS grows by 48 KB and the footprint and instruction count stay the same (5 runs).

To measure it yourself, run `make bench` (5 runs) or `bench/run.sh 25`. If a Rust toolchain (`cargo`) is installed, it measures the Rust version too.
Each round shows a real notice window.

## Install

You need an Apple Silicon Mac and nothing else.

```sh
curl -fsSL https://raw.githubusercontent.com/plzfday/meonsan/main/install.sh | sh
```

| To do this | Run this |
|---|---|
| Install with a 30-minute interval | `curl -fsSL .../install.sh \| MEONSAN_INTERVAL=1800 sh` |
| Choose the notice language (`en` or `ko`) | `curl -fsSL .../install.sh \| MEONSAN_LANG=ko sh` |
| Show a notice now | `launchctl kickstart gui/$(id -u)/com.meonsan` |
| Pause for 60 minutes (resumes by itself) | `~/.local/bin/meonsan-pause 60` |
| Resume now | `~/.local/bin/meonsan-pause off` |
| Uninstall | `curl -fsSL .../install.sh \| sh -s -- --uninstall` |

The install script does four things.
It downloads the 33 KB binary from GitHub Releases to `~/.local/bin/meonsan`, writes the `~/.local/bin/meonsan-pause` shell script, writes `~/Library/LaunchAgents/com.meonsan.plist`, and registers it with launchd.
GitHub Actions builds the binary from this repository's source (`.github/workflows/release.yml`).
The script does not use `sudo`, and running it again overwrites the same files.

### Build from source

If you have the Xcode Command Line Tools (`clang`), you can build it yourself.

```sh
git clone https://github.com/plzfday/meonsan && cd meonsan
make install      # make uninstall to remove
```

## Customize

| To change | Where |
|---|---|
| Interval (default 1200 s) | The `MEONSAN_INTERVAL` environment variable at install time |
| Away threshold (default 5 min) | `movz/movk x9` in `asm/meonsan.s` (nanoseconds) |
| How long the window stays (default 20 s) | `fmov d0, #20.0` in `asm/meonsan.s` |
| Notice language | `MEONSAN_LANG=en` or `ko` at install time (default: your system language) |
| Notice text | The last two `<string>` entries in `~/Library/LaunchAgents/com.meonsan.plist`. Reload with `launchctl bootout gui/$(id -u)/com.meonsan` and then `launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.meonsan.plist` |
| Icon | Edit `assets/make-icon.swift` and run `make icon`, or replace `assets/icon.png` with any PNG |

After you change the source, run `make install` again.

## Limitations

- **Apple Silicon only.** It does not run on Intel Macs.
- **"Every 20 minutes", not "after 20 minutes of continuous use".** Counting continuous use needs a resident process, and that would break the zero-resource goal.
- **The notice takes keyboard focus.** While the notice is on screen, what you type does not reach your app. Enter does not close the notice, and when it closes, focus returns to your app. See [docs/manual-test.md](docs/manual-test.md) to test this yourself.
- **The notice appears in Do Not Disturb.** This is on purpose: focused work is when your eyes need the break most. Reading the Focus state would also need a permission. When you must turn it off, use `meonsan-pause`.
- **Screen recordings capture the notice.** Sharing your whole screen probably shows it too (not tested). Before a talk or a screen share, run `meonsan-pause`.
- **After waking from sleep**, launchd runs the missed job right away, so a notice can appear early. The away check filters out most of these.

[^1]: Talens-Estarelles C. et al., "The effects of breaks on digital eye strain, dry eye and binocular vision: Testing the 20-20-20 rule", *Contact Lens and Anterior Eye* 46(2), 2023. [PubMed 35963776](https://pubmed.ncbi.nlm.nih.gov/35963776/). This was a small study with no control group, and tear film and ocular surface measurements did not change.

## License

MIT. See [LICENSE](LICENSE).
