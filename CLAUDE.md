# Hexmaw

Hexmaw, a first-person, real-time roguelike (Daggerfall dungeons, Hexen combat), in
Common Lisp on [Trial](https://shirakumo.github.io/trial). The brief is at
https://claude.ai/artifact/MikuSfUo5bY4Au8CHie4XG; what is done and what comes next is in
`ROADMAP.md` (working notes, gitignored, so only in the main checkout), which supersedes the
brief where they differ.

## Running

```bash
./run.sh
```

Opens the game window and an eval server on `127.0.0.1:7171` (`HEXMAW_EVAL_PORT` to
change it). `HEXMAW_SWANK_PORT=4005 ./run.sh` also starts Swank for an editor.
The game opens in a 1280×720 window, or fullscreen when Settings says so;
`HEXMAW_FULLSCREEN=1 ./run.sh` starts it fullscreen. The settings (and so the key bindings)
are read from `settings.lisp` in the user directory (`src/settings.lisp`), which a run of
`./run.sh` shares with every checkout and the build; `XDG_DATA_HOME=/some/dir ./run.sh`
gives it settings of its own, for tests that change them. Saves aren't shared: in development
they are the checkout's own `saves/` (gitignored; see `src/save.lisp`).
It starts on the main menu with the world frozen, the test level behind it. New game
starts a run of generated levels (`start-game`; see "A run" below); Debug level plays the greybox test level, where the
creatures in development live (`start-debug-level`). `HEXMAW_SKIP_MENU=1 ./run.sh` starts
straight in play on the test level, or run `tools/hd '(game (start-game))'` after launching.
The process exits when the window closes.

Every Lisp session on this project goes through `boot.lisp`:
`sbcl --dynamic-space-size 4096 --no-userinit --load boot.lisp`. Trial needs at
least 2 GB of heap. Dependencies come from the project-local Quicklisp in `.ql/`
(Shirakumo dist, not checked in; `tools/setup-ql` sets it up, with the two dists' versions
pinned there), and ASDF is limited to this folder because other
projects under `~/common-lisp/` ship conflicting copies of Trial's dependencies.
**Every Quicklisp download is checked**: `tools/ql-https.lisp` (loaded by `setup-ql` and by
boot.lisp right after `.ql/setup.lisp`) replaces Quicklisp's plain-HTTP fetch with curl over
HTTPS and keeps a file only if its SHA-256 is the one `tools/ql-lock.txt` gives for its URL; a
file the lock doesn't name is refused. `setup-ql` installs the client itself (not through the
quickstart, which fetches over HTTP), checks everything already in `.ql/` against the lock each
run, and empties and refetches a `.ql/` with no `verified.txt` (one set up before this; in a
worktree that is the main checkout's, through the link, so run it there with no game running).
**Bumping a dist or adding a dependency means `tools/setup-ql --lock`** (a fresh fetch of
everything the game, its tools and Swank load on any platform, into `.ql-lock/`, about two
minutes) and a commit of the lock: its diff is what changed.

A git worktree (`.claude/worktrees/<name>`) checks out the art from the main checkout's LFS
store (`.git/lfs/` is shared), about 500 MB; `GIT_LFS_SKIP_SMUDGE=1 git worktree add ...`
leaves pointer files in place of the pictures (48 MB in all), for work that doesn't touch art,
and `git lfs checkout art/ogre` there fills in one folder later. It has no `.ql/` of its own: symlink the main
checkout's, `ln -s "$(git rev-parse --git-common-dir)/../.ql" .ql`, and leave the link there
(`/.ql` in .gitignore covers it; don't delete it when done). Port 7171 is usually the
main checkout's game, and `tools/hd` talks to it by default, so `tools/hd reload` in a worktree
would reload the main checkout's copy of that file into that game (the reload hook won't: it
reloads only into a game run from the edited file's checkout). Give
the worktree its own port in `.eval-port` (gitignored): `echo 7191 > .eval-port`, a free one
(`ss -ltnp` shows the taken ones). `run.sh`, `tools/hd` and so the reload hook all read it,
and `HEXMAW_EVAL_PORT` still overrides it.
`tools/hd '(namestring (root))'` says which checkout a game runs from.
When you start the game from a worktree, put this conversation's name in its window title
once it is up, so the user can tell the windows apart:
`tools/hd '(game (setf (title *context*) "Hexmaw — <conversation name>"))'`.

## Standalone build

```bash
./build.sh
```

Builds the game into `dist/` (gitignored), about 240 MB, on Linux, Windows (under git-bash)
or macOS (`tools/build-dist`): the executable (`hexmaw`, `hexmaw.exe`, or `Hexmaw.app` on
macOS), the native libraries it loads, `pool/` with the assets (`pool/hexmaw/` is `data/`
without the blueprints, beside Trial's own pools and the font cache), and the player's
documents. Copy `dist/` anywhere and run the game from it; it needs no SBCL, Quicklisp or
source tree. It takes about 2.5 minutes, needs `patchelf` on Linux (`apt install patchelf`),
which Deploy uses on the libraries it ships, and builds every block from its blueprint
first, so the shipped `.glb` files are current. The native libraries come prebuilt with
their Lisp libraries, for every platform: GLFW, libmixed (with libsamplerate and pffft in
it), cl-vorbis's decoder (stb_vorbis, though its file is `libvorbis-*`), and on Linux evdev
and cl-mixed's PipeWire plugin; on Windows libmixed brings the MinGW runtime's two DLLs. The
sound server, OpenGL and the gamepad interfaces are the system's. With no sound device Trial
falls back to a dummy output, and the game runs silent.

**Sound output on Linux** (`src/audio.lisp`): PipeWire if its server answers, else PulseAudio, else
ALSA straight to the card with no sound server, else the dummy (`detect-sound-output`, which
`start-sound` in main.lisp takes after anything the player asked for). Players choose with
`HEXMAW_AUDIO` (`alsa`, `pulse`, `pipewire`, `none`) and `HEXMAW_AUDIO_DEVICE`, an ALSA device name
(`hw:1,0`, `plughw:CARD=Headset`, `dmix`; alone it means ALSA); a choice that won't start falls back
to detecting. `hexmaw check` names the output it would use (`sound-output-report`). Harmony loads
cl-mixed's ALSA drain on Linux already, but in this version it can't be used: its `present-p`
closes the wrong pointer and takes a memory fault whenever ALSA's default device opens (so an
ALSA-only machine was silent), it asks for a 1 ms buffer, offers only float samples, and signals in
the mixing thread when a lost device can't be recovered, which hangs sound for good. `alsa-drain`
replaces it: devices tried in turn (`*alsa-devices*`: `default`, then `sysdefault`, since `default`
is often PulseAudio's ALSA plugin, which fails with no server), float then int32 then int16
(`*alsa-formats*`; a `hw:` card takes only integers), `*alsa-latency*` (0.1 s: through dmix 0.05
gave 2048 frames and ran dry 5 times a minute in play, 0.1 gives 5120 and runs dry once a level
build, in the scene swap's full GC), underruns logged every `*alsa-report-interval*`, and a lost
device (`dead`) logged once and played on silently at the sound's pace. libasound is the system's,
loaded at run time and never shipped (LGPL, so no notice beyond `head.txt`'s line). To test with no
sound server: `PULSE_SERVER=unix:/nonexistent PIPEWIRE_REMOTE=nonexistent`, and to hear or record
what reaches the card, `ALSA_CONFIG_PATH=/usr/share/alsa/alsa.conf:<file>` whose `pcm.!default` is a
`plug` over a `type file` pcm (`format "wav"`) slaved to `dmix:CARD=<a card PulseAudio isn't
holding>` (`fuser -v /dev/snd/*`). `(xruns <drain>)` counts underruns; `snd_pcm_get_params` on
`(alsa::pcm <drain>)` gives the buffer ALSA granted.

`asdf:make` does the dumping: `hexmaw.asd` sends it to Deploy's `deploy-op`, with
`dist-main` (`src/dist.lisp`) as the entry point. On macOS `tools/build-dist` runs Deploy's
`macos-app-deploy-op` instead, which copies the SBCL runtime unchanged into
`Contents/MacOS/Hexmaw` and dumps the image beside it as `sbcl.core` (libraries in
`Contents/Frameworks/`, pools in `Contents/Resources/`), then signs the bundle ad hoc
(`codesign -s -`), which Apple silicon needs; there is no developer signature or
notarization. On Windows it builds under a copy of `sbcl.exe` with `data/icon/hexmaw.ico`
written into it (`tools/exe-icon/`, Malgorod's), since `save-lisp-and-die` writes the running
runtime and the icon can't be added after. `data/icon/` is made by `tools/make_icon.py` from
the chosen take in `art/icon/` (`art/prompts/icon.txt`): the `.ico`, the bundle's `.icns`,
and the window's 64 px PNG, set once the window is up (`set-window-icon`, main.lisp, around
two bugs in this Trial's icon setting):

```bash
tools/gen_image.py art/icon/icon.png --prompt-file art/prompts/icon.txt --ref art/splash/maw-1.png --ref art/imp/turnaround.png --size 1024x1024 -n 3
tools/make_icon.py art/icon/icon-2.png data/icon
```

The binary starts on the main menu with no eval server; `HEXMAW_EVAL_PORT=7272 dist/hexmaw`
starts one, so `tools/hd` (given the same `HEXMAW_EVAL_PORT`) can drive a build.
`HEXMAW_FULLSCREEN=1` works as with `run.sh`. With arguments it is Trial's command line
instead (`command-line-toplevel`): `hexmaw version` (`0.1.0-<commit>`, `game-version`),
`hexmaw check` (the critical files under `data/` and every library the build ships can be
opened; `installation-problems`), `hexmaw selftest [--directory DIR]` (the window, the main
menu, a generated level on seed `*selftest-seed*`, never saved, a screenshot into DIR, a clean quit; exit
1 on a failure, 2 after `*selftest-timeout*`), and Trial's own `system` and `paths`. `check`
and `selftest` print and save their report as `check.txt` and `selftest.txt` in the user
directory, since `hexmaw.exe` has no console. Trial's own `help` errors in this version
(deploy-command-line's console class).

The user directory (`user-directory`, dev.lisp) is `~/.local/share/hexmaw/` on Linux and
macOS and `%LOCALAPPDATA%\hexmaw\` on Windows (`uiop:xdg-data-home`). A build keeps
everything it writes there: saves (`saves/`), F12 screenshots (`screenshots/`), the reports
and `trial.log` (the boot hook sets `TRIAL_LOGFILE`; Trial would write it beside the
executable, where a player may not be allowed to). In development saves and screenshots
stay in the project; the settings are in the user directory either way.
The boot hook works these out on the player's machine, since `*save-directory*` was set on
the build machine. When running a build to test it, set `XDG_DATA_HOME` to a temporary
folder (on Windows too, where uiop reads it first) so it doesn't touch the real one, and start
it from another directory. An error that escapes shows a message box. The 4 GB heap is a
limit kept from the build, not memory used. dev.lisp sets Trial's app name
(`+app-system+`, "hexmaw") as it loads, so Trial's version and paths are Hexmaw's.

A file the game reads at run time goes through `(data-path "sprites/...")`, a path under
`data/`: in the binary it resolves to `pool/hexmaw/`. `root` is the project only in
development (the executable's folder in a build), and ASDF is gone from the binary. In the
binary blocks are never rebuilt (`hexmaw.blueprint:*build-blocks*` is NIL).

The binary is a release version: the build hook sets `*debug-version*` (dev.lisp, T in
development) to NIL, which hides the main menu's Debug level and Settings' Debug minimap.

**What a build ships besides the game** (`*player-documents*`, `hexmaw-documents` deploy hook
in dist.lisp, beside the executable or `Hexmaw.app`): `README.txt` (from
`README-PLAYERS.txt`: running on each system, the controls, where files go, what to send
back), `EULA.txt` (the player's licence: the assets licence's terms in a player's words,
the code's zlib licence left whole, and the LGPL libraries' rights kept), `CHANGELOG.md`,
`THIRD-PARTY-NOTICES.txt`, and `licenses/`: the code's zlib licence, `ASSETS-LICENSE.md`,
the GPL, LGPL, OFL and GCC runtime exception texts, SBCL's `COPYING`, and `lgpl-source/`
with the source of the three LGPL libraries (`*lgpl-systems*`), copied from the versions
dumped. Never the repository's `README.md`, `CLAUDE.md` or `LICENSE` at the top: the release
workflow fails an archive that has them.

**`THIRD-PARTY-NOTICES.txt` is generated**: `tools/notices` writes it from the dependency
tree (every `.asd`'s dependencies, `(:feature ...)` branches included, so one file covers all
three platforms), one entry per release in the pinned dists with its licence text, after
`notices/head.txt` (SBCL, the native libraries, the fonts, the LGPL libraries: written by
hand) and before `notices/native/` (the native libraries' upstream licence texts). A release
with no licence file of its own gets an entry in `notices/overrides.lisp` (copyright and a
standard text, checked by hand). `tools/notices --check`, which CI runs on every platform,
fails when the file is out of date, a release has no licence text, the image loaded a
release the file lacks, or a release is copyleft and not in `*copyleft-allowed*`
(tools/notices.lisp). Three are: text.editing and utilities.print-items (LGPLv3) and
flexichain (LGPL 2.1 or later), which come with Alloy's text input (a hard dependency of
Alloy's core); the build meets their terms by shipping their source and the notices'
rebuild instructions, and the EULA says so. **A new dependency means `tools/notices` again
(and `tools/setup-ql --lock` first) and a commit of the file; a copyleft one is refused** unless it is added to the allowlist,
`*lgpl-systems*` and `head.txt` with what it requires. Native libraries are in no `.asd`:
one that changes needs `head.txt` and `notices/native/` by hand.

## Releases

`.github/workflows/ci.yml` runs on every push to master and every pull request, on Linux:
the game's own compile (failing on any full warning or error except variables used in a
file loaded before the one that defines them, which it names in a notice), `tools/notices
--check`, `tools/build-dist`, and the build's `version`, `check` and `selftest` under Xvfb
with Mesa. `release.yml` builds all three platforms (`ubuntu-22.04` for an old enough glibc,
`windows-2022`, `macos-15`, Apple silicon), archives each as
`hexmaw-<version>-<platform>.{tar.gz,zip}` (`linux-x86_64`, `windows-x86_64`, `macos-arm64`),
unpacks it elsewhere and runs `version` and `check` from a third folder, and checks the
documents are there and the repository's files aren't (and on Windows the exe's icon). The
self-test must pass on Linux (Xvfb and Mesa) and on Windows, where a runner has only GDI's
OpenGL 1.1, with Mesa's software OpenGL copied beside the exe in the test's copy only (the
MinGW package of `pal1000/mesa-dist-win`: in 26.2.x the MSVC one has no OpenGL driver). On
macOS a runner offers no OpenGL at all, so there it is tried and reported without failing.
The same Mesa files beside `hexmaw.exe` (`opengl32.dll`, `libgallium_wgl.dll`, and
`GALLIUM_DRIVER=llvmpipe`) run the game in a Windows VM with no 3D driver, such as QEMU/KVM's,
slowly; without that variable this Mesa crashes a few seconds in. A build ends its process
with TerminateProcess (`terminate-process`, dist.lisp), after the quit hooks and the log:
any exit through ExitProcess runs every DLL's shutdown, and Mesa's hung there waiting for a
thread already killed, leaving a process Task Manager can't end. With no sound device the game plays silent (`start-sound`, main.lisp), and at quit
the sound server's thread is stopped but its memory isn't freed (`finalize` on
`harmony:server`): freeing it corrupted libmixed's heap on Windows after XAudio2 had failed. Both workflows set up
through `.github/actions/setup-lisp`: SBCL 2.4.10 on Linux, 2.6.9 for the Windows release
(`SBCL_VERSION_WINDOWS`: 2.4.10's image dump there crashed on some commits and not others,
whatever they changed, and 2.6.9's Linux binary needs a newer glibc than ubuntu-22.04's), and
Homebrew's current on macOS, then
`tools/setup-ql` and a cache over `.ql/` and the fasl cache. Checkouts take no LFS: the build
reads only `data/`, and CI fails if the source art isn't pointer files. Third-party actions
are pinned to commits.

**Cutting a release: the version, the changelog and the tag are one act.** `:version` in
`hexmaw.asd` is the source of truth, and a release needs all three to agree:

1. `:version "X.Y.Z"` in `hexmaw.asd`;
2. `CHANGELOG.md`'s newest heading reads `## <Month D, YYYY> vX.Y.Z`;
3. a `vX.Y.Z` tag on that commit, pushed.

`release.yml` fires on `v*` and checks the first two against the tag, failing the run before
it builds on a mismatch. So: draft the player changelog and get it approved (below), then
bump, write the entry, commit, `git tag vX.Y.Z`, `git push origin master`, then `git push
origin vX.Y.Z` (master first, or the release builds a commit the remote doesn't have; the tag
by name, since lightweight tags don't go with `--follow-tags`). The publish job makes a GitHub
Release named "Hexmaw X.Y.Z" with the three archives, its notes the CHANGELOG entry plus
`.github/release-install-notes.md`. **The repository is public, so a tag is public at once**,
and a dispatch run's artifacts can be downloaded by anyone signed in to GitHub: run
`release.yml` by hand (workflow_dispatch: everything but publishing) to get the three builds,
play the Windows one on real Windows hardware before anything is tagged (ROADMAP Phase 1), and
tag after.

**The same tag pushes to itch.io**: the `itch` job, after the release, pushes each archive
unpacked to the `windows-x86_64`, `linux-x86_64` and `macos-arm64` channels of
`gwathlobal/hexmaw` with butler (pinned, fetched from itch's own host), `--userversion` the
version, so butler sends only what changed. Its key, `BUTLER_API_KEY`, is an account-wide
itch API key (its own, not Malgorod's, so either can be revoked alone), in the repository's
`itch` environment, limited to `v*` tags with the author as required reviewer, so each push
waits for approval; only that job uses the environment. Without the secret the job skips
with a notice. Never add a `pull_request_target` workflow: it would hand secrets to forked
code.

**A save that stops loading is a minor version.** A release that bumps `*save-version*`
(save.lisp) bumps the second number (`0.1.x` to `0.2.0`), never the third, and its CHANGELOG
entry says, in a line of its own near the top, that saves from earlier builds won't load.

**Two changelogs.** `internal-changelog.md` records every change worth recording, internal
ones too, an entry in the commit that earns it under `## Unreleased`; cutting a release gives
that section the release's date and version. It is never shipped. `CHANGELOG.md` is the
player's: it ships in every build and is the release notes, so it holds only what a player
would notice (fixes, gameplay, art and interface, running the game; not CI, tools, docs or
refactors), short bullets in what the player can now do. At release time, draft its entry
from the internal changelog's `## Unreleased` and `git log vPREV..HEAD`, **show it to the
author and wait for approval before anything is bumped, committed, tagged or pushed**. A
release with nothing for players still needs an entry ("Fixes and improvements behind the
scenes"), since the workflow refuses a tag without one.

## Live reload: how changes reach the game

A PostToolUse hook (`.claude/settings.json` → `tools/claude-reload-hook.sh`) reloads
every file you edit under `src/` with Edit or Write into the running game of that file's
checkout. You don't need to restart. An edit made through the shell doesn't fire it: run
`tools/hd reload src/<file>.lisp` after one. A worktree's session runs the main checkout's copy of
the script (`CLAUDE_PROJECT_DIR`), so a change to it counts only once master has it.

- Success: you get `Hot reload: Reloaded src/<file>.` in context.
- Compile failure (errors or full WARNINGs such as undefined variables): nothing is
  loaded, the game keeps the previous code, and the hook reports the compiler output.
  Fix it before moving on.
- Runtime failure: the new code is loaded, but some event handler now signals errors.
  The game skips the failing event every frame instead of crashing, and the hook
  reports the error with a backtrace. Fix it or revert.
- Game not running, or the game on the port runs from another checkout: the hook stays silent.
  Start `./run.sh` if you need to check behaviour.

When one change spans several files, an intermediate reload may fail, for example
because the call site is edited before the function exists. That's expected; the
next edit's reload tells you whether the whole change works.

`tools/hd` talks to the game directly:

| Command | What it does |
| --- | --- |
| `tools/hd status` | Game state (menu, paused, playing), player position and view, runtime errors firing now |
| `tools/hd screenshot` | Saves the current frame, prints the PNG path. Read it to check visual changes |
| `tools/hd errors` | Recent runtime errors with backtraces |
| `tools/hd reset` | Rebuilds the scene from `setup-scene` and waits until it has drawn: the level afresh, the player keeps only position and view |
| `tools/hd reload-system` | Reloads everything through ASDF (after changing a macro or the .asd), then rebuilds the scene, the run carried over |
| `tools/hd '(form)'` | Evaluates a form in package `hexmaw` on the server thread |

Wrap anything that changes the scene, entities or GL state in `(game ...)` so it
runs on the game thread between frames, for example
`tools/hd '(game (respawn *player*))'`. Reads such as `(feet *player*)` don't need it.

`tools/compare_shots.sh DIR` saves a fixed set of views (spawn, the imp from several
angles, a bolt in flight, the corridor, the imp under a torch, the shrine) to
`DIR/<shot>.png`, for comparing
rendering changes; `SHOTS="spawn bolt"` limits it. It leaves the game paused.

**Verify visual work with a screenshot, not just a clean reload.** A shader can
compile and render garbage. If `screenshot` says the window is minimised, run
`tools/hd '(show-window)'` first.

If reloads time out ("the game is probably frozen"), an error escaped into the render
thread. Check the game's output, then restart `./run.sh`.

## Writing code that survives reloading

- Use `defclass`/`define-shader-entity`, never `defstruct`, for anything you may
  change. Redefined classes update live instances; a redefined struct breaks them.
- Tuning values go in `defparameter` so a reload picks up the new value. `defvar` is
  for state that must survive reloads (`*player*`, `*solids*`, the error log).
- `defconstant` can't be redefined. Don't use it for anything you might change.
- Changes to `build-level`, `setup-scene`, a monster's template or an entity's initforms only affect objects
  created afterwards. Run `tools/hd reset` to see them.
- A slot added to a live class gets its `:initform`, but `initialize-instance :after`
  doesn't run again, so slots it fills stay unbound on existing objects (expect
  "slot is unbound" runtime errors). Run `tools/hd reset`.
- Menu panels (Alloy) build their layout when created. After changing a panel class
  or `panel-buttons`, run `tools/hd reset`, which recreates the panel on screen. The
  menu pass itself survives resets (`persistent-menu-ui`): a fresh one re-reads every
  font from disk, about 300 ms. A reset still freezes for about 0.3 s, because Trial
  runs a full GC whenever it swaps scenes.
- Something spawned mid-game (projectiles) needs `(preload 'class scene)` in
  `setup-scene`, or its shader isn't loaded when it first appears.
- A subclass's `define-handler` replaces the parent's handler for that event. Use a
  qualifier, as in `(define-handler (creature tick :after) ...)`, to add to it.
- Changing a macro or an inline function: run `tools/hd reload-system` so callers
  recompile.
- Shader code (`define-class-shader`) refreshes automatically on reload.
- Reloading a file that contains `define-asset` (or `define-monster`, which makes some) makes
  Trial reload those assets, which stops entities already using them from drawing. The reload
  tool rebuilds the scene automatically for such files and says so ("Scene reloaded because
  this file defines assets"), so a monster's new numbers show at once, and it carries the run over
  ("; the run carried over"): `kept-run` (save.lisp) records it as a save would, in memory, before
  the file loads, and the rebuild loads that. Play goes on (an open screen becomes the pause menu), a
  wounded monster keeps its share of a changed `max-health`, and the level keeps the pool and
  settings it was built with. It starts over, saying why, when it is rebuilt with other blocks,
  creatures or pickups (Boss fight always is): no load, so never refused (`build-kept-level`), and
  the run saves apart from there, its file left as it was. It starts over as ever off a generated
  level and with `tools/hd reset`, the way to a fresh level. `reload-system` always rebuilds it, since ASDF
  reloads every file after the first changed one. Anything else that loads such a file
  (an editor's compile-file over Swank) leaves the HUD, weapons and creatures invisible
  until `tools/hd reset`. Only a definition at the start of a line counts.
- Trial shadows some CL symbols with its own generics, `load` among them. Use
  `cl:load` for files.
- Changing a `define-gl-struct` that a uniform buffer uses (`lamp-block` and its parts)
  can't be reloaded live: the reload errors and the scene breaks. Restart `./run.sh`.
  Trial only declares the last nested struct type a block uses in the shader, so keep
  `lamp-block` to one array of structs (`lights`) and the rest plain arrays; and
  `slot-offset` on a struct only takes single-value fields, so array offsets come from
  its class (`put-rooms` in lights.lisp).

**Empty a vector with `shrink-vector` (dev.lisp), never by lowering its fill pointer alone.** The
slots given up keep what they held: `*creatures*`' old creatures held their scenes, so every level built
since launch stayed alive (27 scenes and a 1 GB heap after a long session; the full GC of each scene swap
took 7.6 s, and a level change felt twice as slow). It clears out to the vector's capacity. A table keyed
by a level's objects is weak (`*letter-factions*`, `:weakness :key`) or emptied by `clear-level`. To check:
count `trial:scene` objects with `sb-vm:map-allocated-objects` after `(sb-ext:gc :full t)` (one or two),
and `sb-ext:search-roots` on a weak pointer to an old one says what holds it.

## Per-frame code

Tick handlers and render methods run 100 times a second. Avoid allocating in them:
no `vec`/`v+`/`list` per frame. Mutate existing vectors with `(setf (vx v) ...)`,
`nv+`, or reuse preallocated ones. SBCL's GC pauses show up as hitches.

The usual leaks, all found in a running frame: **`pi` is a double**, so `(* 2 pi)` or
`(mod a (* 2 pi))` boxes one (use `#.(float pi 0f0)`, or `wrap-angle`, sprite.lisp); `atan`
on arguments the compiler can't tell are single floats boxes a double (`atan2f`);
`(/ i n)` of two integers is a ratio, made afresh (`(/ (float i 0f0) n)`, the same float);
an `&rest` function or `list*` called a tick makes a list; a pointer (a SAP) or a double handed
to any Lisp function is boxed, 16 bytes, so a CFFI wrapper given an array's address boxes it
(call the C function in place with `cffi:foreign-funcall`, as patches.lisp does); Trial's
`rotate` makes a matrix (`turn-view`, player.lisp). **`uniform` is the game's, not Trial's**:
the package shadows it (`src/uniforms.lisp`), so `(setf (uniform ...))` passes vectors as floats
and matrices through a kept buffer. **The libraries' own allocation is patched in the game**
(their authors don't take AI-made fixes): `src/patches.lisp` redefines Trial's, cl-mixed's and
precise-time's methods and functions that allocated every frame or mix, each named by its
file, and `main`'s `update`, `render-loop` and `layer-pass`'s `construct-frame` (main.lisp) are
Trial's own, rewritten. **Compare each with the new library when the dists are bumped.** The
sound thread sets voices' fields through `put-mix-float` and its kin (sound.lisp), never
cl-mixed's accessors, which box. Standing on seed 12345's first level the whole process
allocates about 3 KB a second (13.8 MB in 6 s on the render thread alone before), the render
thread one 32 KB region in 30 s; in the debug hall with every monster fighting, about 35 KB a
second, nearly all planning and effects. A bloodroot's carpets take their grid-window arrays from a
pool (`release-carpet`, bloodroot.lisp): **a carpet a bloodroot lets go of must be released**.
To find more, profile with `sb-sprof` in `:alloc` mode (`:threads` the thread named
"render-loop", or `:all` for the sound thread, "harmony", and the main thread's input polling;
`:report :graph` for callers), and time a single call with `sb-ext:get-bytes-consed` around many
of it inside `(game ...)`. The profiler slows the game and so changes what the sound thread does:
for the total, read `sb-ext:get-bytes-consed` across a `sleep` with nothing else running.

Every GL call costs on the CPU: cl-opengl saves and restores the float modes around each
one, and a uniform set by name is a string-hash lookup. An entity is about 20 calls a
frame whatever its size, so the level's block boxes aren't entities (they're batched,
see "Level blocks"), and a uniform that is the same for every entity of a program goes
under `(when (first-this-frame-p program) ...)` in its render method, set by the first
entity drawn with it each frame (greybox.lisp; `main`'s render counts `*render-frame*`).

Measuring: vsync is on, so the frame rate stops at the monitor's (120 Hz here, 8.3 ms).
For the real cost, turn it off for the measurement, `(game (setf (vsync *context*) :off))`
(back with `:on`), and time the GPU with a GL timer query (`gl:begin-query :time-elapsed`
inside one `(game ...)`, `gl:end-query` in a later one, divided by the frames between).
`*show-fps*` shows the frame counter. `sb-sprof` (`(require :sb-sprof)`) profiles the
`render-loop` thread; in `:cpu` mode it only sees CPU time, so time spent waiting on the
driver (a foreign `ioctl`, the swap) shows only in `:time` mode. Frozen world (hit-stop),
12 spots × 2 views, vsync off: seed 38 (no caves, 319 boxes) 3.3 ms a frame, 2.6 of them
GPU; seed 11 (caves, 586 boxes, 38 lava pools) 3.6 ms, 2.9 GPU. Before batching they were
11.9 and 20.0 ms.

The frame counter also splits a frame: "tick 1.3 ms x5.0" is the time in ticks and how many
ran before the frame, "draw" the time in `main`'s render, swap included (`*frame-timing*`,
kept by `main`'s `update` and `render`).

**Passes.** A frame is three passes (`setup-scene`, main.lisp): `game-pass`, the world (its `render-frame`
draws the level's batches depth-only first, `*depth-prepass*` cutting the greybox shader short, then the frame as
ever at Trial's LEQUAL, so each level pixel is lit once: it was 1.65 times on average, 2.2 in the rock caves, and the
pre-pass saves 0.6 to 1.0 ms of a 1.7 to 3.9 ms GPU frame; `*depth-prepass-enabled*` NIL to compare), at the
render scale's share of the window (`render-size`, settings.lisp); `menu-ui`, Alloy's, which
draws only while a panel is up (`main`'s update sets its `active-p`); and `hud-pass`, at the
window's size and what reaches the screen. It draws the world pass's picture as its background
(`world-backdrop`, nearest filtering, `late-rank` -1, so first; blocked out behind the spellforge,
`world-veiled-p`), every `hud-element` (they draw
there only, `object-renderable-p`; the hands and weapons with them, so they stay sharp), and
the menu pass's picture over all (`menu-overlay`, rank 100). Both are `layer-quad`s, which
must be `renderable` or the pass never sets their samplers. A pass that reads full-window
pictures back costs: the compose pass that once laid three of them over each other cost 40 ms
a frame under software OpenGL.

**Slow machines.** A Windows VM with no 3D driver runs Mesa's software OpenGL (llvmpipe); so can
this machine, which has Mesa beside NVIDIA's driver:

```bash
__GLX_VENDOR_LIBRARY_NAME=mesa LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe LP_NUM_THREADS=4 taskset -c 0-3 ./run.sh
```

There drawing every pixel is the whole cost (the lamps sent matter less: 128 to none took 190
ms to 118), so Settings' Render scale is the lever. At 1280×720 on seed 12345: 4 fps before
these changes (190 ms drawing and 27 ticks, 80 ms, catching up each frame); now 11 fps at full
scale, 28 at ½, 37 at ⅓, 44 at ¼. Trial's loop runs every tick a frame took before it draws, up
to 10 s of them, so a slow frame brought more ticks and the next was slower: past
`*max-ticks-per-frame*` (5) the rest are dropped (`main`'s update) and the game runs slower than
real time instead.

## Layout and conventions

- `src/uniforms.lisp` (first after package.lisp): the game's `uniform`, which sets one without
  allocating, and `stream-vertex-data`; `src/patches.lisp`, after it: the libraries' methods and
  functions redefined so a running game allocates nothing. See "Per-frame code".
- `src/dev.lisp`: eval server, reload, runtime-error guard, screenshots. Dev only.
- `src/input.lisp`: key bindings. Every key and mouse button the game reacts to is an
  action's input in `*bindings*` (a `defvar`, so a reload keeps a rebinding; the defaults and
  each action's label and contexts are `*actions*`). An input is a key's keyword as Trial
  names it, or `:mouse-left`, `:mouse-right`, `:mouse-middle`, `:mouse-4` and on. Handlers
  ask `(input-action key :play)` (or `:map`, or `:global` for the screenshot) what a press
  means, and ticks ask `(held-p :forward)`. What is held is
  `*held*`, kept by a Trial mapping function (`note-input`) from every event, not Trial's
  `retained`, which files the arrow key `:left` and the mouse button `:left` together.
  `rebind` binds an action to one input and takes it from any action in an overlapping
  context (`contexts-overlap-p`: `:global` overlaps everything, so Q can be Drink in play and
  Turn on the map). Esc, the mouse wheel, Shift + wheel and the map's mouse drags are fixed.
  `*bindings-revision*` counts the changes, so the HUD's key names (the hotbar's corners,
  the quickslot's, the inventory's hint, the map's hint, the "[E]" prompt) follow them:
  `key-label` names an input in full ("Left Shift", "Mouse left"), `key-short-label` and
  `action-key` for the HUD ("LShift", "LMB"). A new key the game reacts to is an action in
  `*actions*`, a row in `*controls-pages*` (settings.lisp), and a handler asking for it.
- `src/greybox.lisp`: level geometry (`greybox` entity, fog, `add-box`, `*solids*`), its
  textures and surfaces (see "Level textures" below), and `lit-entity`, the shader mixin
  whose `light_at` lights the level and billboards from the `lamp-block` uniform buffer.
- `src/lights.lisp`: point lights (`lamp`s in `*lamps*`, which `build-level` empties).
  `add-torch x y z` places a `torch` whose flame stands on y, `*torch-stand-off*` out from
  the nearest square wall within `*torch-wall-reach*` (`wall-near`; a wedge's diagonal
  doesn't count, so keep torches off diagonal rock), with a flickering lamp in the
  flame. The torch is one sprite, torch and flame together, turned about +Y to face the
  camera like a billboard but fullbright like an effect. The stand-off is more than half
  its width, so it never sinks into the wall. Every torch is in `*torches*`; `set-torch-lit` puts one out
  (its unlit strip, `torch-unlit`, no lamp, embers or crackle: `*unlit-torch-points*`) or lights it, and
  `light-torch` sets its lamp's share of its light (an arena's, entrance.lisp). A torch has a look
  (`add-torch`'s LOOK, `*torch-looks*`: its strip, lamp colour and embers' ramp): `:torch`, or the wyrm
  theme's `:serpent`, a bronze serpent sconce burning venom green (`serpent-sconce`, `*serpent-color*`,
  `:wildfire` embers; `*theme-torches*`, blocks.lisp), or the maw theme's `:crown`, a crown of fangs on a bracket burning as a torch does (`crown-sconce`). `attach-glow` gives an entity a
  lamp that follows it and goes out when it leaves the scene (the bolt and its burst).
  Each frame `gather-lights` (from `main`'s render) drops the lamps that could only light
  fogged-out surfaces (further than `*lamp-fog-end*` plus their radius) and those whose
  light lies wholly outside the view (`sphere-in-view-p`, exact, so nothing on screen
  changes), and, with `*portal-culling*`, those that light no room the camera could see (`see-rooms`: its own room and
  those beyond each doorway that reaches into the view within the fog, walked on from there; `lamp-seen-p`: a
  lamp's own rooms and those beyond its doorways within its radius. Lamps on another storey behind floors were sent
  whenever their light pointed into the view: in one view 25 of 31, 6 ms of GPU a frame; 8.7 ms became 2.6, the
  picture the same over 60 views), sorts the rest nearest first, and writes up to `*max-lights*` of them (128, the
  size of `lamp-block`'s array in greybox.lisp) into the `lamp-block` uniform buffer that
  every lit shader reads. A lamp whose room doesn't fit in the rooms sent (`*max-rooms*`) is
  left out, since a lamp with no room lights everything. It writes
  the buffer's memory directly: setting a gl-struct field through `slot-value` allocates.
  Light is ambient (`*ambient-color*`) plus each lamp, down to half at `*light-falloff*`
  metres and fading smoothly to nothing at its radius; the shader skips lamps out of reach.
  Fog (`fog_lit`, in `lit-entity`) treats the two apart: the ambient-lit part of a surface
  fades into `*fog-color*` from `*fog-start*` to `*fog-end*` (3 to 12 m), what lamps add only
  from `*lamp-fog-start*` to `*lamp-fog-end*` (6 to 36 m), so a lit room shows far off down
  a dark corridor. The cost is the lamps sent, since every lit pixel loops over them: on a
  30-room generated level (seed 12345), GPU time per frame is about 3.7 ms with
  `*lamp-fog-end*` at 12, 6.1 at 24 and 7.4 at 36.
  Walls take the angle to the light; sprites ignore it, so the side of the imp nearer a
  torch is brighter. A world grid (`*wall-light-snap*`, `*sprite-light-snap*`) and
  brightness bands (`*wall-light-bands*`, `*sprite-light-bands*`) give a blocky retro look
  instead; 0, the default, turns them off. Torches stop flickering while the world is
  frozen. Rooms keep light from going through walls (`src/rooms.lisp`, below), but there
  are no shadows within a room. Effects and the HUD stay unlit.
- `src/automap.lisp`: the automap's model. Every box the level draws gets a `map-piece` twin
  (`add-map-piece`, from `add-box`, `enter-piece` and `add-liquid`) sharing its vertex array
  and transform, drawn by a map shader: unlit, each storey cut open `*map-cut-height*` (2 m)
  above its floor (`floor((y + 0.49) / 5)` decides a point's storey, so a wall's top under the
  slab above is its own storey's), the storeys above the shown one (`*map-focus-storey*`)
  left out and those below darkened by `*map-depth-fade*` per storey. Cull face is off: the
  inside of a cut box shows its back faces, drawn in `*map-cut-color*` as the cut face, and
  at the depth of the cut plane they're seen through (`gl_FragDepth`, from `*map-eye*` and
  the piece's world box, `piece-low`/`piece-high`, and a wedge's cut corner, `piece-cut`), so
  the floor a pillar stands on can't flicker against it. Map twins are never batched
  (`with-block-batches`): one per piece, drawn only under the map camera. The storey just above the shown one is a ghost: its outside only, in
  `*map-ghost-color*` on 1 pixel in `*map-ghost-stipple*` (no blending, so no draw order).
  Colours come from `*map-colors*` by surface. `place-block` makes a `map-block` (bounds,
  `revealed`) in `*map-blocks*` (placement order; `build-level` empties it) and binds
  `*map-block*` so its pieces and plugs belong to it; pieces of no block (the test level's
  boxes, the gallery's ground) always show. `*map-debug*` is the Settings checkbox;
  `map-debug-p` is it in a debug version only.
- `src/map-view.lisp`: the automap screen. M in play sets `*game-state*` `:map` (frozen) and
  the map view's tick swaps the scene's camera for a `map-camera` orbiting `map-target`
  (`map-yaw`, player convention, so the player's facing is up the screen when it opens;
  `map-pitch`; `map-distance`); Esc or M closes. Trial draws what the active camera's
  `in-view-p` accepts, so under the map camera only `map-drawn-p` things draw (map pieces of
  revealed blocks, `map-overlay`s), and the player's camera never draws map pieces or
  overlays. Overlays are pushed onto the near plane in their vertex shader, so they're on
  top whatever the draw order: the player's arrow, the hint line and, with the debug
  minimap, creature markers (`map-markers`, one entity drawing a cube per creature) and
  block names (`map-label`, projected through the camera's `view-projection` each tick).
  The tick also reveals the block the player stands in (`reveal-map-at`). `reset-run`
  clears the reveals; a save keeps them (`:map`, block indices). Controls: left drag turns
  and tilts, right drag pans, wheel zooms; WASD pan, Q/E turn, R/F tilt, +/- zoom, Page
  Up/Down or Shift+wheel change the storey (`step-map-storey`, within the explored range,
  `map-storey-range`), Space re-centres on the player. The hint line says when there's more
  above or below. To drive it:
  `(game (open-map))`, then `(map-camera *map-view*)`'s accessors and `*map-focus-storey*`.
- `src/rooms.lisp`: rooms and portals, so light stays in its room (and sound: `src/hearing.lisp`). A room (`add-room`) is a
  box of air, its walls, floor and ceiling outside it; a portal (`add-portal`) is a box
  joining two rooms, a doorway through a wall's thickness or a flat opening. `build-level`
  empties `*rooms*` and `*portals*` and ends with `link-rooms`, which finds the room on each
  side of every portal along its thinnest axis and drops the portals that don't lead into
  a room on both sides (walled-off doorways). A placed block is one room, its bounds walls
  and all, and each connector is a flat portal its doorway's size; sealing one
  (`seal-connector`) takes its portal away. A lamp lights the rooms it stands in
  (one room, or both rooms of a portal it's in; a lamp with a source is found again each
  frame) and the rooms beyond up to 4 portals within its radius, but only along lines that
  pass through the opening: within the portal's thickness, the line must stay inside it.
  `gather-lights` sends the rooms and portals the lit lamps need (up to `*max-rooms*` and
  `*max-portals*`, 32 each), and each lamp gets a room mask and portal list. The shader
  finds a wall's room just off it on the side it's seen from, and a sprite's at the middle
  of its body (`light_probe`), so the whole sprite is lit alike. A surface in no room is lit
  only by lamps in no room, and those light everything, so a level without rooms is lit as
  before. Rooms shouldn't overlap. To check for leaks, put a strong lamp in one room
  (`(add-lamp (vec x y z) (vec 4 0 0) 6.0)`) and look from the next; turning rooms off
  (`(setf (fill-pointer *rooms*) 0)` and `(setf (located lamp) nil)` on every lamp) shows
  what it would leak. `tools/hd reset` restores them.
- `src/hearing.lisp`: sound goes round walls through the rooms and portals, so what is heard is what
  could be reached. `hear-from` (the ear, the player's eye) finds the ways to every portal within
  `*hearing-reach*` (50 m), a plain Dijkstra redone when the eye has moved 2 cm or `link-rooms` has
  run (`*ways-stale*`). `heard-place` gives a source's way: straight in the ear's own room (or both
  rooms of the portal it stands in) and with either in no room, as light; else through the best
  portal of the source's room, pulled taut through the openings (`trace-way`, so a source in view
  through doorways is heard straight and crossing a doorway doesn't jump), and the point it is
  heard from, that far off toward the point `*hearing-look-ahead*` (3 m) along the way: so the pan
  is the doorway's. `heard-gain` fades it out from `*hearing-fade-start*` (36 m) of way to the
  reach, since the space mixer stops fading at 50 m. `heard-cutoff` muffles by the detour, the share
  of the way over the straight line: none to `*muffle-from*` (2%), `*muffle-cutoff*` (600 Hz) from
  `*muffle-full*` (half). A water doorway's `sound-box` (`add-doorway-portal`) reaches down through
  the channel under it, where a swimmer passes and light doesn't. A block is one room, so inside one
  (a doubling-back cave, the town, the reliquary's screen) sound goes straight through, as light
  does. `*hearing*` NIL hears straight through walls, to compare; `(game (heard-at x y z))` says how
  a point is heard now. On a level of 60 portals the ways take 7 to 11 µs, a held loop 1.5 to 2.5
  µs a tick, nothing allocated.
- `src/nav.lisp`: the nav grid, where creatures can stand and how they get around; see
  "Creature movement" below.
- `src/sprite.lisp`: Doom-style `billboard` sprites (view by angle, mirroring, tint, lit), and
  frame animations from `tools/slice_frames.py` strips (`define-fx-animation`).
  Assets live in `data/` (Trial pool `hexmaw`, defined at the top of greybox.lisp,
  the first file with an asset).
- `src/creature.lisp`: `creature` (health, hit reaction: flash, flinch, knockback, hit-stop;
  death, and revival after `*revive-time*`, on the test level only (`*level*`, defined here); wandering, hunting and attacking the player, and the walk and attack
  animations), `*creatures*` for hit tests, and bodies (collision between actors). A creature's
  `death-animation` plays once on death, front view from every angle, and its last frame
  stays as the corpse until revival; without one it collapses into the floor. Every hit
  flashes, knocks back and hit-stops, but only a pain roll makes it flinch and break off
  its walk or attack (`pain-roll-p`, from `*roll-random*`): its `pain-chance` (percent:
  knight 8, ogre 9, bloodroot 10, riftwalker 11, skeleton and arc votary 20, acolyte and harpy 25, imp, wraith and rime hag 30, necromancer 35) plus the weapon's
  bonus (the sword's 0, its swing's `:pain-bonus`; a spell's `:pain-bonus`, the bolt's 10), at most
  `*max-pain-chance*` (75), so nothing can be held in its flinch. Knockback carries a creature
  whatever the pain roll: while its `momentum` is over `*shove-hold-speed*` (1.5 m/s; `shoved-p`;
  on ice, over what its walk reaches there, `walk-top-speed`) it neither walks nor lunges, so a hunter doesn't walk straight back through a push. A killing blow and
  `always-pained-p` (a harpy mid-dive) always interrupt. **Hit-stop is seen**: `hit-stop`'s SOURCE (a creature or a point)
  freezes the world only if the player sees it (`player-sees-p`: the middle or top of its body within
  the view and in a clear line from the eye), so an ogre landing behind them, a blow from behind or a
  knight crashing round a corner doesn't freeze it; with no source (the player's own blow, wall strike
  or crash) it always does. A new `hit-stop` call passes what caused it. A killing melee blow by the
  player (`*melee-blow*`, bound by `update-weapons` round a swing's or second blow's landing;
  `confirm-kill`) holds the world `*kill-hit-stop*` (0.10 s; `*big-kill-hit-stop*` 0.14 from
  `*big-kill-health*`, 100); a spell's kill keeps a hit's 0.06. The `acolyte`
  (`src/acolyte.lisp`) is the ranged one, with a cast, flinch and death but no walk: it glides
  in the standing pose, its robe hiding its feet. Its death burns, so it has a `death-glow`:
  a lamp that rises and fades with the fire on `death-glow-times`, then leaves `*lamps*`.
  The `knight` (`src/knight.lisp`) is slow and heavy (`knockback-scale`), behind a tower shield: `shield-views`
  is the last billboard view (0 front .. 4 back) the shield covers, so what the player sees
  decides it. A spell whose flight comes from a covered view (`shielded-p`, the same
  `billboard-view` that picks the sprite) is deflected in the projectile's tick
  (`deflects-p`, `deflect` in spells.lisp) before any effect applies: mirrored off the
  shield's face and sent back as the knight's own (`shield-reflects`; NIL just stops it),
  with `block-hit` (a faint flash, the `block-animation` pose for `*block-time*`, a brace).
  The block strip has only the covered views. The sword isn't stopped, but a shield bash
  from a covered view glances off (`bash-hit`): no harm to the knight, its block pose, and
  the player thrown back `*bash-recoil*` with the shield knocked down. A creature's
  `guard-break` (knight 0.8 s, ogre 1.2) is how long its blow knocks a blocking player's
  shield aside (`break-guard`, player.lisp). `turn-speed`
  (radians per second, NIL for instant) is what lets the player get behind it: `turn-to`
  limits every facing change, in walks, idle hunting and an attack's wind-up.
  **Impacts**: an actor stopped faster than `*impact-speed*` (8 m/s) by a wall, a ceiling or
  another body is hurt, whatever sent it (a tornado's throw, the ogre's quake or slam, a gust), and
  so is the body it hit, at the same speed, with no shove. Onto a floor that holds for one
  `flung` by a tornado; the player's own falls hurt only past `*fall-impact-speed*` (13 m/s, a
  4 m drop; `:by :fall`), and not into deep water. Damage is `*impact-per-speed*` (2.5) a m/s
  over, at least 1, at most `*impact-max*` (20), and no shield helps. `hit-surface` hurts one
  actor (`hurt`, the blood thrown onto what it hit; `hurt-player ... :shove NIL` plus `hit-stop`,
  `:by` `:tornado` while thrown or held, else `:impact`, or the creature thrown into them);
  `hit-across` takes what a move lost and `strike-body` finds the body it ran into. Creatures
  check in `slide` (knockback, not their own walk on ice) and `fly-thrown`, the player in
  `note-impacts` after each move (walls not while grounded on ice). Running (7 m/s) stays under
  it. A whole tornado hold costs a creature about 12 in the wind, up to 20 from a wall and 5 to 10
  landing.
- `src/monster.lisp` (after sound.lisp, before the monsters): what a monster is, as weapons.lisp
  has what a weapon is. A **template** (`monster-template`, `define-monster`, registered by name in
  `*monster-templates*`, a `defvar` plist: `find-monster`, `monster-of-kind`) is a kind of creature,
  named as its class; in lower case that is what a spawn calls it. It holds `:sprites` (the turnaround
  and every strip: each a `define-fx-animation` `<prefix>-<file>` sized by its `:cell` over the
  turnaround's `:px`, filling the slot named with it), `:stats` (a slot and a form each), `:abilities`
  (with their `:first` cooldown and wind-up `:sound`), `:sounds`, `:resists`, `:teaches`, `:gold`,
  `:elite` (the class to make for its elite, and `:elite-denies`), `:boss` (that class, its title,
  scale, traits, extra superclasses, power strip, gold, kit and name parts) and `:tells` (its announced moves, label
  and omen each, see `src/omens.lisp`: **a new monster's boss needs a tells row**). A kind's class holds only the state its
  behaviour needs, and its behaviour is that class's methods. A creature is filled from its template
  as it is made (`shared-initialize :before`, the stats' forms evaluated then, as initforms are):
  what can change on one creature is its own slot, initargs still win, and a slot the template
  doesn't name keeps the class's initform (the defaults of `creature`, `flyer` and `townsfolk`). It
  keeps the template itself (`creature-template`), which a redefinition changes in place, so nothing
  is looked up a tick. The file also has what every kind's file needs first: `ability` and
  `ability-user` (a creature with several attacks, listed before `creature` or a subclass in its
  superclasses: its attack readers answer for the current ability, so `attack` runs any of them, and
  `release-attack`, `face-attack-target` and `hunt-from-range` are generics with the caster's
  behaviour as the default) and the `rim-glow`, `ward-arc-mixin`, `elite` and `boss` classes.
  **Adding a monster** is a file in `hexmaw.asd` after monster.lisp and the mixins it uses: its
  tuning `defparameter`s, its class with only its own state (`(define-shader-entity wolf (creature)
  ((howl-timer ...)))`), one `(define-monster wolf ...)` after it, and methods for what it does
  (`special-attack`, `hunt-from-range`, `release-attack`, `show-own-pose`). Its strips' staging,
  sounds, resistances, glyph, gold, elite, boss and their titles follow from the template. Beyond it:
  its weight in the pools (`*spawn-pool*`, `*run-levels*`) and, if it can be a boss, its place in
  `*boss-kinds*` (both lists a seed draws from by position, so adding to one changes seeds' levels and
  bosses) and its boss's `:kit` and `:names` (a phase-two power of its own in its file);
  `saved-slots` for new state; the debug level's spawn. Renaming a class breaks saves.
- `src/flyer.lisp`: `flyer`, a creature that keeps to the air, and the `harpy`. See "Flyers"
  under "Creature movement" below. Creature code reaches it through generics with a
  walker's default: `keep-height` (settle, or hover, dive and fall), `move-lift`,
  `ranged-p` (hunt from range) and `attack-step` (the blow, or the dive).
- `src/necromancer.lisp`: the `necromancer` and the skeletons it raises (`skeleton-warrior`:
  Trial already has a `skeleton`, for skeletal animation). See "The necromancer" under
  "Creature movement" below.
- `src/ogre.lisp`: the `ogre`, the big one (2.7 m, `body-radius` 1.0), which leaps and pushes
  the player around. See "The ogre" under "Creature movement" below.
- `src/imp.lisp`: the `imp`, a `leaper` that pounces, leaps round the player when its pack holds
  their front, springs back after its claw, breaks and shrieks when its courage fails, steals, and
  comes in packs. See "The imp" under "Creature
  movement" below.
- `src/blocks.lisp`: level blocks from glTF (`find-block`, `place-block`, `attach-block`,
  `seal-connector`); see "Level blocks" below. Also the themes a generated level's wings are drawn in
  (`*themes*`); see "Themes" under "Generated levels".
- `src/blueprint.lisp`: builds blocks from text blueprints (`data/blueprints/*.txt`), in its own
  system `hexmaw-blueprints` (no Trial) so `tools/blueprint` starts in a second; see
  "Blueprints" below.
- `src/kit.lisp`: the kit (`kit-blocks`, every `.glb` in `data/blocks/`) and the gallery level
  that lays it out (`build-kit-gallery`, `kit-goto`).
- `src/generate.lisp`: the level generator (`generate-level`); see "Generated levels" below.
- `src/levelcheck.lisp`: building levels and blocks with no window, for `tools/levelcheck`
  (`build-level-alone`, `sweep-levels`, `kit-report`); see "Level sweeps" under "Generated levels".
- `src/run.lisp`: a run's levels and what carries between them; see "A run" below.
- `src/save.lisp`: saving and loading generated runs, as a roguelike: **a run has one save, the
  game writes it, and the end of the run deletes it.** New game gives the run its own file
  (`begin-run-save`: `*run-save*`, `run-<n>.sav` in `*save-directory*`, n one past the highest
  there), so a run left and another started are two saves. There is no saving or loading by hand.
  `save-run` writes it as each level is reached, the first and the settlement too (`setup-scene`
  sets `*autosave-due*`, and the new scene's menu controller saves on its first tick: `(scene
  +main+)` is still the old scene during setup), on Save and exit (`save-and-exit`, menu.lisp), and
  however the game is quit (`stop :after` on `main`, main.lisp: Trial calls `stop` from `finalize`,
  when the game thread has ended and the scene is still whole). `can-save-p` says when: a run with a
  save, the player alive, in play or on a screen over it, so not on the main menu, the loading
  screen, after death or victory. A crash or kill, or a quit on the loading screen before its build
  has begun, leaves the last one written; a quit during the build waits for it (`stop :around`,
  `*quit-patience*`: Trial alone gave up on the game thread after a second, with an error) and
  saves the new level. `player-dies` deletes it at the moment of death (quitting during the fall brings
  nothing back) and `win-run` at victory (`delete-run-save`), and the player from Load game
  (`delete-save`, asked first). Delete files with `delete-if-there`, never
  `uiop:delete-file-if-exists`, which swallows a failure. Continue takes the save written last of
  those that can be loaded (`newest-loadable-save`); Load game lists every one (`run-saves`, as
  `saved-run`s), **those that can't be loaded too, with why, so the player can delete them** (as in
  Malgorod; see "Unloadable saves" below). The test level, Boss fight and the self-test (`*autosave*` NIL) have
  none. `*save-directory*` is the checkout's `saves/` in development (`default-save-directory`), so
  a test game never touches the player's runs, and the user directory's `saves/` in a build.
  `remove-old-saves`, at launch, deletes the `slot-1.sav` .. `slot-3.sav` and `quick.sav` of 0.1.x
  there. A file is two plists: `run-header`, which is all the menus read, then `run-record`.
  **Unloadable saves**: `save-problem` is the one test for the list, Continue and `load-game`
  (`*save-problems*` has each reason's row text and sentence, the sentence short enough for a
  question's column). The header tells `:version` (any other, older or newer: so keep `:version`
  and `:saved` in every future header) and `:unreadable` as it is listed. Reading the whole file
  when picked tells `:damaged` (`valid-record-p`), and only building it tells `:changed`,
  `:unbuildable` (both `build-scene-level`) and `:broken` (`restore-run`): `refuse-load` then drops
  the load, clearing `*run-save*` first so nothing writes over the file, and `setup-scene` returns
  to the main menu with the refusal (`show-refusal`) over the test level, as at launch. Those last
  four are remembered for the session (`*refused-saves*`). Nothing but the player deletes one.
  A save doesn't store the level: it keeps the
  seed, the generator's settings the level was built with (`*saved-generator-settings*`, as
  `*level-generator-settings*` holds them) and its entry in the run (`:level`, `*level-entry*`,
  which a load builds from), and the level's cells
  (`level-layout`) to check that the rebuild is the same level; one built from changed blocks
  isn't, and its save is refused as `:changed`. So is one whose pickups were scattered
  another way (`:pickup-kinds`, `built-pickup-kinds`: the taken ones are named by index), and one
  older than that key. A changed `max-health` changes neither: a save keeps what the pickups were
  budgeted by (`:monster-health`) and each creature's most (`:max-health`), for its share of it.
  What the level is built with (pickups, torches, altars' sigils) is never among the effects
  saved: `level-effects` must leave out a new such `fx-sprite`. What it stores is everything that
  changes in play, so a load is the moment of the save, nothing in flight lost: the player,
  every creature by its index in `*creatures*` (raised skeletons recreated), every effect in
  the scene (projectiles, circles, impacts, with their glows), the blood pool's arrays, the skins
  over floors and walls (`:skins`, skins.lisp),
  which pickups are taken and what imps dropped (`:drops`, `dropped-pickups`: pickups past
  `*built-pickups*`, which the seed doesn't place), `*hit-stop*` and the random states. Damage and knockback roll from their own state
  (`*roll-random*`, spells.lisp), since blood and wandering draw from `random` a number of
  times a frame that varies with the frame rate: so a reload rolls the same as before it.
  An object saves the slots `saved-slots` names (an `append` generic; a name with no slot
  is an accessor, as `location` is; a load skips one whose accessor no longer applies, as the Black
  Knight's leaper slots once did), so **a new slot that changes in play needs adding
  there**. Values go through `encode-value`: vecs as `(:vec ...)`, references to the player,
  creatures, spells, abilities and animations as tagged lists, a weapon item as
  `(:weapon-item kind enchantment)`, anything else an error that
  stops the save. `load-game` starts a run as `start-level` does with `*pending-load*` set;
  `build-level` builds the saved seed and `setup-scene` ends with `restore-run`, which leaves
  the game paused. Reloading save.lisp resets `*save-directory*`; to test apart from the
  checkout's own saves, `(setf *save-directory* #p"/some/dir/")` after each reload.
- `src/liquids.lisp`: liquids, lava and water. A liquid is a box of volume in `*liquids*`
  (`build-level` empties it), never a solid. Lava fills a sunken pit
  whose floor is an ordinary solid `*lava-depth*` (0.4 m, under a step) below the floor
  around it, its surface `*lava-surface*` (0.1 m) below, so walking in and out is a step
  down and up and the feet sink. Everything else asks `liquid-at x y z`. `*liquid-kinds*`
  says what a kind does: `:damage` per second, paid on stepping in and then every
  `*lava-tick*` (`burn-due`) by the player (`hurt-player ... :shove NIL`: the pain flash,
  no shove or hit-stop) and by creatures (`burn`: a flash, no flinch or blood; one standing
  idle in it walks to the nearest dry cell, `escape-liquid`, which looks up to 6 m off for
  one mid-stream), `:speed` on the player's walk (kept
  through a jump from it until it lands outside, `wading`), `:jump` on the speed of a jump
  from it (lava's 0.7 halves its height), and `:glow`, the lamps `add-liquid` hangs
  `*glow-height*` over it, one per `:glow-spacing` of the pool's length. One nearer
  than that to a lamp already hung over the same kind is left out and its colour added to
  that lamp's: an irregular pool is many boxes, every lamp sent costs every lit pixel, and
  lamps that close lit like one brighter one anyway. The nav grid flags each cell under lava (`nav-hazard`), and
  `*nav-hazards*` says what the nav questions make of it: `:avoid`, the default, keeps out
  (so wandering, retreat and `show-nav` stay dry); `check-reachable` wades, since a stream
  is lava wall to wall and the only way past it is through; `:wade` lets a path through at `*nav-wade-cost*` (3) times the
  cost per step but no straight walk across, so it takes the short way over; `:ignore`
  is any floor. A creature thinks under its `nav-hazards`: `:avoid` for walkers, whose
  chase falls back to `:wade` only when no dry way reaches the player within
  `*chase-max-walk*` (`chase-path`), and `:ignore` for flyers, which hover over it.
  Projectiles burst on its surface; blood drops and
  gibs that fall in are gone. The surface is a `liquid-surface` quad, fullbright and fogged
  as lamp light, its texture (`data/textures/lava-flow.png`, from
  `art/prompts/texture-lava.txt` like the other textures, `tools/make_texture.py
  art/textures/lava-2.png data/textures/lava-flow --metres 4 --palette art/style/palette.txt`) swirled by crossed waves. On
  the test level, `add-lava` digs a pit in the hall's south-west (x −9 to −6, z 3 to 7),
  its floor slab left with a hole there; the hall's room reaches down to the slab's
  underside so the glow lights the pit's rim.

  Water is deep only: a pit can sink no further than the 0.5 m slab, so water fills the lower
  storey of a two-storey block (a pool, a canal) up to `*water-surface*` (0.3 m, blueprint.lisp)
  under the floor above, or a flooded passage to its roof. `:swim` in its kind marks it;
  `swim-liquid-at` asks for it. Its surface is a `water-surface` (not lava's fullbright
  `liquid-surface`; both are `liquid-sheet`s): lit through `light_at` like a floor, from below
  as a ceiling, see-through (`*water-alpha*`), no depth written and both faces drawn. So it
  must be drawn after everything it covers: its `late-rank` is 0, and the game's passes
  (`layer-pass`, main.lisp) move what has one to the end of each frame, by rank (below 0 to its
  start), since Trial draws in hash-table order. The underwater tint (hud.lisp) is rank 1, after it. A water box whose top meets a ceiling gets no surface. With the camera
  in water (`*eye-underwater*`, set by `place-camera`) the fog and clear colour are the
  water's (`*underwater-fog-color*` and the rest; `fog-color`, greybox.lisp), and the whole
  view, the hands too, is multiplied by `*underwater-tint*` (a blue; `underwater-tint`,
  hud.lisp, a quad like the pain flash drawn with `:dst-color :zero` blending). The texture is
  `data/textures/water.png` (`art/prompts/texture-water.txt`, made like the other textures:
  `tools/make_texture.py art/textures/water-1.png data/textures/water --metres 4 --contrast 1.3 --palette art/style/palette.txt`).
  The nav grid makes deep water's surface a floor (`water-surfaces`), so a walker shoved in
  settles onto it like any floor. Afloat (`afloat-p`; never a flyer, `floats-p`) it is drawn
  sunk by `*float-sink*` of its height (in `apply-transforms`, so the surface covers the
  rest), doesn't think but flounders (`flounder`, `escape-liquid`) toward the nearest dry
  floor at `*flounder-speed*`, losing `*creature-drown-damage*` a second (`burn`), and walks
  out up the step onto the ledge. A projectile bursts on entering a liquid from outside: one
  cast under water (`submerged`) flies on. The necromancer draws no grave circle under a
  swimmer. On the test level the `pool` hangs off the shrine's west doorway.

  Shallows (`:shallows`, a blueprint's `shallow`, mesh prefix `shallows_`) are a ford's water: a
  pit 0.45 m into the slab holding 0.15 m, its surface level with deep water's beside it, so the
  two meet without a seam. Water's look (a `water-surface`), no `:swim`, no damage: the nav grid
  takes it for floor, so walkers cross a creek there and nowhere else, and the player wades at
  its `:speed`. A kind's `:step-sound` is what the player's step into it plays (lava's
  `:lava-step`, the shallows' `:splash-out`). The ambient loops (`*ambient-sources*`, their reach a way through the doorways, not a straight
  line: `src/hearing.lisp`) take a
  liquid kind or a list of them (`water-lap` sounds over water and shallows), and `:falls`, the
  waterfalls' feet (`*falls-points*`, which `clear-level` empties).
- `src/waterfall.lisp`: waterfalls, where a creek drops a storey (a blueprint's `falls Y0 Y1`,
  empties `falls_<n>_lo` and `_hi`, `add-waterfall` from `place-block`). The sheet is a
  `waterfall`, a `liquid-sheet` standing across the drop's longer side: two layers of the water
  texture, twice as long down its length and rippling across as the surface does, pouring down at
  `*falls-speed*` and 1.37 times it, averaged, their brightest texels softly whitened (more
  toward its foot), so it has the surface's grain: hashed lanes of solid white, and then the
  texture stretched eight times, looked blocky beside the water around it, lit on the side it is seen from, see-through
  (`*falls-alpha*`), `late-rank` 0.2. `add-waterfall` looks within `*spill-reach*` either side
  of the drop for the pool it pours from, stands the sheet at the drop's far edge from it, and
  lays a spill (a `water-surface` at the pool's height) from the pool's edge over the lip to the
  sheet's top: without it the sheet hung mid-opening, rock showing on the lip and the dark drop
  either side of it. At its foot a `falls-foam` lies on the pool, churning
  blobs out to `*foam-reach*`, rank 0.1. It is a picture: the water is the two pools' liquids,
  and swimming over the lip drops into the pool below. Its roar is the `waterfall` loop at the
  foot (`*falls-points*`, full volume to 8 m). A `render :before` on a `liquid-sheet` subclass
  mustn't ask `first-this-frame-p`: the shared method after it asks too, and the texture and fog
  uniforms go unset (it drew black).
- `src/glass.lisp` (after sparks.lisp): stained glass, Hexen's breakable windows. A pane (`pane`,
  in `*panes*`, placement order; `clear-level` empties it) stands in a window of a blueprint's
  `glass` action, always over a sill at least `*glass-min-sill*` (1 m, blueprint.lisp) high, so a
  broken window never opens a walk and the nav grid never changes; the player can jump through
  one. Its solid (`add-pane`) is `*pane-thickness*` (0.2 m: at 0.1 a line tested every 0.1 m
  stepped through it) with the strike kind `:glass`, and `pane-of-solid` finds the pane from it.
  Intact, it is a wall to everything, sight included. A design is `hexmaw.blueprint:*glass-designs*`
  (name, width and height: `lancet-flame`, `lancet-frost` and `lancet-storm` 1 × 2.5 m, `rose-maw` 2 × 2,
  `quarry` 1 × 1.5, and one for each faction of the settlement: the Ashen Temple's `lancet-ash` (a
  censer's smoke and embers under a sun of cinders) and the Deepwardens' `lancet-warden` (a lantern on
  a staff and a key over a stair into the deep), 1 × 2.5, and the Free Company's `company` (a halved
  shield, sword and spear, a coin), 1 × 1.5; and the augury shrines' (`src/augury.lisp`): a lancet,
  1 × 2.5, for each boss kind, `augury-imp` .. `augury-bloodroot`, and a 1 × 1.5 window for each second
  power, `augury-fire-volley` .. `augury-blink`, with the two slots `augury-kind` and `augury-power` a
  blueprint draws them with) and `*glass-looks*` (its texture, its shards' spark ramps, its lamp's
  colour). A design's two textures are `define-glass-assets` (its picture and its piece map).
  It is drawn by a `glass-pane`, a quad its texture lies on a texel of the 64-a-metre grid at a
  time from its corner (so a window is exactly its design's size), twice, writing no depth: a
  filter (`:zero :src-color`) multiplying what is behind by the glass's hue (`*glass-tint*`,
  `*glass-filter*`), black behind the lead, then its light added (`:one :one`): the glass's colour
  by `*glass-reflect*` of the light on its near face and `*glass-transmit*` of the lamps' light on
  its far face (a second `light_at`), so torches behind a window light it in its colours. The
  texture's alpha says which is which, 255 lead and 128 glass. Filter then glow doesn't commute,
  so `late-rank` (0.3 to 0.4, after water and falls, before the funnel) is set each tick by its
  distance, farther first. A window with torches lighting one side (`*torch-points*`, in a clear
  line within `*pane-light-reach*`) hangs a dim lamp `*pane-light-out*` out on the other side in
  its colour (`*pane-light-strength*`, NIL for none), windows within `*pane-light-merge*` sharing
  one (`light-pane`, `douse-pane`). **Breaking** (`break-pane`): the solid out of `*solids*` and
  `index-solids` (`remove-solid`, as `unseal-arena`), its lamp doused, the blood on it dissolving
  (`dissolve-splats-in`, gore.lisp), its shards and `glass-shatter`; broken, the same quad draws only
  what stays in the frame, piece 0 of its piece map: its frame (the thick lead joined to its edge:
  the border, a lancet's corners outside its arch, a rose's round its circle; thin lead lines don't
  count) and jagged teeth of glass along it, round an arch or a circle as along a side. **Shards** are pieces of the
  pane itself: `make_texture.py --glass` cuts each design along its lead, cracks pieces bigger than
  about 70 texels, gives each the lead within two texels of it, and writes the piece map
  (`data/textures/glass/glass-<design>-pieces.png`, a texel's piece in red + 256 × green) and the
  pieces' boxes (`glass-<design>.lisp`, `glass-pieces`): 100 to 180 a pane. Each design on the level
  (25 in all, so only those the level's panes have) has a
  `shard-pool` (`*shard-pools*`, `add-shard-pools` in `setup-scene`, `*max-glass-shards*` slots,
  `clear-shards` on a reset; not saved): plain arrays, written each frame into one stream-draw
  buffer and drawn in one call, every shard a quad of its piece's box in the pane's texture, the
  other pieces' texels cut away by the piece map, lit as it faces, its glass glinting
  (`*shard-glint*`). `spawn-shards` throws every piece from where it was, along the blow, fastest
  nearest where it struck (`*shard-burst*`), `*shard-back-share*` falling back toward it, each
  tumbling about an axis of its own (`*shard-spin*`, `turn-axis` on its two axes); they fall,
  bounce (`bounce-spark`, sparks.lisp, which takes any pool with `pool-positions` and
  `pool-velocities`), lie flat on a floor for `*shard-lie*`, then dissolve texel by texel. A pane
  also throws `*glitter-per-m2*` specks of spark-pool grit (the `:glass-*` ramps). All four windows
  broken at once is 744 shards: 0.36 ms of CPU a frame to step and write them, nothing allocated,
  and 0.25 ms of GPU with them all in view. What breaks one: a melee blow (`wall-strike`, its solid a pane), a
  projectile or a beam reaching its solid (spells.lisp), a burst (`burst-spell`, any element) and a
  nova as its sphere arrives (`strike-panes`, in a clear line to the glass through its opening,
  `pane-reached-p`), the earthshake and an ogre's quake (`quake`) within their radius whatever is
  between (`:quake`, up to `*quake-glass-height*` over that floor), and a body flung into it fast
  enough to be hurt (`hit-across`, `strike-panes-by-body`, `*body-glass-reach*`: the sill stops a
  body short of the glass). Skins and the bloodroot's roots never climb one. A save keeps the
  broken ones by index (`:panes`, with `:pane-count`: a level built with other windows breaks
  none) and `reset-run` mends them (`restore-panes`). To break one: `(game (break-pane (aref *panes*
  0) :from (feet *player*)))`. Measured with the debug chapel's facade filling the view, world
  frozen, vsync off: GPU 3.16 ms a frame with its four panes and their two lamps, 2.55 with the
  panes and no lamps, about 0.2 ms the panes themselves (four separate lamps were 0.9 ms).
  Not a crime in town.
  **Imps behind glass**: the treasury's and the augury shrines' niches (floor at the 1 m sill of a
  lancet) hold an imp 30% of the time (`spawn imp ... 70`, so by the level's `:skip-scale`), with its
  pack beside it when it rolls one (`spread-packs` places packmates only where the leader walks
  straight, so in the niche). Behind whole glass it sees nothing and its pounce's arc is blocked; once
  the lancet is broken, it pounces out through the window at a player 3 to 7 m off in front of it,
  and the player can jump in to it. No walker could come down the metre to the floor, and a broken
  window never opens a walk. `behind-glass-p` (a creature living on a floor at a window's sill, within
  `*behind-glass-reach*` of it) keeps them out of `stranded-creatures` (kit.lisp), so `check-kit` and
  `tools/levelcheck --strict` don't count them stranded; the sweep reports them (`behind_glass`). Over
  run seeds 1 to 30: 0.6 a level on level 1, 1.6 to 1.9 on the middle levels, 0.9 on the last.
- `src/props.lisp` (after glass.lisp): props, things standing on a level's floors: urns, an amphora,
  a crate, a barrel, bones, skulls, candles, a brazier, rubble, a column stump, sacks and a dead
  tree in a planter. A blueprint's `prop NAME [SKIP]` stands one in the middle of its cells, on the
  floor or the cell's highest box (a prop on the floor stepped out from any solid it stands closer to than its picture's
  half-width, which the strip's index gives (`prop-half-width`, from `tools/assemble_props.py`), and
  `*prop-wall-margin*` (0.12 m), at most `*prop-wall-clearance*` (0.95: at 0.65 anything wider than a metre, the table in the Crone's
room, turned its end into the wall seen along it), 45° walls too, or, squeezed between two
  things so pushing can't clear it, to the nearest spot within `*prop-search*` (1.5 m) on its floor that has room, in
  a clear line from its own, `clear-of-walls`:
  in a wall's half-metre cell an urn stood in the plinth), left out SKIP percent of the time on a generated level
  (`prop-skipped-p`: rolled from where it stands with a hash of its own, so a seed keeps its props
  and no random state is drawn). `hexmaw.blueprint:*prop-kinds*` says what each is: its height, and
  for one that blocks the way (`:solid`, a half-width) the material of the box `add-prop` puts round
  it, as high as it is: a solid with a 10th value, never drawn (`solid-hidden-p`, `make-solid`'s
  HIDDEN), so blood, rime, roots and torches leave it alone (`land-drop`, `skin-wall-cells`,
  `skin-floor-cells`, `find-walls`, `wall-near`) and a blow on it strikes its material. The rest
  (bones, skulls, candles, rubble, sacks) are walked through. The level's props
  (`*prop-spots*`, emptied by `clear-level`) are one `prop-pool` (`add-prop-pool`, `setup-scene`):
  written once into one static buffer and drawn in one call, each a quad its vertex shader turns
  to the camera's plane as a billboard is, lit as the monsters are (`light_at` at the middle of its
  body, angle ignored, strong lamp light softened by `*prop-lamp-softness*`: a prop under a torch shone orange where
  the wall behind it, only grazed, didn't), fogged and swept by a nova. A prop with several frames (the brazier's
  flame) plays them on the pool's clock (`*prop-fps*`), each prop its own phase; a brazier also has
  a flickering lamp (`*brazier-color*`, `*brazier-radius*`) and embers as a torch does, and its
  lamp's point goes in `*torch-points*`, so it crackles. A kind with `:light` (the candles: colour and
  reach) has a lamp of its own, low, flickering by `*candle-flicker*`, and its brightest texels glow
  unlit as a glowing clump's do: the shrine, the crypt and the vestry are lit by candles (on the dais,
  two corner sarcophagi, a bench, never left out), one for each torch they had. Candles within
  `*candle-merge*` (2.5 m) share one lamp, moved between them: an altar's two ends lit the narrow
  augury gallery twice over. **The high quarter's upper halves** are lit by cressets, not torches: a blueprint's `cresset Y [SKIP] [DESIGN] [MATERIAL] [flat]` on a border wall cell (`Q wall, cresset 1.4 35 2`) builds a corbel of MATERIAL there, drawn only (a slab `*cresset-reach*` out over a prism cut off at 45° below, `deco_chamfer_`), its top Y up, and stands on it, `*cresset-bowl-out*` (0.5 m) out and exactly there (`:placed`: not moved clear of the walls, which had pushed it past the slab's edge), an iron fire bowl of DESIGN (`cresset-<n>-<fire>` props, spiked, pierced or twisted bars) whose fire is rolled from where it stands (`*cresset-fires*`: orange twice as likely as green or blue), its lamp, embers (`:embers`, a spark ramp) and coals of that colour. A generated level leaves out SKIP percent of them (35 in the high blocks), bowl and corbel together: the bowl's prop and an empty `cresset_[skip<n>_]<i>` share a point and so a roll (`prop-skipped-p`), and its corbel's pieces, `deco_[chamfer_]cresset<i>_`, are kept apart (`cresset-piece-index`) and entered only when it stands. Over the band (1.4 m up the upper storey) where the upper storey is open; over an upper floor or a stair's top 1.9 m up on its slab alone (`flat`: the prism would meet a head), so its fire stays under a 4 m storey's roof. A blueprint whose cresset's fire, `*cresset-tall*` (2.0 m) over its slab, would reach the ceiling of the cell in front of it doesn't build. A hanging light on a chain was tried and dropped: from under it, it is a card edge-on. A prop standing on a
  box is kept on its top (`keep-on-top`: in an edge cell it hung over the drop), edges with nothing as
  high beyond them only, so a floor's slab seams don't move one. **Breakable**: a kind with `:debris` (the
  urn, amphora, crate and barrel) breaks as a window does, from the same blows (`prop-of-solid` beside
  `pane-of-solid` in `wall-strike`, a projectile's and a beam's strike; `strike-panes` and
  `strike-panes-by-body` call `strike-props`, so bursts, novas, the earthshake, an ogre's quake and a
  body flung into it): `break-prop` takes its box out (`remove-solid`), hides its quad (`show-props`
  rewrites the pool's buffer, a broken one's corners in one point), plays `pot-smash` or
  `crate-smash` (`*debris-sounds*`), puffs dust and grit, and throws its kind's gib set of the blood
  strip (`:clay`, `:wood`) as gibs, gentler (`*debris-speed*`, `*debris-rise*`, `*debris-push*`),
  dry, bouncing with `shard-bounce` or `plank-bounce` (`spawn-gib`'s SOUND, bits 5 and 6 of its side,
  `*gib-sounds*`). A save keeps the broken ones by index (`:props`, with `:prop-count`, as the panes),
  and `reset-run` mends them (`restore-props`). The nav grid isn't changed: walkers still go round
  where a crate stood. Otherwise nothing is saved: the level builds them again. To break one:
  `(game (break-prop (aref *prop-spots* 0) :from (feet *player*)))`.
  **Caves** (the rock caves, tagged `cave`, the creeks and the lava rivers; a mirrored block gets its own
  scatter, `mirrored` copying the header): a blueprint's `scatter cave [SHARE SKIP]` header stands
  props along its walls by rule (`scatter-spots`, blueprint.lisp, `*scatter-sets*`): SHARE (25)
  percent of the plain floor cells beside rock (a full-height 45° wall too, not a pool's shore), none
  within a cell or two of a doorway or beside another, picked by a hash of the cell (`cell-hash`), so
  the plans' tool (`tools/cave_plans.py`) needn't draw them: stones, mushrooms, roots and the solid
  stalagmites and boulder (only with a metre of floor round them), each left out SKIP (40) percent of
  the time on a generated level. One in five (at least one a storey) is a glowing clump instead,
  never left out: `glowcaps` (pale cyan-green) or `crystals` (violet), kinds with `:glow`, whose lamp
  (`*glow-strength*`, `*glow-radius*`) is the cave's light and whose brightest texels the pool draws
  unlit (its vertex's glows flag). A cave's torches are mostly such clumps too (`*cave-glow-chance*`,
  70, `add-cave-glow` on the floor under the torch, from `place-block`). The scatter also hangs things
  from the roof (`hang-spots`): stalactites, a drip of rock and trailing roots (kinds with `:hangs`,
  drawn from their point on the ceiling down, mirrored across so their triangles keep their winding)
  over `*hang-share*` (7) percent of the open floor cells, only those whose tip stays
  `*hang-clearance*` (2.3 m) up; and lays decals on its square walls (`decal-spots`, a decal lies on
  no 45° wall): moss, mineral veins, lichen, seeps, roots, cracks, `*decal-scatter-share*` (30) percent
  of the cells by one. A stalactite (`:drips`) lets fall a drop of water every 2.5 to 7 s while the
  eye is within `*drip-reach*` (12 m), a `:water` spark (none in a block with lava, `add-prop`'s DRIPS), and the `cave-drip` plink plays as it reaches
  the floor (`*drip-sources*`, `step-drips`, from the prop pool's tick); a glowing clump sends up motes
  of its colour as a torch sends up embers (`*spore-ramps*`). Half the cave systems' rock is `rock-strata`,
  rock in level bands with fossils in the paler ones, laid by world height so the bands run on across
  blocks (`piece-material`, blocks.lisp, while `*block-strata*` is bound true). The first block of a
  system rolls it from where it is placed (`place-block`'s STRATA, `*strata-chance*`, 50), and the
  generator hands it on through the doorway each block is attached by (`connector-strata`, when the
  block it attaches to has rock, `block-has-rock-p`; its plugs are entered in it too), so a run of
  caves is banded or plain throughout and the rock changes only where caves meet built rooms (rolled
  per block, it changed on corners mid-cave). Two systems a later loop joins may still differ: on run
  seeds 5, 11 and 17's first levels none did. The
  scatter places no solid props: stalagmites and boulders by rule kept narrowing a passage below a
  knight's or an ogre's width, so they are for blueprints to place by hand. In a cave with lava:
  there `scatter lava 12` stands only stones, fewer, no glowing
  clumps (the cave, lava lake, lava chasm, magma pool and the lava rivers). Mushrooms by lava, lit gold,
  were too much. The ice caves' rooms with snow (`ice-grotto`, `ice-lake`, `ice-cavern`, `frost-shrine`)
  are `scatter ice`: shards, chunks, frosted stones and frozen remains, glowing ice crystals (pale cyan;
  their motes fall, `*spore-ramps*`' :RISE below 0, a glitter drifting down out of the dark over them),
  icicles, hoarfrost, a frozen seep, cracks and something frozen in the wall, and their torches mostly
  crystals (the block's set, in its glTF extras, `:scatter`, says what a cave's torches become; none in
  an ice gate). A set's sixth is the floors it takes (`scatter-floor-p`): the ice set only snow, so never
  a pond, a sheet or the slick passages, bends, chute, niche and gates, which have none, nor the frozen
  river. No floor prop stands within `*glow-clearance*` (0.7 m) of a glowing clump. Over run seeds 1 to
  30 a level has 76 props (up to 182 with long rivers and creeks),
  most of them the caves' scatter, and 25 decals. Over run seeds 1 to 30 a
  level has 28.6 props (up to 84 with many caves). Placed in the commonest blocks: two braziers on the hall's raised corners and amphorae in
  its aisles, amphorae and urns in the chamber's corners, bones, a crate and sacks in the cell,
  candles, skulls and bones in the crypt, bones in the corridor and rubble in the long corridor;
  all but the braziers left out 30 to 70 percent of the time. On run seed 7's first level, 14. A
  level's ticks cost the same with them (about 5 ms on that seed with or without). To add one, a
  cell on the sheet, an entry in `*prop-kinds*` and a NAME=HEIGHT in the strip's command line
  (Monster sprites).
- `src/decals.lisp` (after props.lisp): decals, flat things on a level's walls: moss, a crack, a scorch
  mark, a chain with a manacle, a bronze plaque, a seep of damp, a bloody handprint and hanging roots
  (`hexmaw.blueprint:*decal-kinds*`, in the strip's order). A blueprint's `decal NAME Y [SKIP]` lays one
  on the wall nearest its cells (`wall-near`, within `*decal-wall-reach*`; a border cell is moved in off
  the wall first, as a torch's or banner's is, so `c wall, decal chain 1.2` on the border centres it on
  that cell), its bottom Y over the floor, `*decal-stand-off*` (12 mm) out from the face, moved along it up to `*decal-slide*` (0.6 m) to lie wholly on it, solid behind and nothing in front to its edges (`decal-fits-p`), else left out (it hung past a pillar's corner), left out SKIP
  percent of the time on a generated level (`prop-skipped-p`, a prop's roll). `*decal-spots*`
  (`clear-level` empties it) is drawn by one `decal-pool` (`add-decal-pool`, `setup-scene`): every quad
  written once into one static buffer, one draw, each lit as the wall it lies on (`light_at` with the
  wall's normal), fogged and swept by a nova. Nothing is saved. In the corridor, cell, corner, long
  corridor, tee, vestry and crypt, each left out a third to two thirds of the time, so no room has the
  same every time. **The wyrm's wrung holes** (`add-wyrm-hole`, `*wyrm-holes*`, a theme decal, see "Themes"):
  no picture, but a `wyrm-hole-pool` drawing each as a quad `*wyrm-hole-size*` (1.6 m) on the wall whose
  shader twists the wall's own texture (`*wyrm-hole-wall*`, laid as `face_texel` lays it, a texel at a time)
  round a mouth `*wyrm-hole-radius*` across, `*wyrm-hole-twist*` turns and `*wyrm-hole-pull*` inward, so its
  seams and cracks run on into the swirl, and through the mouth a tunnel narrowing into the dark behind the
  wall (rings of the same stone at `*wyrm-hole-layers*`' depths, interior mapping), red motes drifting in it
  (`*wyrm-mote-color*`). They keep `*wyrm-hole-spacing*` (5 m) apart, off relief walls, and fit as a decal
  must (`decal-fits-p`); an opened window takes one down. A picture pasted on the wall looked like a decal
  over it, not a hole in it. **The Maw's bites** (`add-maw-bite`, `*maw-bites*`, the maw theme's decal): the Maw
  eating the world from its edges, holes bitten through the wall into a void. A `maw-bite-pool` quad each,
  `*maw-bite-size*` (2.4 m) times its scale, whose shader cuts its shape a texel at a time: a middle disc and 4
  to 6 lobes (`*maw-bite-lobes*`) from its seed, star-shaped from its middle (`reach`: everything nearer than a
  lobe's far side is cut, or two overlapping lobes left an island of wall), lobes whose sides all but meet
  grown to overlap (`make_lobes`: the sliver between them showed as a dotted crack); a broken lip a texel wide;
  the cut sides ray-marched `*maw-bite-depth*` through the wall in its own stone; stones torn off the wall's
  far face drifting into the void, and red motes drawn in from the rim, on the light clock's whole trips
  (`*maw-bite-trips*`, or they jumped as it wrapped). A bite keeps under the cornice or ceiling
  (`wall-headroom`: whatever first stands out over the wall in front of it), shrinking to fit, and isn't made
  under `*maw-bite-least*` (0.7) of its size. **Eaten doorways** (`eat-doorway`, from `seal-connector` in a
  maw block): `*eaten-doorway-chance*` (60) of its sealed doors and narrow doorways get one bite over a
  `*eaten-doorway-sill*` (0.75 m) of wall, within the doorway's width (`maw-bite-reach`), so none reads as a
  way through to jump into. Its plug's pilaster is left out then (`pilaster_plug_` pieces, `connector-plug`'s
  second argument): it stood across the hole. Measured staring into one, GPU 4.3 ms a frame against 3.9 looking away. Over run seeds 1 to 30 a level has 9.3 decals (0 to 20; before the fit test), 1.2 tapestries, 1.8 reliefs
  and 10.7 props (`tools/levelcheck --json`'s `decals`, `tapestries`, `reliefs`, `props`). The caves
  have none: their plans are `tools/cave_plans.py`'s. Decals in an unlit corridor barely show: put them by a torch, or make them bold.
- `src/windows.lisp` (after phantoms.lisp): windows between blocks. A blueprint's `door window` on a border wall
  (`! door window`, 6 columns on a north or south wall, 3 rows on an east or west one, centred on a cell's middle, a
  1.2 m sill of wall under it: `connector-sill`) is a window spot. The generator never grows the level through one
  (`window-connector-p`, `generate-level`'s `place`): it waits until another block's window meets it face to face, and
  then the two open as one portal (light and sound pass, nothing walks), else it is sealed with its plug, plain wall.
  An opened window is filled by a roll from where it is (`window-fill`, `*window-fills*`: bars half the time, else a
  pane of `quarry` glass or a slit 0.5 m wide, wall filling the rest): **bars** are drawn only (`window-bars`, one lit
  pool of procedural iron, `*window-bars*`) under a lintel at `*window-bars-top*` (2.6 m), so the opening is 1.4 m tall:
  no creature (all at least 1.5 m) fits it, and the 1.2 m sill is over a jump, so shots and sight pass the bars and
  bodies don't; **glass** is a pane of glass.lisp, broken as any. Opening one takes down the decals and banners laid
  over it (`clear-window-wall`). Trim across a window's wall (the plinth, the cornice) is ordinary wall, not its plug.
  Windows stay out of the walking checks (`unreachable-doorways`, `block-problems`) and are never the gallery's way in.
  Spots are on every plain stretch of outer wall of the built rooms and corridors (the chamber, cell, crypt,
  shrine, reliquary, vestry, forge, balcony, the altar room, corridors, corners, tees, the narrow passages); caves,
  rivers and set pieces have none, nor the hall, where pilasters, pillars, braziers or tapestries stand in front of
  every stretch: a window must not open behind anything standing against its wall. Most spots back onto rock, so about one window opens every two levels (32 in 60
  levels of run seeds 1 to 15). `*windows*` lists a level's opened windows and their fills. The wall round an
  opened window is two half walls, each block's own on its side of the wall's thickness (`window-wall`: its
  theme's wall, see "Themes" under "Generated levels"); one plain wall in both looked wrong in any theme.
- `src/phantoms.lisp` (after decals.lisp): invisible platforms, and the starbridge, the jumping puzzle built round them
  (`data/blueprints/starbridge.txt`, 4 × 4 cells, three storeys: a walkway with four doorways round deep water, a stair up
  the west wall to a landing and one doorway high in the north wall, and from the landing five platforms rising 0.4 m a jump
  round the room to a floating marble island with two treasure spots, two found items never plain (`pickup treasure`); two
  false clusters; a flyer and sometimes imps on the walkway, and half the time a caster on the island, which `on-island-p`
  keeps out of `stranded-creatures`). A blueprint's
  `phantom Y0 Y1` is a hidden solid (`make-solid`'s HIDDEN, so blood, rime and roots pass it by), `phantom Y0 Y1 false` none; each
  is a `phantom` in `*phantoms*` (`add-phantom`, from `place-block`; `clear-level` empties it). One `phantom-pool`
  (`add-phantom-pool`, `setup-scene`, `late-rank` 0.25) draws them: stars along each top's edges every `*phantom-star-spacing*`
  and the bottom's every `*phantom-under-spacing*`, each the forge maw's mote diamond in pink or blue (`*phantom-pink*`,
  `*phantom-blue*`), twinkling, from a static buffer; and while the player stands on a real one (`standing-on-phantom-p`) its
  faces show as plain stone (the stair's slabs on top, its courses on the sides, lit as walls are), `*phantom-opacity*`
  (half) see-through, in over `*phantom-glow-in*` and out over `*phantom-glow-out*`, from a small stream buffer
  (a pink and blue glow was tried first and dropped). Nothing shows as they come near. **Jump links**: `build-jump-links`
  (`build-level`, after the nav grid) links every cell on a real platform's top with every cell the player could jump to
  from it or onto it from (`*jump-across*` 3 m between cell centres, `*jump-rise*` 0.8 m up, a clear line, not water), in
  `*nav-jump-links*` (nav.lisp), and `nav-reached` follows them for the player's body only (`*nav-jump-body*`), so the
  doorway, pickup and exit checks see the island; no monster uses them. A level whose entry has `:starbridge-chance`
  (0.25 on a run's levels from level 3 on, `*starbridge-min-depth*`, never the settlement's, which borrows them) rolls for one from its seed on a random state of its own (`starbridge-pieces`), a set
  piece from 35% of its rooms on and 5 blocks in; over run seeds 1 to 30 it went in 5 to 14 blocks deep whenever the roll
  came up. `*starbridge-everywhere*` tries on every level. Run seed 9 has one on level 1. Nothing is saved.
- `src/footing.lisp`: moving on a slippery footing, Hexen's ice. A footing (`*footings*`,
  greybox.lisp, beside `*surfaces*`) belongs to a surface: whatever is drawn with surface
  `:ice` (a blueprint's `ice` material, `add-box :surface :ice`) is slippery, a box, floor slab
  or wedge alike. The solid carries it as an 8th value (`make-solid`'s FOOTING, after a cut of
  0 for a box; `solid-footing`), and `floor-footing x y z radius` asks what the floor at Y under
  a point is (the point decides, as in Hexen, unless the body stands on a ledge's edge with
  nothing under its centre). The nav grid keeps each cell's footing (`nav-footing-at`, the
  floor within `*footing-reach*` under a point), and `show-nav` tints ice cells blue. On ice
  `footing-drag` takes `:friction` (0.97) of the speed away per second, as an exponential, and
  `footing-push` pushes toward `:top-speed` (1.7) times the speed it would walk at: Hexen's
  `FRICTION_LOW` and halved thrust. So the player takes about 1 s to reach a run, slides about as
  many metres as m/s when they let go, and tops out near 12 m/s; in the air, holding a direction
  keeps their speed (air control steers but never brakes below it, on any floor; with no key held
  it does brake, at 12 m/s², unless a vortex threw them), so a run-up on ice jumps further. Creatures skid too: their `momentum` (a blow's knockback, and on ice their
  walk) slides them in `slide`, with the footing's drag on ice and `*knockback-friction*`
  elsewhere, and on ice `walk-path` hands over to `skid-path`, which only turns and pushes: a
  point is reached within `*skid-arrive*` or once passed (`*skid-pass*`), and it is stuck when it
  stays under a quarter of its walk speed. A melee creature slides on through its wind-up, so
  its blow can miss. Stepping onto ice mid-walk carries the walk's speed over
  (`update-footing`); hovering flyers have no footing. `tools/hd status` shows the player's
  footing and speed and each creature's footing. Pathing knows ice only as a cost: a walker's
  path search (`nav-flood`, under `*nav-hazards*` `:avoid` or `:wade`) charges a step onto a
  slippery cell `*nav-ice-cost*` (1.5) times its length, so routes keep to the snow beside a
  frozen river and cross it the short way; a straight walk still goes straight over it, skidding.
  Ice laid in play is a skin (`src/skins.lisp`, a rime hag's rime): `floor-footing` asks
  `skin-footing` first, and a creature's `update-footing` does unless `slips-on-rime-p` says no (the
  hag on her own ice); the nav arrays don't change, so paths don't cost it.
- `src/fx.lisp`: animated camera-facing effect sprites (`fx-sprite`, `spawn-fx`); fullbright,
  no fog. Projectiles are effect sprites. `face-camera` turns a sprite parallel to the view
  plane: about X by the pitch, then about +Y by the yaw (`nq*` turns by its first quaternion
  first, so the pitch's goes first). An effect sprite takes its first frame and faces the camera as it is made, not only each
  tick (a HUD element is put back flat on the screen, `initialize-instance :after` on `hud-element`:
  the weapons and hotbar icons, made facing a turned camera, drew edge-on and vanished) (an `upright-fx`, turned about +Y only, by `face-camera-yaw`): one entered during a tick is
  drawn before its first, and showed its whole strip squeezed into one cell for that frame, which
  the wildfire's flames, 16 a second, made a steady flicker of vertical stripes.
- `src/gore.lisp`: blood. `hurt` takes `:from`, the point the blow came from (the sword
  passes the player's feet, a projectile its flight; NIL means the player), and `bleed`
  sprays drops from the wound away from it, `*blood-back-spray*` of them back toward the
  attacker, `*blood-per-damage*` per point within `*blood-drops*`. A death adds `bleed-out`,
  a burst every way (`death-blood`, 0 for the acolyte, which burns; `bleeds` NIL for no
  blood at all). Drops fly under `*blood-gravity*` and stick where they cross a solid's face
  as splats, flat on the floor or a wall (a ceiling only stops their rise; a drop that goes
  in through a wedge's diagonal is gone, since a splat lies on a square face only, and a gib
  bounces off one, `diagonal-entry-p`, `reflect-off-diagonal`). `lay-splat`
  picks the splat: a drop faster than `*streak-speed*` across the floor smears into a streak
  pointing the way it went (snapped to a quarter turn), a bigger drop on a wall may run down
  it (`*drip-chance*`), and the rest are one of three round variants, turned and mirrored at
  random. A drop landing on a round splat on the same face (closer than
  `*splat-merge-reach*` of their radii together) pours into it instead: the splat keeps its
  blood as an area, grows by `*merge-spread*` of the drop's and takes the size that area
  fills, up to four puddle sizes past any one drop's splat. Sprays scatter too widely to
  pool, so the pools come from dripping: a hit leaves the wound dripping, nearly straight
  down, for `*bleed-per-damage*` seconds a point (a puddle under a creature that stands, a
  trail behind one that walks), and a corpse bleeds into a pool under it for
  `*corpse-bleed-time*` (`drip-blood`, from the creature's tick). A level keeps
  `*max-splats*` splats; past that the oldest dissolve, art pixel by art pixel, over
  `*splat-dissolve-time*` (`*splat-lifetime*` dissolves them by age as well; NIL, the
  default, keeps them). Every drop and splat is a slot in one `blood-pool` (`*blood-pool*`,
  entered by `setup-scene`): plain arrays (`*max-blood*` slots), written each frame into one
  stream-draw vertex buffer and drawn in one call. Drops face the camera plane, offset in
  view space by the shader; splats lie on their face, lit and shaded like it. `reset-run`
  clears it (`clear-blood`). `(spray-blood (vec x y z) dx dz count)` throws drops by hand.
  The frames are `data/sprites/blood/blood`, drawn by `tools/draw_blood.py` (drops, round
  splats and puddles, streaks, drips; its docstring has the layout), at the monsters' 64 px
  per metre. Its `ROUND_RADII` must match `*splat-radii*`.
  Gibs: a killing blow that leaves health below 0 by `*gib-overkill*` of the most (0.3; a
  creature's own `gib-overkill` overrides it: the knight's 0.15, since no one blow overkills
  60 by 18, the skeleton's 0.1) tears a creature with `gibs` apart instead (`gib-p`,
  `tear-apart`, `burst-gibs`): it vanishes (`gibbed`, until revival; its wound stops
  dripping) and its pieces fly out with a burst of blood, tumbling a quarter turn at a time
  and trailing drops, bounce off what they hit (`*gib-bounce*`, leaving a splat), and come
  to rest on the floor once slower than `*gib-rest-speed*`, standing upright and turned to
  face the camera like a billboard. They are slots in the same pool; a level keeps
  `*max-gibs*` at rest and dissolves the oldest. A creature's `gibs` is a list of groups,
  each a set's name in the blood strip and a piece number per gib, `(:head n)` for the one
  that flies from the top of the body. Sets are shared: `:flesh` (arm, leg, ribs, spine,
  organ, three chunks; no skin, so it suits any flesh-and-bone creature) serves the imp,
  knight, harpy and necromancer, the imp adding its own head and tail from `:imp`; the
  skeleton's `:bones` are its own. `gib-scale` draws a creature's pieces bigger or smaller
  (the knight 1.3), and the gibs of a creature that doesn't `bleed` leave no blood. The
  acolyte has none: it burns. A set starts as a generated sheet of pieces, each
  lying on the ground (`art/gibs/flesh-gibs-2.png`, from `art/prompts/flesh-gibs.txt` with the
  imp's turnaround and death sheet as references; the `:imp` set's is `art/gibs/imp-gibs-1.png`,
  the `:bones` set's `art/gibs/bone-gibs.png`), sliced by `tools/slice_frames.py` into
  `art/gibs/strips/<set>`, which `tools/draw_blood.py --gibs <set>=<strip>` appends to the
  blood strip with the turned frames; cells grow to fit the biggest piece. Every run
  rebuilds the strip, so pass every set. The generator draws the pieces bigger than asked,
  so `--pixel` is set by eye to the imp's scale (the head about 30 px across); the strip
  holds 256 frames at most, 4 a piece:

  ```bash
  python3 tools/slice_frames.py art/gibs/flesh-gibs-2.png art/gibs/strips --pixel 9 --filter box --colors 32 flesh:8
  tools/draw_blood.py data/sprites/blood/blood --gibs imp=art/gibs/strips/imp --gibs flesh=art/gibs/strips/flesh --gibs bones=art/gibs/strips/bones --gibs clay=art/gibs/strips/clay --gibs wood=art/gibs/strips/wood
  tools/restyle.py --house data/sprites/blood/blood.png
  ```

  The broken props' sets (src/props.lisp) are `art/gibs/clay-gibs-1.png` and `wood-gibs-1.png`
  (`art/prompts/clay-gibs.txt`, `wood-gibs.txt`, the style anchor and the props' sheet as
  references), the clay muted as the pots were, before the strip is drawn:

  ```bash
  python3 tools/slice_frames.py art/gibs/clay-gibs-1.png art/gibs/strips --pixel 12 --filter box --colors 32 clay:8
  python3 -c "from PIL import Image; p='art/gibs/strips/clay.png'; im=Image.open(p).convert('RGBA'); a=im.getchannel('A'); h,s,v=im.convert('RGB').convert('HSV').split(); o=Image.merge('HSV',(h,s.point(lambda x: round(x*0.6)),v.point(lambda x: round(x*0.75)))).convert('RGB').convert('RGBA'); o.putalpha(a); o.save(p)"
  python3 tools/slice_frames.py art/gibs/wood-gibs-1.png art/gibs/strips --pixel 8 --filter box --colors 32 wood:8
  ```

  A tumbling gib is drawn round its middle, so once one has bounced off a floor (bit 7 of its side)
  it is drawn raised by its largest half-height, and doesn't sink into the floor it slides along.
- `src/sparks.lisp`: sparks, embers and grit, simulated like the blood (`spark-pool`,
  `*spark-pool*`, entered by `add-spark-pool` in `setup-scene`): plain arrays of `*max-sparks*`
  (2048, for a blizzard's flakes) slots, written each frame into one stream-draw vertex buffer and drawn in one call, nothing
  allocated a frame. They draw no art: each is a quad in the view plane on which the shader lays
  whole texels of the 64-a-metre grid, at least a pixel each (`view_rows`), in three colours of the
  house palette (`*spark-ramps*`: `:steel`, `:ward`, `:fire`, `:lava`, `:dust`, the novas' `:frost`,
  `:shock`, `:drain`, the wildfire flask's green `:wildfire`, a wall struck's `:wood` and `:snow-chips`, a broken window's `:glass-red`,
  `-gold`, `-blue`, `-green`, `-violet` and `-teal`), fullbright,
  unfogged and opaque. A **spark** is a streak, its tail as far behind its head as it moves across
  the view in `*spark-streak-time*`, 1 to `*spark-max-streak*` (9) texels, the first third its
  ramp's hotter colour; it falls under `*spark-gravity*`, bounces off solids (`bounce-spark`, on
  gore's `crossed-face`, `move-to-face` and `reflect-off-diagonal`), lies on a floor it strikes
  slower than `*spark-rest-speed*`, cools down its ramp over `*spark-life*` and goes. An **ember**
  climbs to the rise it left at, wanders on two crossed waves, keeps its heat longer and blinks
  out over the last `*ember-blink*` of its life; rock or a liquid puts it out. A **flake** (state 7)
  goes where the winds carry it (`wind-carry` over `*winds*`, which this file defines), fluttering up
  and down `*flake-flutter*`, a streak as long as its speed; out of every wind it slows and falls at
  `*flake-fall*`, and rock, a liquid or its life's end takes it (the rime hag's blizzard). **Grit** (a texel,
  or a 2 × 2 chip lit from the upper left, `*grit-big-chance*`) falls, bounces once, settles for
  `*grit-rest*` and dissolves a texel at a time. A liquid swallows any of them.
  `(spray-sparks at dir count &key kind ramp speed spread)` throws them (DIR NIL: up, any way above
  level); the hooks are `shield-sparks` (off a shield's face, its ward's violet for anyone but a
  knight: `block-hit`, so a spell, bash or sweep glancing off, and a sword or spear blow on a
  covered view, `swing-strike`), `strike-sparks` (the spear's counter, its thrust's counter sparks; the
  maul's blow, its sparks 6 to 26 by charge, faster too), `floor-sparks` (the earthshake, in
  front of the player; the ogre's landing and slam, where its maul comes down), `kick-grit`,
  from `kick-dust` (ogre.lisp), `*grit-per-puff*` round every dust puff, and `wall-sparks`, a
  melee blow that found no one striking a wall or floor (`wall-strike`, sword.lisp): off the face
  about its normal, glancing the way the blow came in (`*wall-spark-glance*`), the sparks and grit
  the surface's share of the weapon's (`*wall-strike-kinds*`: stone sparks and throws dust, ice-rock
  fewer sparks and frost chips, slick ice and snow only chips and a puff, wood only pale
  splinters). Embers rise from
  `*ember-sources*` (`add-torch-embers` from `add-torch`, `add-lava-embers` from `add-liquid` for a
  surface that glows, as many as its area, `*lava-ember-area*`; `clear-level` empties them), each on
  its own timer, only within `*ember-reach*` of the player (`send-up-embers`), and only while the
  world runs; they never take a slot from a blow's sparks (`spark-slot`'s AMBIENT). A save leaves
  them out, as status auras are, and `reset-run` clears the pool (`clear-sparks`). `map-hot-sparks`
  hands a glow layer every spark and ember (place, heat, ramp); nothing calls it yet.
  `tools/spark_shots.sh DIR` stages a shot of each hook (`BEFORE=1` without the pool), stepping the
  pool by hand while the world is frozen. Cost, 495 particles in the middle of the view, world
  frozen, vsync off: GPU 2.32 ms a frame against 2.30 with none, writing the buffer 0.07 ms of CPU
  and a tick of `step-sparks` 0.08 ms; under llvmpipe ("Slow machines") 120.4 against 119.3–119.8
  ms at full scale and 41.4–41.6 against 40.9–41.3 at ½.
  **Lightning** lives here too (`bolt-lines`, `*bolt-lines*`, entered by `add-bolt-lines` in
  `setup-scene`): `bolt-line` adds a jagged bolt between two points, midpoints moved across it
  `depth` times (on a `:sphere` each is put back on it, so the bolt runs over its surface), with
  forks (`:branch`) and segments left out (`:drop`, a bolt breaking up), every segment lasting
  `:life` seconds, so whatever makes bolts draws them anew to make them crackle. They are plain
  arrays (`*max-bolt-segments*`, 2048) written into one stream-draw buffer and drawn in one call:
  each segment a quad facing the view, its ends snapped to the art's pixel grid on screen (a 240th
  of the rows, but never more than a world texel at that end's distance, `art_at`, so a far bolt shrinks
  as the sprites round it do), a yellow edge `width` art pixels wide and a white core one wide (`*bolt-edge*`,
  `*bolt-core*`), added over what is behind it. Only the shock nova uses it so far.
- `src/spells.lisp`: the composable spell model (`define-spell`, effects, `spell-power`, tiers,
  `spell-cost`), the deliveries (projectile, seeker, beam, nova, circle), the player's `bolt`, `absorb`
  and `heal`, the acolyte's `cinder` and the necromancer's `grave-skull` and `grave-spikes`. An effect
  has a kind, a magnitude range, a duration, an area, a target type (`:self`, the caster; `:target`,
  what the delivery hits) and, for damage, an `element`. `*effect-kinds*` says what each kind the
  spellforge offers is (its base, how its duration counts: `:instant`, `:over-time` (magnitude per
  second) or `:status`, who it may strike, and the forge's caps).
  **Power** (`spell-power`) is a spell's strength as one number: for each effect, `effect-cost`, the
  base (by element for damage, `*element-costs*`: fire 1.5, frost and shock 1.7; heal 1, knockback 0.5,
  slow 0.12, drain 2, ward 0.4, absorb 0.2) times the average magnitude, times the duration's factor
  (instant 1, over time duration × 0.6, status 1 + duration / 5), times 1 + area, times the delivery's
  `*delivery-cost-scales*` (touch 0.75, seeker 1.3, beam 1.4, nova 1.5); summed, rounded up. Dust
  (`spell-dust`), enchantments (`enchant-cost`, half the power a blow) and found runes are priced by it.
  **Tiers** (`spell-tier`): a spell's tier follows from what it is, the first whose rules it meets
  (`tier-fault`), and `tier-reason` says why it isn't the one below, and as its second value the part
  to blame, which the spellforge outlines (`:delivery`, `:power`, `(:kind n)` and the like). **Free**: a projectile, touch or
  seeker; one damage effect, plus knockback of at most `*free-max-knockback*` (4); nothing lasting, no
  area; power at most `*free-max-power*` (14, the Fire Bolt's). An Absorb is always stamina (below). **Stamina**: any
  delivery but self (`*stamina-deliveries*`); at most `*stamina-max-effects*` (2) of damage, knockback
  and slow (`*stamina-kinds*`); `*stamina-max-duration*` (4 s) and `*stamina-max-area*` (1.5 m) at
  most; power at most `*stamina-max-power*` (40), a beam `*stamina-max-beam-power*` (20). **Mana**:
  anything else, every heal, ward and drain, and the spells the forge doesn't make (the tornado, the
  creatures'). A cast takes `spell-price` (player.lisp): nothing, `spell-stamina` (its power) or
  `spell-cost`, the mana: the power, its striking effects at `*cast-strike-scale*` (0.5, what the same
  spell costs a blow as an enchantment), its self effects whole; one the forge doesn't make, its whole
  power. So the Fire Bolt (14) is free, a fire projectile of 21-30 (power 39) costs 39 stamina, heal
  (17) 17 mana, and a fire burst of power 50, 25 mana. The player's starting spells must be ones the
  forge makes, ranges, power, flight and all (`forgeable-p` and `check-starting-spells`, forge.lisp,
  which warns as it loads, and also if the bolt, `*free-starting-spells*`, isn't free: a
  forged range is `*magnitude-spread*` of its top up to it, and damage always has an element).
  **Overcharge**: a striking stamina or mana spell (`overchargeable-p`, player.lisp: projectile, touch,
  seeker, nova) held is cast as `overcharged-spell`, a copy (`scaled-spell`) with magnitudes × (1 +
  `*overcharge-strength*` (0.6) × its charge) and `spell-overcharge`; a full one (`full-overcharge-p`)
  isn't turned back by a shield or ward (`deflects-p`) but knocks it aside (`overcharge-breaks-guard`,
  `knock-guard-aside` in maul.lisp), and its damage always flinches (`:force-pain`; a boss rolls with
  `*overcharge-pain-bonus*`). **Seeker**: a projectile that picks the live creature nearest the aim
  (`seeker-mark`, within `*seeker-cone*` and `*seeker-range*`, in sight) and turns after it at
  `*seeker-turn*`. **Beam**: no flight; it strikes the first body or wall along the aim within
  `*beam-range*` (12 m) at once (`beam-end`, `beam-strike`; a covering shield stops it; for any
  caster but the player it reaches the player's body too), its light a
  `beam` (a shared ribbon, `*beam-vao*`, staged by `preload-spells`, texel-stepped, added light). The
  player holds a beam (player.lisp): every `*beam-pulse*` a `pulse-spell` with
  `beam-pulse-share` of its instant effects, for that share of its price; a creature holds one too
  (the arc votary, votary.lisp), each strike a `beam-pulse` source: on the player, no shove or hit-stop
  (`effect-shove`), the shield meeting it anyway (`hurt-player`'s `:blockable`) for its own stamina
  (`effect-block-cost`, `:block-cost`). **Nova**: a sphere growing
  from the caster's chest out to its `spell-nova-radius` (`:nova-radius`, by default `*nova-radius*`,
  5 m; the rime hag's 5, the Winter Crone's 7) plus its effects' area over `*nova-grow-time*`
  (0.4 s), from `*nova-start-radius*` and slowing as it goes (`spell-nova`, `place-nova`; its camera
  kick `*nova-camera-shake*`). It spares its caster; the bodies it reaches (`burst-victims` at the
  cast, nearest first, by `nova-distance` to their upright cylinder) are struck as the sphere reaches
  each (`nova-strike-body`), every striking effect whose reach covers it, pushing away from the
  centre. Its look is its element's (`nova-style`, `*nova-styles*`: the first damage effect's fire,
  frost or shock, else `:drain` for a drain, else `:force`). All but shock grow a dome (`nova-dome`, a
  shared sphere `*nova-dome-vao*`, added light like the aurora, its curtains sized in metres on its
  surface so that from inside they recede as it grows): fire's streaks lick and climb with ragged
  tops, frost's are hard pointed shards that barely move, drain's hang from the top, force's are the
  aurora's; a slow in the spell halves their pace and adds a sinking haze. Shock's is a cage of
  lightning instead (`nova-lightning`, `bolt-line` in sparks.lisp): `*nova-cage-bolts*` bolts over the
  sphere, most on the side the player looks, drawn anew every `*nova-crackle*`, breaking up in the
  second half of its growth, and at each body struck a bolt in from the cage, bolts crawling round it
  for 0.15 s and a jump to the nearest other creature within 3.5 m. The newest nova keeps the
  `*nova-sweep-...*` variables (greybox.lisp) that the lit shaders' `nova_sweep` reads: a bright band
  `*nova-band-width*` wide where the sphere meets the level and the monsters, a dithered trail behind
  it, and after fire a scorch, after frost a rime, in soft patches, fading over `*nova-trail-time*`
  (1.2 s). Each look throws its particles while it grows (`*nova-particles*`, `emit-nova-particles`:
  fire's embers, frost's glitter and chips, shock's sparks, force's grit; drain's motes stream from
  each body struck back to the caster). A save keeps one in flight (`saved-slots`). Measured with one
  frozen mid-growth in the test hall, vsync off: GPU 2.84 ms a frame with fire's dome, 2.37 with
  shock's lightning, 2.12 with none. A projectile remembers who first fired it
  (`launcher`); the player's free ones fly `*free-projectile-lifetime*` (1 s, 20 m;
  `projectile-lifetime`). A projectile that reaches a body that `absorbs-p` it (the player's Absorb,
  magic.lisp) is swallowed (`absorb-projectile`) before its effects. An effect with an area
  bursts where its spell strikes (`burst-spell`, over `burst-victims` in magic.lisp: every body
  the ball of that radius reaches, `burst-reaches-p`, sphere against the body's upright cylinder,
  with a clear line to it, `clear-line-p` in gore.lisp, up, down or across, so no burst reaches
  through a floor or ceiling; but the caster and those it spares), the impact drawn over the same
  ball (`play-impact`: itself at most `*burst-scale-limit*` bigger, then `burst-shells`, copies at
  their own size on shells `*burst-shell-step*` apart, Fibonacci spheres, at most
  `*burst-max-copies*`, none in a solid or behind one from the middle: a dome on a floor, half a
  ball on a wall); a strike without a projectile (a touch, an enchanted
  blow) goes through `strike-with-spell` and a `strike` source. A spell the player forged isn't in
  `*spells*`: `spell-spec` and `spec-spell` turn one into plain data and back (a save keeps it so),
  and its look is its element's or first effect's (`*spell-looks*`: the bolt's frames recoloured
  into `data/sprites/spells/` by `tools/recolor_hue.py ... --from 30 --reach 60 --hue H --spread
  0.5`; frost 200, shock 58 with `--spread 0.25`, drain 345, heal 110, arcane 285; a ward's and an
  Absorb's, `:ward` and `:absorb`, only colour the hands, borrowing heal's and arcane's frames), each
  preloaded by `preload-spells`. A new effect kind is a method on `apply-effect`, for a
  `creature` target and (in player.lisp or magic.lisp, loaded later) a `player` one; where the effect came
  from and which way it pushes are `effect-origin` and `effect-direction` of its source (the
  projectile, or the circle), and `effect-unblockable-p` whether the player's shield counts
  (the circle's comes up from the floor). A projectile hits any live creature or the player except its
  `caster` and those the caster `spares-p` (a necromancer, its undead). A spell's `homing`
  (radians a second) turns a creature's projectile after the player's chest (`steer`), so a
  late sidestep still dodges a slow one; a shield that turns it aside ends it. `lifetime`
  overrides `*projectile-lifetime*`.
  The `:circle` delivery (`grave-spikes`, `spell-circle`) is drawn round a point on the floor:
  its sign (`circle-animation`, lying flat, drawn in over `*circle-draw-in*` of the wind-up,
  then pulsing), an `aurora` round its rim, and a lamp that brightens to
  `*circle-light-color*`. The aurora is a curtain like the northern lights, rising to
  `*aurora-height*`: a ring of `*aurora-segments*` quads that its vertex shader sways into
  drifting folds above the foot (the foot stays on the rim), and its fragment shader fills
  with soft vertical streaks of many heights (smooth noise that repeats round the ring, so
  it meets itself), a glowing band along the foot, the colour wandering through the
  necromancer's greens (emerald, acid, sea-green) round the ring and deepening toward the
  top. It is added
  over what is behind it (`gl:blend-func :one :one`, no depth written), so it needs no
  sorting against other glows; it draws both faces. `:arc` (radians either side of
  `aurora-arc-middle`, an angle from +X toward +Z) spreads the same ring over a sector only,
  fading at its ends; pi, the default, is the whole ring. Every
  aurora shares one ring (`*aurora-vao*`), staged by `preload-spells`: a vertex array made
  mid-game is never loaded onto the GPU. After its `windup` it strikes, once, everything living with feet in
  it (the effects' `area` is the radius, within `*circle-reach-height*` of the floor) except
  its caster and the `undead`, wrenching `*harvest-blood*` drops straight up out of each
  (`harvest`), and its `strike-animation` bursts up in `*strike-rings*` from the middle out.
  Once cast it goes on alone: hitting or killing the caster doesn't stop it, and it spares
  no one's allies. `tools/draw_grave_circle.py data/sprites/grave` draws the sign; the
  skull and the bone spikes are generated sheets (`art/spells/`, from
  `art/prompts/grave-skull.txt` with the bolt sheet, and `bone-spikes.txt`):

  ```bash
  python3 tools/slice_frames.py art/spells/grave-skull-2.png data/sprites/grave --pixel 5 --filter box flight:5 burst:7
  python3 tools/slice_frames.py art/spells/bone-spikes-1.png data/sprites/grave --pixel 3.5 --filter box --colors 32 --anchor bottom spikes:8
  ```

  To look at one: `tools/hd '(game (cast-spell (find-spell (quote grave-spikes)) (v+ (feet *player*) (vec 0 0 -4)) (vec 0 0 1) (scene +main+)))'`.
- `src/vortex.lisp`: the tornado, the spell `tempest`, delivery `:vortex` (`spell-vortex`, an
  `fx-sprite` that draws nothing itself, like `spell-circle` for saves and resets). It takes
  everyone, its caster too. Each actor runs its part in its own tick (`whirl-step` from the
  creature's, `whirl-transitions`, `orbit-player` and `end-player-flight` from the player's, so
  the camera can't lag), on the slots of the `whirlable` mixin (creature.lisp, on both). **Pull:**
  within `*vortex-pull-radius*`, on its storey (`vortex-reaches-p`, as `clear-path-p` looks across
  at one height) with a clear line (looked for 10 times a second), an actor is dragged, as a
  displacement rather than a velocity since a walk would cancel that (`move-pulled`, the `pull`
  slot), up to `*vortex-pull-speed*` (5.5 m/s, so a walk loses near the middle and a run escapes).
  **Catch:** within the spell's `:area` plus half its body's radius (`catch-actor`; `note-caught`,
  and `break-flight` for an ogre's leap or a flyer's dive). **Whirl** for `*whirl-hold*`
  (`orbit-point`): round the moving centre, spinning up over `*whirl-spin-up*`, carried up to
  `*whirl-lift*` or under the ceiling (one `nav-room-around` per vortex per tick, `ceiling-above`
  being far too slow), its body no longer solid (`body-solid-p`), losing the spell's `:magnitude`
  a second through `burn` and `burn-due`, which don't hit-stop. Walls narrow an orbit
  (`note-orbit-miss`), and `*whirl-stuck-limit*` off it ends the hold. An orbit moves an actor at
  most `*whirl-step*` a tick (`orbit-step`): a move is only tested where it ends, so a jump to an
  orbit point beyond a wall would land there. A creature shows its
  flinch frame with its `facing` spinning, so its views cycle. **Throw** (`throw-actor`): along
  the orbit and a little out, at `*fling-speed*` and `*fling-lift*`, both scaled down by
  `knockback-scale`, when its hold ends or the vortex dies away; `spat-timer` keeps it from being
  pulled for `*spat-time*`. A creature flies on `flight` (`fly-thrown`), stopped by walls and bodies,
  and lands on `nav-floor-at` or where `fits-at-p` fails below, its speed going into `momentum` and
  `land-thrown` staggering it (a flyer lies downed). The player flies on `velocity` through
  `walk`, which keeps their speed while `flung` with no key held. What a thrown actor hits
  hurts it (`hit-surface`, see "Impacts" under `src/creature.lisp`): walls, bodies, the ceiling
  and, while `flung`, the floor, and the orbit dashing it against a wall (`note-orbit-miss`, once
  each time walls start keeping it off its orbit, at the orbit's speed). **Struggle:** the
  player's wish, as far as it points away from the centre, widens their orbit against
  `*whirl-draw*`; past `*whirl-escape*` they drop out at `*struggle-fling*` of a throw. The
  vortex paths on the nav grid under `*nav-hazards*` `:ignore`: a creature's after the player, the
  player's after the nearest creature it sees (`vortex-target`), keeping its heading once its
  quarry is inside. `vortex-aim-point` places the player's where their aim meets the floor, 3 to 8 m
  off. It shows as a `funnel` (a shared mesh, `*funnel-vao*`, staged by `preload-vortex`; spiral
  bands snapped to whole cells, premultiplied, no depth written, `late-rank` 0.5) with `ogre-dust`
  puffs round its foot; from inside, `whirl-streaks` (hud.lisp) rush across the view. It is a
  **wind** (`*winds*`, spells.lisp): a projectile passing within `*vortex-deflect-margin*` of its
  funnel's wall, any caster's, is turned `*vortex-deflect*` (9 rad/s) the way it spins (`wind-turn`),
  and less and less out to `*vortex-deflect-reach*` (4 m) past the wall (`vortex-deflect-reach`, a
  generic on the caster: 4.5 rad/s at 3 m from the middle, none past 5), so a Fire Bolt crossing it
  goes off about 45 degrees and one passing beside it is bent too. Dust swirls round it as far
  (`blow-field-dust`, `*field-dust*`; its `wind-carry`), so the field shows. To look at
  one: `tools/hd '(game (cast-spell (find-spell (quote tempest)) (vec 0 0.5 1) (vec 0 0 1) (scene +main+)))'`.
- `src/wraith.lisp`: the `gale-wraith`, a `flyer` and an `ability-user` (monster.lisp) that
  floats `*wraith-hover*` off the floor, in sword reach. Its tornado takes a `*tempest-cast-time*`
  (1.5 s) cast: `begin-tempest` lays a `gale-sign` (`sign-frame`, a lamp, a thin funnel and, round
  its rim, the necromancer's `aurora` in `*sign-aurora-colors*`, its streaks leaning and running
  round it, `*sign-aurora-spin*` and `*sign-aurora-twist*`) on the
  floor under the player, and `release-attack` raises the tornado there. The sign despawns itself once
  `casting-tempest-p` is false, so a flinch (`hurt`'s `stop-walking`), a timed bash, its death or
  being caught all end the cast at one stroke. A broken cast may be tried again after
  `*tempest-retry*`, a released one after `*tempest-cooldown*`, and only one of its tornadoes is up
  at a time. Otherwise it throws `gust`s: a `:gust` effect throws the player, toward its tornado
  if one is near, and with lift, since a shove on the floor dies at once. It has no walk.
  `casting-tempest-p` is a generic, so a boss's tornado cast keeps its sign up too.
  **The gale front**, the Storm Wraith's own move (`:gale`, Move, its `gale-mixin`; `gale-ready-p`,
  `begin-gale`, `update-gale`), cast while no tornado of its is up, every `*gale-cooldown*` (16 s): a
  2.5 s cast (3.75 the first time) through which a wind (`gale-wind`, in `*winds*`) rises across its
  arena along one axis, toward the doorway, enraged along either axis either way. Dust (`:gale`
  sparks, flakes) flows on it, `*gale-dust-rate*` a second and faster as the cast goes on, and
  `gale-flow` turns it round each block's sides or up over it as it comes to one: what goes over arcs
  up to `*gale-arc*` (2.2 to 3 m, each mote its own height, so in the lee it flies well over a head)
  `*gale-arc-boost*` faster than the wind round it, dust curling up off the block's upwind top edge
  (`*gale-edge-spray*`); past the lee, `*gale-lee*` (3.5 m), it closes in: the dust never enters a block's lee, the rectangle of its
  width behind it, and that is where the player is safe (`gale-sheltered-p`, feet within
  `*gale-shelter-rise*` of its floor). A block is a free-standing box inside the arena 1.0 to 1.7 m
  tall and 0.8 to 2.6 m across (`gale-covers`): the aerie's four; its galleries shelter nothing. Some
  dust starts in front of each block so the turning shows. The rising wind is `gale-rise`, its volume
  climbing with the cast. At the release the gust (`gale-gust`, quieter in a lee) blows
  `*gale-time*` (1.4 s): the player anywhere else, galleries included, takes `*gale-damage*`, is
  lifted and carried downwind at `*gale-speed*` (13 m/s, `carry-player`, `flung`) into whatever is
  there (Impacts: about 12 more off a wall), and grit flies off the blocks' upwind faces. Its wind pushes
  every projectile in it along its way, out of the lees (`wind-drift`, spells.lisp's `blow-projectile`):
  `*gale-drift*` (28 m/s²) by the cast's end, in proportion to how far it has come, `*gale-gust-drift*`
  (45) in the gust; a Fire Bolt across it comes 13 to 33 degrees off halfway through the cast (by its
  `gust`), about 60 at its end. The wraith
  rises `*gale-rise*` out of the way through the cast's end (its `hover-height`, and lifted itself
  while it attacks) and is no body while it blows. Saved: `gale-axis`, `gale-sense`, `gale-left`,
  `gale-caught`.
  **Against a player who keeps off**, two more, besides its tornadoes bending shots 4 m out as every
  tornado does (vortex.lisp): it **slips aside** `*slip-distance*` in `*slip-time*` from a projectile of the
  player's fired from over `*slip-range*` (7 m) off, `*slip-chance*` (33) percent of the time
  (`evade-projectile`, `slip-aside`, `update-slip`); and in its phase two, with the player over
  `*catch-min-range*` off, **catch and return** (`:catch`, Guard, `catch-ready-p`), raised where its
  orbit has room (`catch-room-p`; else it glides at `*catch-glide-speed*` to the nearest spot within
  `*catch-search*` that has, `begin-catch`, `catch-spot`, `catch-pending`): through its 3 s
  wind-up a shell of wind (`catch-wind`, dust and the tornado's loop) catches every projectile of the
  player's about to reach it (`catch-projectile`, from `evade-projectile`), which circles it
  `*catch-orbit*` out (`orbit-caught`); at the release they are thrown back at the player one after
  another (`release-catch`, `throw-back`, the wraith's now, `*catch-return-speed*` as fast). A broken
  cast lets them fly off. Not saved: a load lets them fly on.
- `src/firestorm-look.lisp` (after wraith.lisp, before acolyte.lisp): how the acolyte's firestorm
  looks once it burns: the `fire-column`, the `storm-scorch` on its floor and the `storm-debris`
  going round it. See "The acolyte" under "Creature movement" below.
- `src/acolyte.lisp` (after wraith.lisp, before boss.lisp; it needs the abilities and the circle):
  the `acolyte`, an `ability-user` with the cinder (`:cinder`, its first) and the firestorm
  (`:firestorm`), the `firestorm` entity (a `spell-circle`) and its `falling-cinder`s. See "The
  acolyte" under "Creature movement" below.
- `src/knight.lisp` (after acolyte.lisp, before boss.lisp): the `knight`, an `ability-user` with the
  mace (`:mace`, its first) and the shield charge (`:shield-charge`). See "The knight" under
  "Creature movement" below.
- `src/riftwalker.lisp` (after boss.lisp, whose `free-spot` and `same-arena-side-p` it uses): the
  `riftwalker`, a masked assassin, an `ability-user` and a melee hunter (`ranged-p` is true only
  while a cast of its runs, so the cast turns after the player as a caster's does) that flanks.
  Its stab is its only damage. Its other abilities move things, chosen in `special-attack`:
  `:call` (cd 14 s) brings the live ally nearest it (within `*call-reach*`, at least
  `*call-min-distance*` from the player, no boss, and on its own side of the arena's walls, so
  nothing is called into a sealed arena or out of one) to stand to the player's front quarter on the
  side away from the riftwalker (`call-spot`), a 1 s cast
  marked by a `rift-sign` on the floor (`tools/draw_rift_sign.py data/sprites/rift`) that a flinch
  breaks; `:push` (cd 12 s) with the player on top of it while it is under half health or their
  shield is up (the Rift Lord's whenever the player is on top of it: a boss answers where the player
  stands, never what they hold up); else `:pull` (cd 8, 6 to 16 m) or `:swap` (cd 10, 5 to 14 m), 50/50 when both are
  ready. The three are projectiles at 10 m/s (`rift-pull` violet, `rift-swap` gold, `rift-push`
  cyan by their light), with effects `:teleport-to`, `:swap` and `:teleport-away`. They pass
  through every creature (`spares-p`): a rift that struck the ally it had just called stood in
  its line swapped the two. A sidestep dodges them and a raised shield facing them stops them
  (`rift-stopped-p`); a knight's shield sends one back as its own, which moves whatever it then
  strikes (the effects are methods on `apply-effect` for any target). A pull puts the target in front of the caster (`spot-around`), turned to it, and
  the stab follows; a swap trades places, the player keeping their facing, and `*pounce-delay*`
  later it blinks in right behind them (`pounce`); a push sends the target to `spot-away`, a dry
  cell `*rift-away-walk*` (10 to 25 m) of walking off and within `*rift-away-within*`
  (`nav-reachable-spot`'s `:test`), so the way back is always on foot. Every destination keeps to
  its side of the arena's walls. **Blink**: every `*blink-interval*` (4 to 8 s) of hunting it steps
  through a rift to a random spot `*blink-range*` (3 to 6 m) off in sight of the player
  (`blink-spot`), and, past `*blink-cooldown*`, `*blink-dodge-chance*` (35%) after a hit it lives
  through (`react-to-hit`, a generic `hurt` asks) and `*blink-evade-chance*` (50%) when the
  player's projectile is about to reach it (`evade-projectile`, asked once per projectile from its
  tick, `*evade-look-ahead*` ahead, spells.lisp). Moving goes through `teleport-actor` (the
  player's is `teleport-player`, player.lisp: stopped, out of a vortex, the eye snapped, the view
  flashing `*rift-flash-color*`) and `rift-move`, a `rift-flash` at both ends. Rolls use
  `*roll-random*`. As a boss it is the Rift Lord (`riftwalker-boss`), denied the
  boss's `:blink`, and an elite as `elite-riftwalker`. It spawns from level 2 of a run on (weight 1,
  then 2 on level 3). Kill gold 12. On the test level it stands by the hall's west wall. To try it:
  `(setf (alert riftwalker) 30.0)` with the player 6 to 16 m off for a pull, and `(cooldowns
  riftwalker)` to hold the others back (`(list :pull 0.0 :swap 100.0 :push 100.0 :call 100.0)`).
- `src/hag.lisp` (after riftwalker.lisp): the `rime-hag`, the frost caster, with her elite and
  boss (`elite-hag`, `hag-boss`, the Winter Crone). See "The rime hag" under "Creature movement".
- `src/votary.lisp` (after hag.lisp): the `arc-votary`, a blind storm-priest that holds a shock beam,
  its elite (`elite-votary`) and its boss (`votary-boss`, the Arc Hierophant). See "The arc votary"
  under "Creature movement" below.
- `src/bloodroot.lisp` (after votary.lisp): the `bloodroot`, the last level's new monster, a
  rooted heart-bulb whose roots spread over the floor and walls; see "The bloodroot" under "Creature
  movement" below. Also the `root-floor` that draws every carpet, and its elite and boss.
- `src/warlord.lisp` (after bloodroot.lisp): the Ogre Warlord's boulder volley, which needs the spells
  and the boss that load after ogre.lisp; the rest of the Warlord is in ogre.lisp.
- `src/boss.lisp`: the boss at the end of a run, in the arena block the run's last level ends in (its lair,
  below). It is an
  empowered form of one of the monsters in `*boss-kinds*` (the kinds only, in the order a seed
  draws them; each one's class such as `imp-boss` `(boss imp)`, title such as "Imp Overlord",
  scale, traits, kit and name parts are its template's `:boss`, monster.lisp), every kind as
  likely. **Each kind is one boss**: its powers are its kit's (`:kit`, `kit-powers`): its signature
  power, or none where its kind's own abilities are the signature; a second power, one of two; and its
  phase-two power, which comes in as it enrages at `*boss-enrage-at*` (half) health (the last of
  `boss-powers`; `active-power-count`, `has-power-p`). The kit also gives its `turn-speed` (`:turn`, what
  lets the player get behind it) and what a blow from behind does to it (`:rear`, 1.25 for the kinds that
  walk and turn: `rear-scale`, from `hurt`'s `:from`). The kind, the second power and a name from the
  kit's `:names` parts ("Urmok, Ogre Warlord", `given-name`, `boss-title`) come from the run's seed on a
  random state of their own (`boss-for-run`), so the run knows its boss before the last level is built and
  the boss no longer draws from the generator's state; off a run (the debug level) `make-boss` draws them
  from `*block-random*`, a new boss each build. `kit-problems` (warned as main.lisp loads) checks every
  kit names powers that exist and suit it. `*boss-override*`: `'("ogre")` (its first second power),
  `'("ogre" :summon)` (that second power), or `'("ogre" :fire-volley :summon :blink)` (those powers, the
  last its phase two), for testing (a `defparameter`: reloading boss.lisp clears it, so set
  it again after). Empowered: drawn `scale` times bigger (`size-scale` on
  `creature`, which every strip's `:size` is multiplied by), about 3 m, `*boss-health*` (575),
  `*boss-pain-chance*` (1, the weapon's bonus still added), melee × `*boss-damage-scale*`, and all it deals the player (blows, spells, powers, statuses) × `*boss-harm-scale*` (1.15, `hurt-player` by its `:by`), knockback at most `*boss-max-knockback*`,
  never gibbed, flyers hovering `*boss-hover*` so the sword reaches them, step `*nav-tall-lift*`
  since it is taller than `*nav-clearance-height*`. No vortex pulls or catches it (`vortex-proof-p`).
  It glows: `rim-glow` (monster.lisp), a shader mixin the boss and elites (`src/elite.lisp`) share, multiplies it
  by its `rim-shade` (the boss's `*boss-shade*`) and draws a pulsing rim on every opaque texel
  beside a see-through one (on that class's program only), in `*boss-glow-color*`, with a lamp of
  its own (`light-rim`). Warded shows as an arc of violet `aurora` on the floor round its
  front (`update-ward`, `*ward-colors*`), over exactly the sector its reflection covers
  (`ward-arc`: the billboard views `shield-views` covers, a quarter of pi each, so 135°), turning
  with its facing (`ward-arc-mixin`, which a warded elite has too: `ward-up-p` says whether it
  shows, `ward-hum-p` whether it hums). Powers are
  `boss-power`s (`define-boss-power`, monster.lisp, so a kind's file can define its own: cooldown, frame times on the kind's `power-animation`, the
  4-frame attack or cast strip (its template's boss `:strip`, else its attack's), `usable`, `start`, `release`, and `deny`, the kinds and traits that
  never get it), and its tell: `omen`, `area`, `field`, `band` (where the player must stand for it
  to start) and `fits` (whether its body can ever use it). `special-attack` starts the next power of
  its rotation (`start-next-power`, see `src/omens.lisp`); while `boss-power` names one, the attack
  readers and `release-attack` answer for it (`start-power-attack` puts an ability-user back on its
  first ability, or the kind's last one answered for the power: a Crone's volley after her nova
  showed the nova's gather). Haste and enrage speed its attacks by running `attack-step` on a
  scaled `dt` (`attack-speed`), but never an announced move's wind-up, and its walk through methods
  on `walk-speed` and `chase-speed`.

  | Power | What | Omen, band | Denied to |
  | --- | --- | --- | --- |
  | `:fire-volley` | 5 cinders fanned over 0.6 rad, a 0.8 s wind-up, its arc marked | Guard, far 4-14 m (`volley-band`; the High Acolyte's, Imp Overlord's and Storm Wraith's anywhere in sight) | |
  | `:skull-barrage` | 3 homing grave skulls | Guard, far 5-16 m (`barrage-band`; the Archnecromancer's anywhere in sight) | |
  | `:grave-circle` | a ground circle under the player in its kind's look (`boss-circle`, as `boss-volley`), pending 2.5 s after the release | Move | necromancer |
  | `:leap` | the ogre's (`try-leap`, `leaper`), its landing ringed; only a leaper's (the Black Knight's), so the Rift Lord's is left out of its rotation | Move, far 4-12 m | flyers, casters, ogre, imp |
  | `:shockwave` | a 1.05 s crouch, then `quake` round itself out to `*boss-quake-radius*`, ringed, whole within `*boss-quake-full*` of it (12 to 20) | Move, near | flyers |
  | `:tornado` | the wraith's cast, sign and tornado; one up at a time (a standing field) | Move | gale wraith, rooted |
  | `:summon` | 2 of its kind at normal size (3 enraged; the Archnecromancer's skeletons, `minion-class`), `summoned`, never more than `*boss-max-minions*` (3) alive (`max-minions`; the Archnecromancer's `*archnecro-max-dead*`, 5) (`live-minions`: those of its `minion-class` it summoned, for the Archnecromancer every skeleton it stood up, raised too; everything it summoned or raised dies with it), each slain while it lives dropping a mana shard, `*minion-shards*` (4) a fight (`creature-died :before`): a `summon-sigil` draws itself in on the floor at each spot through the 1.1 s cast (`begin-summon`, `summon-spots`), and at the release flame bursts up from each (an `aurora` in `*sigil-flame-colors*`) and a minion rises out of it; a broken cast takes its sigils with it | Strike | |
  | `:blink` | a ranged kind 9 m off a close player, a melee kind behind a far one: chosen as it starts (`power-point`), marked by a `blink-sign`, checked again at the release; the Imp Overlord's at any range (`blink-band`) | none, near or far by kind | riftwalker, rooted |
  | `:warded` (passive) | its front turns spells back (`shield-views`) | | knight, rooted |
  | `:haste` (passive) | walk and attacks (not announced wind-ups) × `*haste-speed*` | | |

  A ground circle (`:grave-circle`) is laid in its kind's look (`boss-circle`, monster.lisp, giving the
  spell and the bar's label): the necromancer's `grave-spikes` ("Grave circle") by default, the Black
  Knight's `rune-circle` ("Rune circle": its shield's cyan runes in a ring, `tools/draw_boss_circles.py`, a
  cold blue curtain and a low hum (`rune-circle-hum`), then black iron blades bursting up, the blow knocking a raised guard down for
  `*rune-circle-guard-break*`, 1 s; with its target within `*rune-plant-reach*`, 4 m, it lays it round itself
  instead, `rune-plant`, 4 m across its radius and 1.8 s, and stands `planted` in it till the blades strike, so a
  melee player must get out of reach as from the Shockwave: `lay-boss-circle`, a generic), the Storm Wraith's `thunder-ring` ("Thunder ring": no sign, lightning
  crawling round the rim and over the floor under a yellow curtain, thicker as it winds up, then a bolt
  down onto the middle, bolts racing to the rim, shock, and the player thrown up, `*thunder-lift*`, as
  well as out) and the Mother Root's `upheaval` ("Upheaval": its roots churning under the floor, no curtain or
  lamp, the spell's `:aurora-colors` and `:circle-light` `:none`: the earth cracks in a whirlpool at the
  rim, clouds of dust (`upheaval-dust`, the ogre's dust looped, left out of saves) whirl round inside it
  and are drawn in, more, bigger and higher as it winds up, grit kicked up and the view rumbling through
  its last third; then its snare roots burst up in a burst of dust, a drain that heals it, and the blood
  torn out of each body flowing over the floor to it, `start-drink`; red, then green, were lost on its red
  carpet or out of place). Each keeps the grave
  circle's 2.5 m, 2.5 s, 14 to 22 and no shield. What each does besides is a method on its spell's name
  (spells.lisp): `circle-charge` each tick of the wind-up, `circle-struck` as it strikes and `circle-victim`
  on each body struck (by default, `harvest`'s blood); its curtain and lamp are the spell's
  `:aurora-colors` and `:circle-light`, and with no `:circle-animation` it draws no sign.
  A volley is thrown in its kind's element (`boss-volley`, a generic giving the spell and the bar's
  label, and `volley-aim-height` where it is aimed, the chest by default): cinders ("Fire volley") by
default, the Winter Crone's rime shards ("Shard volley", at the shins), the Rift Lord's rifts ("Rift volley", a spell
  drawn for each, `cast-fan` taking a function), the Arc
  Hierophant's and the Storm Wraith's `arc-spark`s (votary.lisp), and the Ogre Warlord's boulders
  ("Boulder volley", `release-volley`, a generic over `cast-fan`: three lobbed, warlord.lisp). The kits, and each phase two, written in
  the kind's file:

  | Boss | Signature | Second, one of | Phase two |
  | --- | --- | --- | --- |
  | Imp Overlord | `:summon` (its pack) | fire volley (at any range in sight), blink (behind the player at any range) | `:haste` |
  | Ogre Warlord | its own leap, its landing ringed: its quake the boss's (`leap-quake-damage` 15 to 27, whole within 2 m, out to 4.5 m), aimed again at take-off half the player's velocity over the flight ahead (`leap-lead`), and a leap that lands with them 4 to 12 m off bounds once at once, no window between (`bounding`); it turns at 2.4 rad/s, starts no slam it can't turn onto (`attack-step :around`), and a target kept 5 s at its back within 2.5 m makes it wheel round at 6 rad/s for 1.5 s (`warlord-mixin`, `rear-time`, `wheel`); its ground pound (Move): a target within 7.5 m its slam can't reach while it stands for 2.5 s (a corner pocket behind a pillar), every 8 s at most, and it drives its maul into the floor, a quake through walls out to 8 m, 12 to 20 whole within 6.5 m (`count-pound`, `pound-time`); with no path to its target it walks to the cell its body fits nearest them (`approach-pocket`), and its leap looks 4 m round them for one (`leap-search`) | boulder volley (`:fire-volley` as three slabs lobbed 2.8 m apart ahead of the player (half their velocity over the flight), flying 0.75 to 1.7 s, 12 to 18 over 1.3 m and a throw, far 4 to 22 m; a shield takes them, Absorb can't: warlord.lisp), summon | `:quake-line`: rings 1.8 m across every 2.2 m from it through where the player stood, 3 m on (Move), then quakes one by one 0.12 s apart (ogre.lisp) |
  | Black Knight | its own shield and charge (no Leap: `knight-boss` is `(boss knight)`), and its turning blow (Move): a target kept at its back within 2.5 m for 1.2 s makes it wheel round (6 rad/s) and strike all round it, 14 to 20 and thrown 9 m/s, cooldown 7 s (`rear-crowd`, `turning-strike`); in its own lair, `arena-lists`, the chargers' pit with no grooves | shockwave, rune circle | `:cast-shield` (passive): its shield covers nothing, and it is hasted (`hasted-p`); thrown down as it enrages (`boss-enraged`). Its charge is relentless from then on (`relentless-p`; its bar reads "Relentless charge", `tell-label`, omens.lisp): always taken at a target 3.5 to 10 m off, every 4 s, a run that misses (runs out, held up, an edge, a wall) wheels round and runs once more (`charge-missed`, `charge-again`), and a wall doesn't stun it |
  | High Acolyte | its own firestorm, burning on alone once lit while it fights on, and its backdraft (Move): a target within 3.2 m of it, on any side, for 1.5 s, and a fire nova 3.5 m round it, 10 to 15 and a shove, cooldown 8 s (`count-crowding`, acolyte.lisp); its ash step (Move) at a target kept off for 5 s (past 4.5 m, the count starting again only within 3.2): it comes up 1.2 m from them, the backdraft's 3.5 m ring round the spot, and bursts it 0.6 s later in the same move, cooldown 12 s; its fire beam (Move), kindled by damage it takes (a spell's point 2, a blow's 0.5), held up to 3 s; it turns at 2.6 | fire volley (at any range in sight), blink | `:ring-of-fire`: a 5 m ring round the player (Move), then a wall of tall flames there 7 s, burning whoever crosses or stands in it (acolyte.lisp) |
  | Harpy Queen | three dives before each power (`holds-powers-p`, `chain-count`), each announced; a hit in a dive (the spear's counter too) breaks it off and she pulls up, never downed but by a break, when she falls and lies there through it (`dive-broken`); she hovers level with a target standing above her floor within `*queen-ledge-reach*` (12 m, `hover-floor`), so a ledge is no refuge; her **dive flurry** (Move, her own move, `queen-mixin`): with its target 2.5 to 6 m off in sight, every `*flurry-cooldown*` (15 s, from 6 s in), one announced hang (`*flurry-windup*`, 1 s) then three dives back to back (four enraged), `*flurry-hang*` (0.3 s) between, each that strikes veering off up to `*flurry-veer*` (4 m) to whichever side is clear, so the next comes from another angle (`dive-struck`, `chain-dive`); a hit that breaks off one of its dives ends it | tornado, skull barrage | `:downdraft`: a 3 m ring under the player (Move), then 8 to 12 and held low 7 s, slowed 45%, no run and no jump (the player's `pinned`) (flyer.lisp) |
  | Archnecromancer | its own raise, a 1 s channel (`*boss-raise-frame-times*`, half its kind's), two corpses at once in phase two (`raise-count`), in its own crypt (`arena-crypt`, 5 × 5 cells: five biers 0.4 m high, each a zone `bier`, `biers`; sarcophagi and a middle pillar for cover) from `*bier-corpses*` (2) corpses laid by each bier (`dress-arena`, `lay-bier-corpses`, after the nav grid), warded while any it raised stands, green motes from each to it (`boss-warded-p`); and its **exhume** (Move): while fewer than `*exhume-corpse-cap*` (5) corpses lie within 20 m of it, every 16 s, three graves ringed round the player through a 1.2 s wind-up (one under them, two 3 m to the sides; four in phase two, one behind them; `exhume-spots`, a `(:points radius)` mark), then bone spikes burst up out of each (`exhume-grave`, 10 to 16, no shield) holding the player 1 s (their `snare`, its `:root` the boss) and leaving a corpse in each grave for its raise (`lay-corpse`, summoned); and its **grave-walk** (Strike): a target within `*grave-walk-reach*` (4 m) for `*grave-walk-crowd*` (2.5 s; `crowding`, falling as fast out of it), every 9 s at most, it sinks into the floor through a 1 s wind-up (1.5 s the first time) while its grave circle draws itself in round it (a `walk-circle`, the spell `grave-walk-circle`: its age follows the wind-up, `move-progress`), and at the release the circle strikes (14 to 22, no shield) as it comes up on the bier furthest from them, at least `*grave-walk-min*` (7 m) off (`furthest-bier`, `grave-walk`, rising out of the floor there); a flinch in the wind-up keeps it there and the circle draws itself out over `*walk-circle-fade*` (0.4 s) | summon (skeletons; its only second power) | `:bone-prison`: a ring `*prison-radius*` (2.4 m) under a player 5 to 14 m off in sight (Move, `*prison-mark-height*` tall), then `*prison-bars*` (20) `bone-bar`s burst up on it (`close-prison`, `bar-spots`: on the ring or, where a pillar or sarcophagus stands, just in or out of it, `*bar-radii*`), too close to pass (bodies are upright boxes: `*bar-body*` 0.3), one on the ring hurt 8 to 12 and thrown in; each bar `*bar-health*` (12) and undead, so its skulls and circles pass them; they stand `*prison-time*` (7 s) or till its death, one broken opens a way out (a rooted, summoned creature with no summoner, its `warden` the boss, so no minion shard or gold; its death strip played backwards assembles it, `data/sprites/bone-bar`, from `art/prompts/bone-bar.txt`); and its own **corpse burst** (Move, enraged only, every `*corpse-burst-cooldown*` 10 s): up to 3 corpses within 7 m of the player, the nearest within 4 (`corpses-round`), fill with its green light through a 1.5 s wind-up, motes streaming into each from all round at the height of the eye (`update-corpse-burst`, `draw-mote`: a spark thrown to arrive under the sparks' gravity and drag), so it shows looking straight ahead, a 1.8 m ring round each; then each bursts (the spell `corpse-burst`, 14 to 20 and knockback 7 within 2.5 m; `burst-corpses-now`); a corpse pulped or raised meanwhile doesn't (necromancer.lisp) |
  | Storm Wraith | its own tempest and gale front (Move: the gust throws the player anywhere but in a block's lee, wraith.lisp), its slip aside from long shots, and in phase two its catch and return (Guard), its tornadoes at `*storm-vortex-speed*` (2.6 m/s, a walk's no escape) climbing ledges to `*storm-vortex-climb*` (2.3 m, so its lair's 1.8 m gallery is no refuge; `caster-vortex-speed`, `caster-vortex-climb`, vortex.lisp) | fire volley (sparks, at any range in sight, point blank too), thunder ring | `:twin-tempest` (passive): each tempest raises two tornadoes, one 5 m to the player's side (`aim-twin`, `twin-point`, `max-tornadoes`; aslant, behind or 3.5 m off where a wall is in the way), cast as `twin-tempest`, whose vortex cuts the player off 5 m off rather than chase them: ahead of them while they move faster than `*escape-speed*`, else across from the other, never within 60° of it, holding its bearing while the other holds the player (`flank-point`, `escape-bearing`, `*flanking-spells*`, vortex.lisp): both chasing, they ran together in two seconds; square to the player's side, it left the way out open (wraith.lisp) |
  | Rift Lord | its own rifts, a rift sign at each end of a pull, swap or push through its wind-up (`rift-end`); a rift never puts a body where it touches a solid, has no floor, or across the arena's walls (`free-spot`, `rift-spot-ok-p`); and its **Rift flurry** (Strike, within 12 m, so also its answer to a player who keeps off; cooldown 9 s): the rift held up 0.8 s with a rift sign behind the player, then two blinks round them (behind, a side), each stab 0.2 s after, the next sign showing ahead; enraged three (the other side too), 0.5 s apart rather than 0.6 (`begin-flurry`, `run-flurry`, `flurry-sign`) | summon, rift volley (`:fire-volley` as five rifts, each a pull, swap or push drawn as it leaves) | `:minion-swap` (Strike, the player within 5 m): it trades places with a minion, or with none calls them (riftwalker.lisp) |
  | Winter Crone | `:icicles` (Move): her rime creeps over the spot under the player and a ring stands round it through a 1.8 s wind-up, then a cluster of ice spires erupts, 14 to 20 and a throw out of it with no shield, and stands 12 s, a wall that hurts what touches it and can be broken (hag.lisp); and her own nova, shards and blizzard | fire volley (shards), blink | `:hoarfrost` (passive): rime over the arena, 3 × 3 patches, one laid again every 0.6 s, so fire melts it only for a while; and her cold builds the player's **chill**, which slows them and full freezes them solid 1.5 s (`add-chill`, player.lisp; the sources in hag.lisp); and her **effigies** (below "The rime hag"): a whiteout, then she and three pale copies of her round the player. From the start she also raises a **squall** round a player who keeps off |
  | Arc Hierophant | its own beam, live floor and recoil, the recoil blinking it 6 to 9 m off within its arena every `*boss-recoil-cooldown*` (8 s) at most; it turns at 3 rad/s, 0.9 holding the beam | fire volley (arcs), shockwave | `:stone-conduit` (passive): a beam stopped by a pillar strikes everyone within `*stone-reach*` (2.5 m) of its sides, any side, wet or dry, and electrifies the floor at its foot (`stone-strike`, `beam-foot`, `floor-strike-at`) (votary.lisp) |
  | Mother Root | its root snake, which lays its roots (none spread on their own); its snare, burrow (only at a target 6 m off or more) and Bloom | shockwave, upheaval | `:overgrowth` (passive): Glut for good (its snake 1.5 times as fast), a second snake coming at the player from the side, its burrowing roots three abreast 3.4 m apart (`side-burrows`) (bloodroot.lisp) |

  A power's ground marks are `power-mark`'s too (omens.lisp): `(:point radius)`, a ring at its
  `power-point`; `(:line radius step)`, rings from its `power-from` to its `power-point`; `(:points radius)`, a ring at
  each of its `mark-points` (the Archnecromancer's graves); `:rifts`, rift
  signs. One that goes on after its release runs in `power-tick` (`power-run`, `power-step`).

  Its traits (its template's `:boss :traits`): casters are the acolyte, necromancer, wraith, rime
  hag, arc votary and bloodroot; flyers the harpy and wraith; rooted the bloodroot. It sleeps
  (`dormant-p`, creature.lisp: it neither thinks nor takes harm, a hit only flashes) until the
  player is `*arena-trigger-depth*` inside the arena's doorway. Then `seal-arena` drops the gate
  (a `gate-sprite`, an ornate iron portcullis, that `add-arena-gate` makes in `setup-scene`: a
  `billboard` lit like the monsters but turned for good to face into the arena, its own tick
  replacing the billboard's, standing in the middle of the doorway's wall and hidden up in it while
  open; its gaps are see-through, and its solid, `gate-box`, is added to `*solids*` and indexed
  again) and the boss hunts for good. `*arena*` (an `arena`:
  its map-block, doorway, boss, gate, and its fight's tally, `arena-fight`) is noted by `place-block`
  for a block tagged `arena`. Enraged (`enrage`, between moves: the tick waits for a move to end): it
  turns (`src/turn.lisp`: 2.5 s unhurtable, the room turning, its phase-two power first), the
  third power, moves × `*boss-enrage-speed*`, its own attacks' pauses ×
  `*boss-enrage-pause*`, cooldowns × `*boss-enrage-cooldown*`; never a shorter window or gap, nor while it is broken
  (`src/stagger.lisp`). Its summons die with it, nothing hurts the player once it
  is dead (`run-won-p`, asked by `hurt-player`), and `*victory-delay*` after its death animation
  `win-run` puts up the victory screen; on any other level (the test level) the gate goes up
  again instead and the boss stays dead (`stays-dead-p`), so a reset brings another. Only a
  generated level's dead boss makes the player unhurtable. `reset-run` raises the gate and puts it back to sleep
  (`unseal-arena`, `reset-boss`), its room turned back (`unturn-room`). A save keeps its powers, name, sleep,
  enrage and cooldowns, its grammar's state, its stagger meter and its turn (`saved-slots`) and the seal,
  the fight's tally and what the room turned into (`:arena`). The boss bar across the top of
  the HUD (hud.lisp) shows its name and title, health with a mark at half, its stagger meter in a thin gold bar
  under it (`boss-stagger-bar`, `stagger-fraction`; pale and flickering, counting down, while it is
  broken), its powers as a row (`boss-row`:
  in the rotation's order, the next in gold with its band, "Fire volley (far)", left as it was through
  a wind-up) and under it the announced move winding up, "Frost nova: Move", over a bar filling
  to its release (`boss-cast`, `boss-cast-bar`, `update-boss-row`, re-uploaded only when what it says
  changes), from the seal until it dies, and before it while the player stands within
  `*boss-foretell-reach*` outside the doorway (`foretold-p`); an elite the player aims at takes its
  place meanwhile (see `src/elite.lisp`).
  `tools/hd status` shows the arena and boss. The debug level has an arena of its own down a
  corridor south of the hall (see `src/level.lisp`). `(start-boss-fight)` (the main menu's Boss fight in a
  debug version) starts a run on its last level with the player outside the arena's doorway and every
  other monster taken out of the level; it has no save (its monsters wouldn't match the rebuild),
  so test saves on `(progn (start-game) (setf *run-depth* (run-length)))`. To enrage it,
  `(game (hurt (arena-boss *arena*) 255))`.
- `src/omens.lisp` (after boss.lisp): a boss fight's grammar. An **announced move** is a boss power,
  or one of its kind's own its template's `:tells` names (`define-monster`; each entry `(MOVE LABEL
  OMEN &key AREA FIELD)`, read by `move-tell`, which falls back to the power of that name): the imp's
  pounce, the ogre's leap, the knight's shield charge and the Black Knight's turning blow, the harpy's dive and the Harpy Queen's dive flurry, the acolyte's firestorm and the High Acolyte's backdraft, ash step and fire beam, the
  necromancer's raise, grave circle (`:nova`) and the Archnecromancer's exhume and grave-walk, the wraith's tempest and the Storm Wraith's gale front and catch and return, the riftwalker's pull, swap,
  push and call and the Rift Lord's flurry, the rime hag's frost nova and blizzard, the votary's beam and static
  recoil, the bloodroot's Bloom and burrow. Plain attacks (claw, slam, mace, stab, cinder, skull,
  gust, shard) aren't. Its **omen** (`*omen-colors*`) says what to do as it winds up: **Move**
  (crimson: get off where it lands), **Guard** (blue: shield, sidestep or Absorb what comes through
  the air) or **Strike** (green: it can be interrupted while it works, by the ordinary pain rolls: a
  bash, sweep or earthshake 51%, a full maul blow or overcharge 61%, a spear thrust 36%, a Fire Bolt
  11%, a sword blow 1%); NIL for none (Blink, the blizzard). Only a Strike's wind-up can be broken
  so: a Move's or Guard's holds through pain (`holds-through-pain-p`, creature.lisp's `hurt`), and only
  a killing blow or a break (`src/stagger.lisp`) ends it. Interrupting a Move let the spear stunlock the
  Harpy Queen as she rose to a ledge.
  - **Latched, not polled**: `start-attack` and `begin-recoil` call `note-move-start` (the name from
    `starting-move`: a running power, a leap or pounce, a dive, an ability), and the release calls
    `note-move-release` (the boss's `release-attack`, `launch-leap`, `aim-dive`, `launch-charge`,
    `discharge-static`); `follow-move`, in the boss's tick, ends it once `move-in-progress-p` is
    false (attacking, or a leap's flight, or a recoil's beat). A move is the saved `move`.
  - **Pace**: until its release its wind-up runs at `boss-step-rate`, nominal (`move-windup`) ÷
    `move-seconds` (at least `*boss-min-windup*`, 0.8 s, × `*first-use-slowdown*`, 1.5, the first
    time, `seen-powers`), whatever Haste and enrage do. The signs drawn through a cast (summon,
    gale, firestorm, rift) age at `cast-pace`, so they finish as it releases. The votary's recoil
    beat is `recoil-beat`, the boss's 0.8 s.
  - **Window**: a released move leaves it `spent` for `move-window` (`*boss-min-window*` 0.9 s, or `*boss-window-scale*` (0.75) of its wind-up or a
    power's pause, the longer): `special-attack` stands it, `holds-back-p` keeps it from striking, its
    `turn-speed` is `*boss-spent-turn*`, its rim dims. Then a power waits
    `*boss-power-gap*` (1.5 s) more, `*first-use-gap*` (3 s) after any first use. A broken move leaves
    no window. The kind's own moves wait only for the window: the powers are asked first and would
    leave them no turn.
  - **Rotation**: its active powers that `fits` its body, in the order they were drawn
    (`rotation-nth`, no list kept), `rotation-index` advancing as one starts; one ready but out of
    its band or unusable is skipped after `*boss-rotation-patience*` (3 s, `rotation-wait`, counted
    in the tick only while nothing else holds it). Cooldowns are floors.
  - **Gate and budget**: `special-ready-p` (creature.lisp; asked by `ready-p`, `try-leap`) holds a
    boss in its window, a move outside its budget (`budget-allows-p`: one area strike pending,
    `area-left`, set at the release from the tell's `:area`; one standing field, `standing-field-p`:
    its own vortex, a burning storm, a blizzard, a held beam), and a boss's minions while it winds up
    (`holds-minions-p`; not their dive, burrow or beam). The votary's beam asks the budget (and stands
    while a tornado is up), its recoil bursts only outside a wind-up and window (`recoil-allowed-p`).
    The Rift Lord has no blink on hit, no projectile evade, no idle blink in a window.
  - **Look**: through a wind-up `light-omen` turns the rim (2 texels wide, `rim-width`) and lamp to
    the omen's colour, from `*omen-rim*` 0.6 to 1.0, the lamp `*omen-lamp-boost*` brighter by the
    release; the omen's cue (`*omen-cues*`: `boss-gather-move`, `-guard`, `-strike`) plays at it,
    cut if the move breaks. **Marks** (`update-boss-mark`, made from saved state each tick, so none is
    saved): a low `aurora` ring at `*boss-quake-radius*` round a shockwave, one at `leap-to` through a
    leap, an arc over a volley's aim (`*volley-mark-arc*`), a `blink-sign` (the rift sign, left out of
    `level-effects`) where a Blink arrives. `preload-boss-marks` stages them.
  - `tools/boss_grammar.sh OUT [KIND...]` checks it in the running game, faster than real time
    (`tools/boss_grammar.lisp`, 100 ticks of `update` a `(game ...)`): every allowed power of each
    kind alone and in pairs, and enraged with three, the player unkillable and moved between 3, 7 and
    11 m; a line a trial with each move's count, `:plain` attacks, and its faults (a wind-up off its
    pace, a window under 0.9 s, a move started in a window). About 2.5 s a trial.
- `src/stagger.lisp` (after omens.lisp): the stagger meter, the opening the player earns against a
  boss, whose pain chance is 1%. The right answers fill it (`add-stagger`, a generic in creature.lisp
  that only a boss answers, through `hurt`'s `:stagger` and a few hooks): each blow its template's
  (weapons.lisp: a blow's `:stagger`, `:windup-stagger` for one landing in a wind-up, `blow-stagger-on`,
  a charged blow's `:full-stagger`, a thrust's `:counter-stagger` and `:brace-stagger`): the sword 4,
  the spear's thrust 6, its counter 35, set against the Black Knight's charge 50, the maul 10 to 30 by
  charge, the earthshake 15, the bash and the sweep 3, or 30 in a wind-up and not poised; a full
  overcharge's damage (`*overcharge-stagger*`, 30), Absorb swallowing one of its projectiles
  (`*absorb-stagger*`, 8, `note-absorbed :after`), a crash hard enough to hurt (`*crash-stagger*`, 25,
  creature.lisp's `hit-surface`), the Black Knight's own charge into a wall (`*charge-crash-stagger*`,
  50) and the Mother Root's roots burnt or torn (`*root-stagger*`, 1 a cell, at most 25 a time,
  `touch-roots`). Plain spells give none. Everything is doubled while it stands `spent`
  (`*spent-stagger-scale*`). It drains at `*stagger-drain*` (15 a second) once `*stagger-hold*` (3 s)
  passes with none. At `break-threshold` (`*boss-break-threshold*` 100, × `*break-threshold-growth*`
  1.3 at each break) it breaks (`break-boss`, from `update-stagger` in the tick, waiting out a freeze
  and a leap or dive in the air, `boss-aloft-p`): its `reel` for `*boss-break-time*` (2.5 s: no
  thinking, the flinch's stagger frame, `shielded-p` and `ward-up-p` false), its move broken off with
  no window, damage taken × `*boss-break-damage-scale*` (1.5, `damage-scale`, read by `hurt` and
  `burn`), its rim guttering, `boss-break` at it, dust and a camera kick. For `*break-guard-time*`
  (2 s) after, nothing fills it and nothing freezes it (`holds-off-freeze-p`, skins.lisp's `freeze`).
  The reels that were there stay as they were (the maul's guard break, the charge's crash and brace).
  `tools/hd status` shows `stagger 34.0/100.0`, and `broken` or `guard` while they run. To try it:
  `(add-stagger (arena-boss *arena*) 100)`.
- `src/turn.lisp` (after stagger.lisp): phase two turns the room. As it enrages at half health the boss
  stops between moves for `*turn-time*` (2.5 s, `begin-turn`, its `turning`): it roars, can't be hurt
  (`dormant-p` is true, so it neither thinks nor takes harm, a hit only flashing it), and from then on its
  rim and lamp are phase two's crimson (`boss-glow-color`, `*phase-glow-color*`). Through it the boss **roars**: its kit's `:roar`,
`(STRIP :front)`, is a roar strip of its own, front view only (`<prefix>-roar`, "Monster sprites"): its
gathering frame for the turn's first `*roar-gather*`, then its two roaring frames in turn,
`*roar-beat-rate*` a second (`roar-frame`); `(STRIP FRAME)` would hold a frame of one of its view strips
(`:attack` its attack strip now). `kit-problems` checks the strip. It is drawn `*roar-swell*` bigger and shaking by whole art pixels
(`show-own-pose :around` and `apply-transforms :around` on `boss`, from `roar-k`); a crimson curtain (its
mark, `:turn`, `make-turn-ring`, `place-turn-ring`) closes and rises round its feet, and as the room turns
bursts out to `*turn-ring-reach*` with dust and a full camera kick (`roar-bursts`); the view rumbles at
`*roar-rumble*` through the roar, to `*turn-shake-reach*` (40 m); "Urmok is enraged" goes up
on the message line. All of it comes from `turning`, so nothing more is saved. `*turn-room-at*`
  (1.4 s) before the end the arena turns (`turn-room`), as its kit's `:room` says (`boss-room`):
  **`:channels`** (ogre, imp, acolyte): the arena's dry grooves (`*grooves*`, a blueprint's
  `groove`) fill with lava (`fill-grooves`: `add-liquid`, which returns the liquid, and lava sparks), and
  the nav grid marks those cells as under lava again (`refresh-nav-hazards`), so walkers keep out;
  **`:gutter`** (necromancer, wraith, riftwalker, harpy): its torches' lamps fall to `*gutter-floor*`
  (0.1) of their light over `*gutter-time*`, wavering by `*gutter-flicker*`, and the ambient light to
  `*gutter-ambient*` (0.35; `*ambient-scale*`, lights.lisp, which `clear-level` and `unturn-room` put
  back to 1) (`gutter-torches`, `update-gutter`), so the arena goes near black and the boss shows by its
  glow; **`:rime`** (the Winter Crone): her hoarfrost, her phase-two power, is the rime; the
  Mother Root (`overgrowth`) and the Arc Hierophant (`stone-conduit`) have no room of their own, their
  phase two being their turn. It plays `arena-turn`, a rumble, a gust and a boom, for every kind whatever its room does. Its
  phase-two power, if its rotation has it, comes next (`phase-two-first`), slow as any first use. From
  then on a power it has shown may go straight into the next it has shown (`chain-next-p`, from
  `end-move`: enraged, not a first use, the next ready, in band and usable, a `*chain-chance*` (50%) roll),
  with no window or gap after the first and the window after the second (`chained`). Its cooldowns make
  chains rare: two in 44 grammar trials (`tools/boss_grammar.sh` counts them). The arena keeps what it
  turned into (`turned`, saved as `:arena :turned`), and a load turns it again at once (`turn-room
  :instant`); `unseal-arena` turns it back (`unturn-room`: `remove-liquid`, liquids.lisp, the embers its
  lava added, the torches lit again). To try it on the debug level, `(setf *boss-override* (list "ogre"
  :summon))` (or `"necromancer"` for the gutter), Debug level, walk in, then `(game (hurt (arena-boss
  *arena*) 251))`.
- `src/entrance.lisp` (after turn.lisp): a boss's entrance and end. **Asleep, in the dark**: its arena's
  torches are out (`douse-arena`, from `add-arena-gate` and `unseal-arena`: `set-torch-lit`, lights.lisp,
  shows the torch with no flame, `torch-unlit`, its lamp off, no embers or crackle), its cast and glow
  dimmed (`sleep-shade`, `*sleep-shade*`; `*sleep-glow*`). **The wake** (`begin-wake`, from `seal-arena`,
  `*wake-time*` 3.4 s; the arena's `wake`): the torches kindling one
  after another from the door, each flaring as it catches (`*kindle-span*`, `kindle-light`,
  `torch-kindle`), the boss rising out of its sleep from `*rise-at*` with its roar strip as at its turn
  (`rise-progress`, which turn.lisp's `roar-progress` asks), its cast and glow coming up (`sleep-lift`) and
  the view rumbling, `boss-wake` as it rises, and its name and title across the view for
  `*boss-banner-time*` (`*boss-banner*`, hud.lisp's `boss-banner`); then `wake-boss`. Through it the boss
  is still `dormant` and nothing hurts the player (`boss-scene-p`, asked by `hurt-player`). A load seals
  the arena at once, lit and the boss awake (`seal-arena :instant`, after the creatures are restored).
  **The death beat** (`begin-death-beat`, from the boss's tick, while the arena is sealed): the world runs
  at `*death-slow-rate*` for `*death-slow-time*` (`*slow-motion*`, creature.lisp's `step-slow-motion`:
  only that share of the ticks run, the rest frozen as hit-stop freezes them), its glow bursts into
  sparks, embers and a curtain of its colour out to `*beat-ring-reach*`, dust, a camera kick and
  `boss-fall`, and its arena's torches flare to `*beat-flare*` and settle over `*beat-settle*`, lit again
  if its turn guttered them; nothing hurts the player through `*beat-time*`. None of it is saved. Its
  theme is music.lisp's (`boss-music`).
- `src/fight-log.lisp` (after maul.lisp): a boss fight's log. From a real seal (`start-fight-log`;
  a load's `:instant` seal restores the tally, or starts one marked resumed) to the boss's death
  (`harmed :after` on the boss) or the player's (`player-dies`), a tally on the arena, then one record
  appended to `boss-fights.txt` in the user directory: seeds, kind, powers, seconds of play
  (`run-time`), damage dealt by weapon and spell, damage taken by what dealt it, the moves announced,
  when it enraged, and when it broke (`note-fight-break`). What dealt it is `*damage-source*` (creature.lisp): a blow (`swing-hit`'s swing,
  `bash-strike`'s second blow, `*blow-labels*`), an enchantment (`(:enchant spell)`), a spell (bound by
  `apply-effect :around`), a status (its `origin`, saved), a storm's or vortex's burn, "Impact";
  else the actor (`actor-label`), or the boss's announced move for what it deals. In development the
  user directory is shared: test with `XDG_DATA_HOME`.
- `src/augury.lisp` (after bloodroot.lisp): augury shrines, an evil cult's shrines whose stained
  glass foretells the run's boss, partly and with a lie. Each shows five windows: two bosses in
  lancets, the true one and a false one, and three second powers in small windows (the power a kit's
  `:second` draws for a run; a kind's own abilities show on its ordinary monsters, and its phase two
  follows from them): the true boss's, the false boss's and a decoy (two when they share one), in an
  order of the shrine's own. **What they show is the run's** (`run-augury`): the boss `make-boss` will
  make (`planned-boss`, boss.lisp, so `*boss-override*` is foretold too), a false kind drawn evenly from
  the rest of `*boss-kinds*` with a second drawn from its kit as a run draws one, and decoys drawn from
  the second powers of every kit (`augury-powers`) that both kinds are allowed (`power-allowed-p`), all
  from the run's seed (`#xA06`), so every shrine of a run shows the same five, each in its own order
  (`augury-order-random`: two shrines with different lies would give the truth away). The draw is
  symmetric: swap which kind is true and the same windows are as likely, so a player who knows the kits
  narrows the boss to two, each with its second power, and no more. (Never showing a false power the
  true kind is denied would leak: a power one kind is denied could then only be the other's true one.)
  Off a run (the gallery, `check-kit`) the boss and lies come from `*block-random*`, once a build
  (`*augury*`). The windows are drawn in a blueprint with two slot designs, `augury-kind` (a lancet,
  1 × 2.5) and `augury-power` (1 × 1.5), and `place-block` gives each slot its design (`augury-designs`,
  noting the shrine in `*augury-shrines*`; `clear-level` forgets both). Designs are `augury-<kind>` and
  `augury-<power>` (`augury-design`). **Where**: `*run-levels*`' `:augury-chance` (0.6 on levels 1 and 2,
  none on the last and the settlement's own `NIL`), rolled from the run seed for each such level, at
  least one a run (`run-augury-depths`; `*augury-everywhere*` for all); `build-generated-level` adds
  `:augury T` to a picked level's entry, so a save (`:level`) builds it again and saves from before keep
  loading. `generate-level` places it as a set piece (see "Set pieces" under "Generated levels") from
  55% of the level's rooms on and at least 5 blocks in, trying `*augury-blocks*` (`augury-nave`, a dead
  end, `augury-sanctum`, `augury-gallery`, tagged only `augury`) in a shuffled order, and `level-needs-rebuilding-p` tries the
  next seed when a level that must have one has none the player can walk into (`augury-reached-p`: its
  floor pickup spots). No new saved state: the windows come from the run seed and broken ones are kept
  by index (`:panes`). `tools/hd status` names the shrines and the augury; `tools/levelcheck` reports the
  augury, the shrines' windows and the boss built, and `--strict` fails a mismatch ("augury mismatch").
  Over run seeds 1 to 30, 40 shrines (20 runs with one, 10 with two; 18 galleries, 12 naves, 10
  sanctums), every one placed on the first seed, and every last level's boss the one foretold; over
  runs 31 to 130 at depths 1 and 2, 92 more, none needing another seed. A sanctum in view costs about
  6 ms of GPU a frame in the crowded kit gallery (its 4 torches, 2 pits and windows' lamps among 22
  sent), the chapel's facade 3.4 ms there. The boss plan's slice 6 (a tablet at the arena, town
  rumours) should read `planned-boss` and `run-augury` rather than draw its own.
- `src/pantheon.lisp` (after augury.lisp): the gods' rooms, an altar to each of the dungeon's gods in
  a room of its own (the "Hexmaw: pantheon" design document; for now they only stand there, nothing to
  press). Each god in `*pantheon-blocks*` has its rooms, blocks tagged `pantheon`, a set piece
  (generate.lisp's `*set-piece-tags*`). **Every god stands on a run's first level** (`*pantheon-depth*`),
  in an order shuffled by the run's seed on a random state of its own (`#xA17A2`), and
  `level-needs-rebuilding-p` tries the next seed when one of them is missing (`pantheon-missing`). Each
  later level but the settlement's rolls `*pantheon-chance*` (0.4), and each that comes up takes the next
  god of a second shuffle, so no god stands twice on the levels after the first. `pantheon-pieces` hands
  the level's gods to `generate-level` as set pieces spread from 10% to 80% of its rooms
  (`*pantheon-from*`), 4 blocks in at least. The tame three also stand in the town, off their factions'
  quarters (`*town-shrines*`, see "The settlement"). `*pantheon-everywhere*` gives every later level one
  and `*pantheon-override*` (a god's name) picks it, for testing. Over run seeds 1 to 30 every first level
  had all seven on its first seed (16 to 20 rooms, 25 to 44 blocks), 20 of the 60 later levels that aren't
  the settlement's had one, and every settlement its three (`tools/levelcheck --json`'s `gods`). A
  god's room is built round three new pictures (see "The pantheon's art" under "Monster
  sprites"): a carved altar front, a 0.7 m strip of four 0.5 m panels on a 0.4 m dais as the cult's
  altar is (`altar-<god>`, a surface); an idol or censer, a prop (`*prop-kinds*`); and a colossal
  statue of the god, a flat sprite hung against the back of an apse as the reliefs are (`banner
  statue-<god> Y`: a `statue-` name in `*tapestries*` is its own sprite, and the string course breaks
  behind it, `tall-hanging-p`). **The Cinder Sun's sanctum** (`pantheon-cinder-sun`, 3 × 4 cells, two
  storeys): a nave ending in a half-octagon apse, the god's statue (a hooded penitent holding up a
  censer under a sun of cinders, its wrists chained to its base, 6.5 m) on a 1.5 m plinth, the altar
  on a dais before it with two bronze censers at the statue's feet (its light), a trench of lava wall
  to wall across the nave with a bridge, two full-height pillars with carved bases and capitals, orange
  cressets above the string course, the Temple's banners. **The Chained King's vigil hall**
  (`pantheon-chained-king`, 3 × 4 cells, two storeys): steps rise to a 1.25 m throne platform where the
  god's statue sits (the horned king on a throne of skulls, sword point down, his wrists chained to it,
  the refused crown of fangs at his feet, 6 m), two of the Wardens' iron vigil lanterns beside him (a
  `lantern` prop, its cold flame his light), false doors (`relief-door`) either side of the platform,
  the altar of vigil (a crown of horns chained shut) at the foot of the steps, two of the Wardens'
  lancets in each side wall lit from a sealed gallery, their banner between, an unreached high walk
  behind a parapet over each gallery and blue cressets. **The shrine of the Brazier, the Star and the
  Bolt** (`pantheon-elements`, 3 × 3 cells, two storeys), the town's three tame gods worshipped as three
  in one: an octagon with doorways on its south, west and east faces, their one statue on the north
  face (the three carved from one block of bare limestone, the Star raising her frost star over the
  Brazier's flame and the Bolt's bolt) with each god's light at its feet (a brazier, glowing ice
  crystals, violet crystals), their shared altar in the middle carved round with flame, star and bolt
  in bare stone (`altar-elements`, a 1.5 m texture of three panels), and the gods' own banners on the
  45° walls (`banner god-flame`, `god-bolt`, `god-triad`: a `god-` name in `*tapestries*` is its own
  sprite, as a statue's is), cressets over the doorways. **The Halved Coin's counting-house**
  (`pantheon-coin`, 3 × 4 cells, two storeys), the Free Company's god of bargains: its statue cast in
  bronze, halved down its middle, merchant and mercenary, holding out a coin cut in two, on a plinth
  between two brass lamp stands (a `lamp-stand` prop, its light) in a half-octagon of 45° walls, the
  porphyry altar carved with the halved shield over the halved coin (`altar-coin`), a sunken square
  floored with a worn mosaic of the coin (surface `coin`, `floor-coin`, the medallion's recipe) in a
  ring of mosaic and four carved pillars, the Company's goods stacked in the corners and its banners on
  the side walls, a torch each side lighting the altar's front. A 45° wall runs into the square wall
  it meets, its last pair against it (`#//`), or a square notch of wall is left at its end. **The Black
  Sun's offering pit** (`pantheon-black-sun`, 3 × 4 cells, two storeys, `ceiling 5`, so 10 m): the way in
  is a gallery a storey up, all three doorways on it, behind a parapet over a pit 5 m deep with a stair
  down each side wall; the god's statue (the black sun over the Maw's jaws, captives led to them) rises
  7 m from the pit floor on the north wall, between two fire bowls; the cult's own altar (`cult-altar`)
  on a dais in the pit between two offering stands, obsidian suns ringed by crimson candles (`sun-stand`,
  its light), skulls and bones round it, and the cult's tapestries of the offering and the schism
  (`tall-offering`, `tall-schism`, which the high quarter's tall walls roll too) facing each other over
  the pit. **The Wyrm's descent** (`pantheon-wyrm`, 3 × 4 cells, two storeys, 10 m): the south doorway
  opens a storey up onto the head of a grand stair 4 m wide running down the middle of the hall with
  open space either side, into a hall flooded a hand deep (`shallow`) to the walls; at the bottom the
  god's statue, the Wyrm coiled on itself with pilgrims walking down a helix stair round its coils, the
  slate altar carved with serpents coiled round eyes (`altar-wyrm`, unpainted) between two bronze
  serpent braziers burning venom green (`serpent-brazier`, its light), orange fire bowls above, doorways
  west and east at the bottom, so the room joins two storeys; the cult's tapestries of the pilgrim whose
  shadow is winged and of those who stopped on the way down (`tall-shadow`, `tall-tarry`, in the high
  quarter's pool too), and each aisle ending under the landing at the Wyrm's eye (`relief-eye`). **The
  Crown of Fangs' hall** (`pantheon-crown`, 3 × 4 cells, two storeys): the god's statue, the crowned one
  who was not stopped (a champion of black basalt, a faceless helm under the crown of fangs, red cracks
  through it), the basalt altar carved with the crown over the Maw (`altar-crown`) between two iron
  stands holding up crowns of fangs with fire in them (`crown-stand`, its light), and down the side
  walls the seven powers a crown may carry, the augury shrines' power windows (`glass
  augury-fire-volley 1.5` and the rest) lit from sealed galleries behind: four west, three east, whose
  fourth bay is its doorway, an unreached walk over each gallery. To walk
  one: `(show-block
  "pantheon-cinder-sun")` (kit.lisp; `(show-block "crypt" :maw)` places it in a theme, `(show-block "gallery" :maw T)` leaves its doorways open, its window spots shut) builds a block alone as the level, on the 4 m grid as a generated
  level places it (so a floor picture on a cell's middle shows whole), its doorways sealed, the player
  at its south doorway.
- `src/settlement.lisp`: the settlement, a level of its own once a run (see "The settlement"
  below): the `settlement` class (`*settlement*`, defined in run.lisp, NIL on any other level),
  `*factions*`, `*conditions*`, prices (`price`, `*base-prices*`) and reputation
  (`faction-reputation`, `adjust-reputation`).
- `src/townsfolk.lisp`: the townsfolk, the E key (`interact-target`, `interact`), the watch's
  crimes (`report-crime`), sacking (`sack-town`) and the `settlement-director`. See "The settlement".
- `src/dialogue.lisp`: talking to the townsfolk (`dialogue-panel`, `*game-state*` `:talk`) and
  what they offer: the shop, the priest, the trainer, fines and bribes, and the quest. See "The settlement".
- `src/encounters.lisp`: meetings with the factions' people on the levels before the town (a captive,
  a camp, a courier's letter, a cache, a skirmish). See "Encounters before the town" under "The settlement".
- `src/magic.lisp`: what the forge's effects do, and statuses. An effect with a duration leaves a
  `status` on an actor (the `afflicted` mixin, creature.lisp, on creatures and the player; `afflict`):
  damage or health a second (`:damage`, `:heal`, dealt every `*status-tick*` through `burn` or
  `hurt-player ... :shove NIL`, `status-blow`), a `:slow` (percent, `slow-factor` in `walking-speed`
  and the player's walk, at most down to `*slowest*`), a `:ward` (points `hurt-player` takes off a
  blow after the shield, `absorb-ward`). One of each kind; a second keeps the stronger and the longer.
  `update-statuses` runs in each actor's tick and allocates nothing. A creature takes on its
  status's element colour (`status-tint`, `*element-tints*`). Elements: frost also chills
  (`*frost-chill*`), shock adds `*shock-pain-bonus*`; a template's `:resists` takes a share of an element off
  its kind (acolyte fire, skeleton frost, gale wraith shock: half; the rime hag's frost and the arc votary's
  shock: three quarters; the bloodroot's drain, treated as an element, half and its frost a quarter), and a
  negative share adds to it (the rime hag and the bloodroot take half again of fire); a kind may answer
  `element-resistance` itself, which the forge doesn't list (the Crone's icicles); the forge says who
  takes less and who more (`resisters`). Drain heals its caster `drain-share` of what its target lost
  (`*drain-share*`, all of it for a bloodroot; `heal-caster`): a creature's drain strikes the player too
  (`apply-effect :drain` on the player). Statuses are `saved-slots` (`(:status ...)` in a save). A status keeps its
  `duration`, the time it was put on or last renewed for (`afflict` resets it when a re-cast lasts
  longer than what is left), for the HUD's time bar. Damage over time shows on a creature as a
  `status-aura` (its `status-aura` slot, on `afflicted`): its element's loop of small pieces scattered
  over and round the body (`*status-auras*`: burn, wisps of flame and embers, with a flickering
  orange lamp; frost, snowflakes and ice crystals drifting off it, no lamp; shock, crackling arcs, a
  dim blue-white lamp; and for healing over time, `:heal`, green pluses rising off it with a faint
  green lamp, though no creature heals itself so yet, in a slot of its own, `heal-aura`, so a creature
  under both shows both, the heal's a little further back, `*heal-aura-pull*`, so they never
  flicker; `aura-key`, `sync-aura`), an effect sprite standing at `*aura-rise*` of the body, its height the
  entry's SIZE times the body's (fire 1.25 and frost 1.15, so they reach past its outline: wisps on
  a red imp were lost in it; shock 0.85), drawn in proportion (stretched, the pixel art smeared), so
  a boss burns bigger, and pulled `*aura-pull*` toward the camera so it draws in front of the
  billboard. The colour tint (`status-tint`) is left to the slow and the frost chill. The creature's tick
  spawns and ends it (`update-status-aura`): gone when the status runs out or the creature dies.
  A save leaves it out (`level-effects`), and it comes back from the status; `preload-status-auras`
  stages the strips. The frost chill keeps its tint only. To look at one:
  `(game (afflict (aref *creatures* 0) :damage 1 8.0 :element :fire :caster *player*))`.
  **Absorb**: a spell holding `:absorb` alone, cast on yourself, is held (`hold-channel`, player.lisp)
  on stamina (`spell-tier` makes it `:stamina` whatever its power): its power a second while held
  (`update-channel`), no stamina coming back meanwhile, and `*absorb-take-stamina*` (1) a point of the
  mana each projectile gives (`absorb-stamina`); out of stamina it drops, and a projectile it can't pay
  for strikes. Free, a live acolyte was a mana spring. While it is held, a hostile projectile that carries damage and comes at the player from
  within `*block-arc*` of their view (`absorbs-p`, `facing-point-p`) is swallowed before it strikes
  (`absorb-projectile`): no damage, no burst, the view flashes `*absorb-flash-color*`, the hum it holds
  (`absorb-channel`, a loop in `update-channel`) swoops up and down (`absorb-take`: that hum resampled
  at a bent rate, the recipe in its take's `.prompt.json`), and the player
  gains `absorb-mana`, the effect's top magnitude's percent (`absorb-share`) of the spell's power, or,
  for the player's own spell sent back by a shield (its `launcher`, spells.lisp), of the mana it cost,
  so a free one returned gives none. Rifts and gusts carry no damage and still strike; nothing that
  isn't a projectile is taken. The starting Absorb Projectiles takes 35-50 (50%, power 9, so 9 stamina a
  second): a cinder gives 5 mana for 5 stamina, a grave skull 6.
- `src/skins.lisp` (after magic.lisp): **skins**, something laid over the level's floors and walls in
  play for a while and drawn on them in world space: so far the rime hag's rime. A kind
  (`define-skin-kind`, `*skin-kinds*`: an image of the hexmaw pool, its rim and inner colours, the
  footing it is underfoot or NIL for a look only, `:glow` for a kind whose bright green texels glow
  unlit, flickering in 3-texel blocks (the wildfire flask's burning ground, `src/flask.lisp`), and
  `:wall-height`, how far up the walls it climbs; `:ice` is the ice caves' `ice` texture, footing
  `:ice`) is drawn by a `skin-floor` of its own (`add-skin-floors`, `setup-scene`), every skin of it in
  one call from a stream buffer, `*max-skin-cells*` (2400) a kind: quads a hair off each cell,
  the texture laid at 64 texels a metre on the face, texels under half alpha see-through, lit as the
  face, the skin's circle its edge in jagged steps of whole texels frosted in the rim colours, and on
  walls a jagged top. A `skin` (class; `lay-skin`) covers the nav grid's 0.5 m cells within its
  radius whose floors are within `*patch-climb*` (1 m) of the floor it was laid on and under no
  liquid (`skin-floor-cells`: steps, pits and ledges, never lava or water, nor deep water's surface,
  which the nav grid counts as a floor), and the walls round it
  (`skin-wall-cells`: square boxes' upright faces turned to its middle, in clear sight from a metre
  over it, from its floor up `*skin-wall-height*` (2.5 m), 0.5 m cells on the world's grid; a
  wedge's diagonal stays bare). Its entry in `*skin-patches*` (greybox.lisp: centre, the radius drawn
  now, the cell grid and each cell's floor height, footing, wall cells, kind) is what `skin-footing`
  and the drawer read; set a cell's height to lay it. It lasts `time`, shrinking away over its last
  second (`skin-tick`), and is saved (`:skins`, `skin-record` and `restore-skin`, its cells worked out
  again) and cleared by a reset (`clear-skins`). An element striking near one reaches it through
  `strike-skins` (from `burst-spell`, `place-nova`, a projectile's and a beam's impact, at least
  `*impact-skin-reach*` round, and the firestorm's pulses), which asks `skin-struck` of each: fire
  melts a `frost-patch` (`lay-frost-patch`: a radius, a time, renewing its caster's within
  `*patch-renew-reach*`; with no floor within `*patch-reach*` under the point, only the walls ice
  over), which as it forms freezes (`freeze`: the `:freeze` status, ice blue, thinking stopped, a
  creature's `thaw` guarding it for `*freeze-guard*` after; a boss half as long) the creatures on it
  its caster is `hostile-p` to, never its side. The frost patch and its ice floor were ported from
  the spell-secondary branch. A spell's own landing hook is `spell-impact` (spells.lisp), on its name.
  To look at one: `(game (lay-frost-patch (vec -8.5 0.5 2.0) (scene +main+) :radius 3.5 :time 60.0))`
  on the debug level, by the hall's west wall.
- `src/forge-altar.lisp` (after sword.lisp, whose glyph frames it once used): the spellforge's altar, a forge-altar shaped like a maw
  (`add-altar`, from a blueprint's `altar FACING [bare]` or the debug level's at `(-7.2 0 -7.2)`):
  a body on a dais (`*forge-dais*`, a plain `add-box`), its front a carved maw whose mouth is cut out of its panel (the atlas's alpha 0, its box the atlas's `:mouth`), so its fangs stand in front of a dark cavity `*forge-mouth-depth*` deep,
  its top the rune bed whose middle `*level-altars*` holds, a pillar at each corner with a horned
  brazier on it (`forge-brazier`, a `torch` subclass in no torch's list, so no arena douses it; its
  strip `tools/overlay_strip.py` of the brazier and the torch's flame sliced at 64 a metre), its script's
  runes burning in and out of the air over the rune bed (`forge-glyph`, `*forge-rune-count*` a forge,
  each on its own cycle, `rebirth-glyph`: appearing at a random spot, burning in and dissolving a texel
  at a time by a hash, `*forge-rune-fade*`, drifting up `*forge-rune-rise*`, flickering; a strip cut
  from generated sheets, `art/forge/runes-1.png` and `runes-2.png`, `art/prompts/forge-runes.txt`;
  bronze rings, solid, hid what hung over the rune bed, and the elements' icons weren't menacing) and
  a ring of runes in the floor round it (left out where a wall is within `*forge-ring*`,
  `forge-ring-fits-p`). Built of boxes in its own frame (`forge-boxes`; solids and automap twins,
  `forge-solid`) but drawn as one mesh (`forge-vertices`, `forge-altar`) with its own atlas,
  `data/textures/forge/atlas.png`, a panel a face at 64 texels a metre: the levels' world-space
  texturing can't lay a painted panel on a box placed anywhere. Its texels of alpha 128 are runes'
  grooves, which glow (`*forge-glow*`, pulsing), alpha 0 is cut away (the floor ring's background).
  `bare` leaves out the dais and ring (the town's, in the temple's vault). **A free forge** (not bare,
  not bound: the dungeon's) is the cult's (`dress-forge`, `*cult-props*`): candles flickering on its dais's
  corners, a bowl of blood before its maw, skulls and bones, `cult-prop`
  billboards lit as the monsters are, and blood in its floor ring (`lay-forge-blood`, from `setup-scene`,
  not on a load; `*cult-blood*`). One generated sheet, `art/forge/cult-props-1.png`
  (`art/prompts/forge-cult-props.txt`; its slumped cultist is left out):

  ```bash
  D=data/sprites/cult; python3 tools/slice_frames.py art/forge/cult-props-1.png $D --pixel 10.5 --filter box --anchor bottom candles:4 skulls:1 bowl:1 xcorpse:1 bones:1 && rm $D/xcorpse.*
  for s in candles skulls bowl bones; do tools/restyle.py --house $D/$s.png; done
  ```

  **Bound** (`bind-forge`): in the
  town it is the enemy's device, kept by the Ashen Temple, and a blueprint's `obelisk` cells in its
  block stand obelisks round it, part of its mesh (`forge-boxes`' OBELISKS, `*obelisk*`: its pillars'
  rune panels, three high, so its chains slope down to the forge), each chained to its nearest pillar from an iron eye on each, a rosette flat on the stone and an eyelet loop standing
  out of it turned the way its chain goes, the chain's end link threading the middle of its hole on edge
  (odd link counts, so both end links are; `eye-hole`, `eye-end`) (`chain-eye`, `*chain-eye*`, `eye-vertices`, on the face looking most toward the other end,
  `face-toward`) (`forge-chain`: links of texel cubes,
  alternately flat and on edge, `*chain-link*`, ember runes on them, one mesh per length, `chain-mesh`,
  bent along a sag in its vertex shader), under a ward (`forge-ward`, an aurora in `*forge-ward-colors*`, Warded's blues and violets, standing
  on the floor under its ring, `ring-floor`: the pedestal's lower step,
  `late-rank` 0.45: drawn in the hash's order, the level's faces behind it covered its light). As it
  notices the player the chains draw taut (`*chain-taut*`), their runes glow, and it jerks one at a
  time (`*chain-pull*`, `strain-chains`, `jerk-chain`): it snaps taut and bounces back past slack
  (`*chain-bounce*`), swings sideways (`*chain-swing*`), and a whip runs up it from the forge's end
  with a light on it (`*chain-whip*`, `whip-chain`, `step-yank`: up to three humps at once, whole
  texels, in its vertex shader), sparks fly at its obelisk and it rattles (`forge-chain`), trembling (bent as one, each link turned along the bend, so they stay hooked:
  `bend_at` in its vertex shader, `*chain-tremble*`; still between jerks) and its runes glowing as loud as
  the take playing is heard (its envelope, `rattle-envelope`, `step-rattle`), sparks and a smaller whip
  flying again on its loudest beats; the ward rises. A clip in make_sfx.py's `ENVELOPES` has each file's loudness
  every 20th of a second in the sound index (`:envelopes`, `sfx-envelopes`), so a new pick in the
  picker keeps the chains in time. Through a forging at it (`forging-here-p`) it fights them, jerking faster and
  faster and trembling harder to the release (`*fight-pull*`, `*fight-shake*`), when it yanks them all at
  once with sparks off every obelisk and its ward flares (`*fight-whip*`, `*fight-ward*`); the
  ward hums (`forge-ward`, a loop at its middle, as loud as it stands strong, `*ward-volume*`); a forging at
  another forge still holds them. A link is drawn as runs of texels, not texel by texel (`grid-quads`): four chains and
  their eight eyes are 21,216 vertices (106,464 a texel at a time). Measured at the vault's lower step
  facing the forge, vsync off: on this machine's GPU within the noise (2.65 ms a frame with them, 2.62
  without); `strain-chains` 2 µs a tick, nothing allocated; under llvmpipe ("Slow machines") 134.7 ms a
  frame against 128.6 without (18 ms more before the runs). In a sacked town its chains hang broken from the obelisks and
  pillars, there is no ward, and it is `awake`, noticing for good. **It notices the player**
  within `*forge-notice-reach*` (its `notice`, easing up and down by `*forge-notice-rate*`, in its own
  tick, `player-near-forge-p`, only in play, at the forge or forging: a menu over the game holds it,
  or it forgot the player on the pause menu and flared again on resuming): its braziers flare one
  after another once (`kindle`, `*kindle-gap*`, its lamp flashing `*kindle-flash*`; the rumble of its waking, `forge-wake`, at `*forge-notice-volume*`: `*forge-notice-sound*`; its own clip, `forge-notice`, sounded like torches catching and is kept unused), its grooves burn `*notice-glow*` brighter and its lamp
  `*notice-light*`, `*forge-rune-extra*` more runes burn in the air (each extra rune `hidden` a cycle
  unless a roll against the notice passes), and red motes drift in its maw, whose cavity is drawn pitch black (it takes no light, only fog far off)
  (`*maw-motes*`, `step-maw-motes`: a slow random walk in the cavity's frame, `forge-cavity`, each fading
  in and out over `*maw-mote-life*`): drawn by its shader where the line of sight through the mouth to
  the cavity's faces (the atlas's `:cavity` region, `cavity_uv`) passes one (`maw_motes`, `eye`),
  drawn as the runes are: a cross of whole texels of the 64-a-metre grid square to the line of sight,
  in the runes' ember colours (`*maw-mote-colors*`), flickering, burning in and out a texel at a time;
  flat and unlit, lighting nothing (round red dots didn't match the runes) (an ember glow and a lamp in the maw were
  turned down: it should stay dark). A forging feeding the maw (`feed`) stirs them faster. While a rune is forged
  `*forge-flare*` (forging.lisp) brightens the grooves toward the spell's light, and its runes, turning
  to that light by their brightness, leave their cycle at once and fly in to a ring
  `*glyph-ring-radius*` round what hangs over the rune bed (`glyph-ring-step`, over
  `*glyph-ring-gather*`, each to its `slot`), which turns faster and faster (`*glyph-ring-spin*`) until
  the release flings them out `*glyph-burst-reach*`, dissolving over `*glyph-burst-time*`, each
  shedding sparks of the spell's ramp behind it (`*glyph-burst-sparks*`); when the
  forging ends they burn in again at rest (the forging sets `*glyph-ring-time*` and the rest, NIL out
  of it). The panels are generated (`art/prompts/forge-panel-*.txt`, `forge-brazier.txt`,
  `forge-floor-ring.txt`, the concept `art/forge/concept-rest-1.png` and the anchor as references;
  the concepts `art/forge/concept-rest-1.png`, `art/forge/concept-burn-1.png`,
  `art/forge/concept-release-1.png` and `art/forge/concept-enchant-1.png` from `forge-altar-*.txt`,
  with a screenshot of the old altar, `art/forge/ref-altar-now.png`) and packed by `tools/make_forge_atlas.py`, whose sizes must
  match the forge's parameters:

  ```bash
  tools/make_forge_atlas.py data/textures/forge/atlas --front art/forge/panel-front-1.png --top art/forge/panel-top.png --side art/forge/panel-side.png --back art/forge/panel-back.png --pillar art/forge/panel-pillar.png --bar 245 488 1480 580 --ring art/forge/floor-ring.png
  S=/tmp/brazier; python3 tools/slice_frames.py art/forge/brazier-1.png $S --pixel 17.7 --filter box --anchor bottom bowl:1
  python3 tools/slice_frames.py art/torch/flame-2.png $S --pixel 13.5 --filter box --colors 16 --anchor bottom flame:8
  tools/overlay_strip.py $S/bowl $S/flame data/sprites/forge/brazier --sink 0.5 && tools/restyle.py --house data/sprites/forge/brazier.png
  ```

  A changed atlas needs `(setf *forge-regions* NIL)` before the reload.
- `src/forge.lisp`: the spellforge, used at an altar (`add-altar`, forge-altar.lisp; `near-altar-p`, within
  `*altar-reach*` across and `*altar-height*` of its top; the HUD's prompt line says "[E] Spellforge"
  there, the altar being one of E's targets, `interact-target`, townsfolk.lisp). E opens it (`open-forge`, `*game-state*`
  `:forge`, frozen; Esc or Leave closes it; `*forge-anywhere*` opens it anywhere in a debug version).
  **Nothing competes with it**: while it is up the HUD, the weapons and the hands don't draw
  (`forge-screen-p`, in `hud-element`'s `render :around`, hud.lisp; only the `layer-quad`s do), the
  altar's lamp is out (`lamp-altar`, `lamp-brightness`; through the forging too,
  `src/forging.lisp`), the panel has no veil (`menu-backdrop`'s `dim`, 0 for it), and the world behind is
  blocked out (`world-backdrop`, main.lisp, while `world-veiled-p`: squares `*backdrop-block-rows*` of
  the window's height, each the average of four samples, greyed by `*backdrop-grey*` and multiplied by
  `*backdrop-shade*`, easing in and out over `*backdrop-veil-time*` in its `render :before`, since the
  HUD pass's quads get no tick). The cost line carries the pool the bars would have shown: "51 MP/cast
  (999 available)" (`pool-cost-text`; a stamina spell the most stamina).
  **Nothing on it moves**: the work's column is always as tall as a draft with every effect a spell may
  have (`work-height`), its rows tallied as they are entered (`*forge-column-height*`, `tally-row`) and
  the rest an empty row above the buttons (`work-spacer`), so adding or removing an effect, changing
  tab or looking at a rune leaves the header and buttons where they are. The column has no minimum row
  height, which stretched those small rows. `*forge-section-gap*` sets the deliveries apart from the
  first effect's card, `*forge-card-gap*` each card from the next, `*forge-card-pad*` a card's edge from its rows (empty rows, `card-pad`: a layout's cell margins pad every row alike). A rune it only shows lists its
  delivery (`delivery-text`, inventory.lisp), overcharge and effects, not why it is of its tier (the
  gauge shows it; the tooltip still says).
  Making costs arcane dust (an item, `:dust`): a spell `*dust-per-mana*` (1) a point of its power
  (`spell-dust`, `spell-power`), an enchantment `*enchant-dust-scale*` (3) a point of its mana per blow
  (`enchant-dust`); destroying one gives back `*dust-refund*` (0.5) of that (`refund-dust`). Two tabs
  (`*forge-tab*`, `forge-tab`): **Spells** lists "New spell" and every rune in the bag (`player-runes`,
  `*forge-list-rows*` a page, `forge-page`), **Enchant** the weapons carried (`carried-weapons`: every
  sword, spear and maul in the bag, each a stack, its sink, and their guards by name, the shield, `:shield`,
  with a sword (`guard-sink-p`);
  `weapon-sink-p`, `sink-weapon`, `(setf sink-spell)`; `(forge-select :sword)` from the REPL takes the
  first sword). The forge is on one of them (`*forge-sink*`,
  `forge-select`): a new spell or a plain weapon has a draft to make (`*forge-draft*`, kept per sink in
  `*forge-drafts*` while the forge is left: a `forge-draft` of a delivery and `effect-draft`s), made by
  `forge-make` into a rune in the bag on the first free key (`give-rune`) or the weapon's enchantment;
  a rune or an enchanted weapon is only shown (`shown-spell-lines`) with Unweave or Disenchant
  (`forge-destroy`, two clicks: the first arms it, `*forge-armed*`). Nothing is changed in place: make
  another, or destroy it; spells are limited only by free bag cells. Effects and elements are those the
  player knows (`known-effects`: `*starting-effects*`, damage, heal, knockback, fire and absorb, plus what
  glyphs taught; `:area` unlocks area), and of those only the ones that land where the draft does
  (`draft-kinds`): a spell cast on yourself takes heal, ward and absorb, a projectile, a seeker, a beam, a
  nova, a touch or a weapon damage, knockback, slow and drain (`*forge-deliveries*`).
  **The screen is pictures first** (`docs/forge-visual.md`). It shows the spell's tier; there is
  none to choose (`spell-tier`, spells.lisp). Its header is the rune's picture (`rune-picture`,
  the same as the HUD's: see `src/inventory.lisp`), its name (`draft-name`, "Frost Burst") and its
  cost: a gem in the tier's colour, what a cast takes (`spell-cost-text`, inventory.lisp: "Free,
  every 0.5 s", "39 SP/cast", "17 MP/cast") and the dust in a chip (`forge-cost`, `*dust-chip*`). Under it is a **tier
  gauge** (`forge-gauge`), Free, Stamina and Mana by `*gauge-zones*`, with a needle where the power
  falls within its tier's limits (`power-gauge-position`). A weapon's gauge shows the mana a blow
  against `*max-enchant-cost*` instead. **The part to blame** for the tier, the one that keeps the
  spell from the tier below (`tier-reason`'s second value: `:delivery`, `:power`, `(:kind n)`,
  `(:amount n)`, `(:time n)` or `(:area n)`, from `tier-fault`), is outlined in that tier's colour
  (`*forge-blame*`, the `blamable` mixin): the delivery's tile, an effect's kind tile, a dial or the
  gauge. Deliveries, effect kinds and elements are **tiles** (`forge-tile`, icons from
  `data/sprites/icons/single/`): one row of the deliveries with a line saying what the chosen one
  is (`delivery-line`, kept current by `refresh-readout`: a nova's is its reach, `draft-nova-reach`, its
  `*nova-radius*` and the most area of its effects, "Nova: around you, 6.5 m"); each effect a row of kind tiles (`offered-kinds`: every kind that lands
  where the draft does, those not known veiled, `locked-p`), its element tiles for damage and its
  Remove, the effect's rows on a darker card (`forge-card`, a layout with a back and an edge); then its **dials**, each filled from the left as far as its value across its whole width
  as the menu's sliders are (a click or drag anywhere on one sets it), drawn over that as what they
  measure (`forge-dial`, a `forge-slider`, `define-dial-realization`): the
  amount as pips (`forge-pips-dial`, 10 of them, `*dial-pips*`), the time as a clock filling
  (`forge-clock-dial`; for an instant kind a `forge-still-dial` in its place, its box and an empty
  clock with "at once", so the times line up down the cards), the area as a disc within the
  ring of its most (`forge-ring-dial`; on a nova "+1.5 m", how much further it reaches, not a burst). A click on a tile sets the delivery, kind or element
  (`forge-set-delivery`, `forge-set-kind`, `forge-set-element`); one not known yet only leaves a
  note saying glyphs teach it. The REPL's `forge-cycle-*` still cycle. Changing the delivery turns
  the effects that no longer fit into the first kind that does (`fit-effects`). **Words are hints**:
  every tile, dial, the gauge and Add an effect has a hint (`hinted`: `kind-hint`, `element-hint` with
  who resists it, `resist-phrase`, `dial-hint`, `delivery-hint`, `gauge-hint`, `locked-hint`, all
  built from the parameters) shown in a hint row (`forge-hint`) of `*forge-hint-lines*` (3) lines at
  `*forge-hint-size*` while the pointer is on the control, or it has the keyboard's focus (the hover
  shows it itself: a control the pointer came back to kept the focus, so its hint showed only when
  pressed); the pointer leaving
  the control whose hint shows (`hint-owner`) gives the row back to the **draft's description**
  (`draft-description`, kept current by `refresh-readout`): a line per effect (`effect-line`), whom
  it strikes said by its delivery (`effect-target`: "Deals 10-14 frost damage to targets within 6.5
  m." on a nova, its own reach and the effect's area; "Knocks the touched target back at 6-8 m/s."; a
  beam's hurts "every 0.5 s"), said in fewer words where a line wouldn't fit ("21-30 shock damage/s
  for 8 s to all within 3 m."); the hint row takes a line break. The amount dial shows the same range
  ("25-35%"), a time of none reads "at once" as an instant kind's does, and an area of none "1
  target". A label cut to fit ends in an ellipsis (`fit-to-width`). Ranges take a plain hyphen: Alloy breaks
  a line after an en dash. **Alloy keeps a wrapped label's first size and place when its text
  changes**, so the hint row gets a new label each time (`show-hint`, `hint-row`, `hint-widget`); a
  label whose text changes in place drew a longer text over the row above. An effect's controls
  also make it the one in hand (`effect-control`, `*forge-about-index*`). `draft-problem` says why a
  draft can't be made (self delivery with something to strike, a delivery with nothing to, an
  Absorb beside another effect, a mana cast over the pool, a weapon's more than
  `*max-enchant-effects*` or `*max-enchant-cost*` a blow, too little dust, a full bag), and while it
  objects the screen shows it: the note says so in `*forge-warning-color*` (a `forge-status-note`),
  and the Make button (a `forge-make-button`, "Forge it") is greyed, with no orange on hover; a
  click on it only plays `:refused`. A rune or an enchanted weapon it only shows has the header and
  gauge and its effects as lines (`shown-spell-lines`). `refresh-readout` keeps the name, cost,
  gauge, blame and note current as a dial moves, with no remake. The screen is `forge-panel`, a
  `menu-panel` that lays itself out (`build-panel`, menu.lisp): the tabs and sinks down the left,
  each rune and weapon a `forge-picture-choice` with its picture and its label cut to fit
  (`forge-rune-label-width`; a rune's is its name and its key, "Fire Bolt [2]", or the slot whose off
  hand holds it, "[2']", `rune-label`), a choice drawn with a gold border, a warm fill and a gold label
  (`forge-choice`, `*forge-selected-color*` and the rest), apart from the hover's orange; a chosen
  tile's border in the label's brighter gold, since its icon covers most of its fill; the work
  on the right. Alloy draws a whole image, not a cell of a strip, so a picture is its layers' images
  stacked (`define-picture-realization`, `forge-image`, `forge-icon-path`). **Its text is measured in
  the menu font, never counted in characters** (`menu-text-width`, `wrap-to-width`, `text-height`,
  menu.lisp: Jersey 15 is about 13 px a character at 20 and not fixed-width). Its `forge-note`s wrap
  (Alloy's `:wrap`) in rows as tall as `note-lines` measures; **a row too short for its text draws
  none of it**, and a dial changes text without a remake, so the note under the work keeps to one
  line at the hint's size: its texts are short, a spell's name in one is cut to fit
  (`note-with-title`) and anything still too wide ends in an ellipsis (`forge-note-text`), which
  leaves the cards their room (`status-lines`); every hint must fit the hint row
  (`forge-hint-problems`). The Unweave or Disenchant button is as wide as its label, which the
  second click lengthens. `tools/forge_text.sh` checks every text it can show: every delivery with
  up to three effects and every weapon with up to two, dials at their ends, each effect in hand,
  every hint, made, shown, armed and destroyed, and the notes commands leave (`tools/forge_text.lisp`,
  about 27,000 states a minute, `menu-text-problems`, `menu-layout-problems` and
  `forge-hint-problems` on each); run it at 1280 × 720 and at 1920 × 1080. A structural command
  bumps `*forge-revision*` and the menu controller remakes the panel (`panel-stale-p`); a dial only
  changes the draft and what `refresh-readout` updates. From the REPL: `(game (setf
  *forge-anywhere* t) (open-forge))`, then `(forge-tab :enchant)`, `(forge-select :sword)`,
  `(forge-make)`, `(forge-destroy)` twice. The Make button runs `forge-make-and-show`
  (forging.lisp), which makes it and then shows it forged, and Unweave or Disenchant
  `forge-destroy-and-show`, which shows it destroyed; `forge-make` and `forge-destroy` alone (the
  sweep's, the REPL's) only make and destroy.
- `src/forging.lisp` (after flask.lisp): **the forging moment**, what the forge shows as it makes a
  rune or enchants a weapon (`start-forging`, from `forge-make-and-show`). The panel gives way
  (`*game-state*` `:forging`, frozen; `*forging*`, a `forge-ceremony` entity whose tick runs it), and
  the view steps back from the forge `*forging-pull*` and up `*forging-lift*`, short of any wall
  (`forging-pull-offset`, laid on the player's `location`, the camera, after `place-camera`; the player's
  tick leaves the camera alone while forging), and tilts to the rune bed (`forging-altar`: the nearest
  of `*level-altars*` within `*forging-reach*`, else a point in front, for `*forge-anywhere*`; its
  `forge-altar` is `nearest-forge`, of `*forges*`). Then five beats over `*forging-time*` (5 s), each a
  function the tick runs:
  - **the wake** (`forging-wake`, `*forging-wake*`): the forge's braziers flare one after another
    (`torch-kindle`), its floor ring's runes light round it (`forge-wake`, the forge shader's
    `wake_turn`), embers drawn in from the ring to the rune bed (`draw-mote`, necromancer.lisp);
  - **the gather** (`forging-gather`, `*forging-gather*`): the hands cast (their `last-cast` and a
    `cast-time` run at `*forging-cast-rate*`), motes of the spell's ramp are drawn in to the rune bed from
    the air all round it (`gather-point`, `*gather-reach*`, never in a wall: from the hands too, two
    streams from the player were too many), the arcane dust it costs pours from the hands down into the maw
    (`*forging-dust-rate*`, the `:ward` ramp's violet), its motes stirring as it is fed (`forge-feed`),
    the view narrows to `*forging-push-fov*` and shakes harder (`kick-camera`: the shake shows while
    forging, `camera-shake-view`);
  - **the burn** (`*forging-burn-start*`): the sigil burns into the rune bed as before (`forge-sigil`,
    ring first by angle, then the glyph from its middle out, under a lamp flaring to
    `*forging-lamp-peak*`, sparks off the burning front in its look's ramp, `*forging-ramps*`), while a
    curtain of the spell's light rises round the dais and a narrow pillar of it over the rune bed (two
    `aurora`s, `forging-curtain`, in `touch-colors`), its touch on the forge (`forging-burn-touch`:
    blood drawn in for a drain, green motes for a heal, a void's pull for an Absorb) and, for shock,
    lightning between the braziers and down into the rune bed (`forging-lightning`, `bolt-line`, which
    fades while forging too);
  - **the release** (`forging-release`, `*forging-release*`): a white flash (`restore-flash`, `:forge`,
    `*forge-flash-color*`), a camera kick, `forge-release`, sparks off the braziers (fire's a burst), its
    touch (frost glitter and chips, a ward's gold ring, a force's grit), and a band of light sweeping
    out over the floor and walls as a nova's does, a fire spell's scorch or a frost one's rime after it
    (`forging-sweep`, the lit shaders' `*nova-sweep-...*`, `*forging-sweep-reach*`);
  - **the rune** (`forging-rune`, `*forging-condense*`): motes gather over the rune bed, the rune's
    stone appears there `*forging-rune-scale*` its pickup's size with the `forge-rune` sound, texel cubes as an
    enchanted weapon is (below; its look's, `rune-voxel`, two texels deep: a flat sprite turned showed
    as a coin squashed edge-on), hangs `*forging-hang*` over it, upright, turning about its upright
    (`forging-spin`), glowing in its light (`*forging-rune-glow*`), and from `*forging-fly-start*`
    streaks to its key on the hotbar, turning still, sparks trailing, shrinking to a slot's size
    (`slot-world-point`: a HUD point to the world, through the camera's fov), where the slot flashes
    gold (`*slot-flash*`, inventory.lisp) to `forge-rise`.

  **Enchanting** (the ceremony's `sink` a weapon, `weapon-sink-p`) has the same beats with the weapon
  in the rune's place (`forging-weapon`). The weapon is a `voxel-weapon`: its pickup's picture (the
  shield, which has none, its icon) extruded into texel cubes one texel deep, at the house's density
  (`*voxel-weapons*`, which has the runes' stones too: its texels a metre, whether it hangs upside down,
  and its depth in texels, or `(:runs CAP :rows ...)`, each texel as deep as the picture is narrow
  through it, at most CAP (`voxel-depths`): the spear's haft round and its head a blade two deep, the
  maul's haft three deep and its head a block of nine, its bands standing out; each texel's sides drawn
  only past its neighbours' depth; one texel deep, the hafts were sticks of card), a mesh made once per
  weapon (`voxel-mesh`, `*voxel-meshes*`, staged by `preload-forging`) and drawn turned and placed by
  uniforms, lit as the level is, its rim cubes (an empty side) glowing in the spell's colour, the whole
  of it brightened toward it (`*enchant-shade*`) and lit by it and the braziers (`*voxel-fill*`): a flat
  sprite turned in 3D smeared into slivers, and scaled it broke the house's density. Its texels come
  from `tools/make_voxels.py` (`data/sprites/voxels/`; run it again after redrawing a pickup:

  ```bash
  tools/make_voxels.py data/sprites/voxels sword=data/sprites/pickups/loot-sword spear=data/sprites/pickups/loot-spear maul=data/sprites/pickups/loot-maul shield=data/sprites/icons/weapons:8
tools/make_voxels.py data/sprites/voxels $(for l in fire frost shock drain heal arcane storm; do echo rune-$l=data/sprites/pickups/loot-rune-$l; done)
  ```

  ). In the gather it comes down out of the hands to hang upright `*forging-hang*` over the rune bed,
  never longer than its own size and shrunk to `*enchant-span*` (the spear), turning about its upright
  from the first, `*enchant-spin*` and from the release `*enchant-spin-release*` more; through the burn
  the sigil's light rises into it from round the rune bed, up to `*enchant-rim*`, with no pillar (the
  weapon is the light there); then it is carried to its key still the weapon, turning, shrinking to a
  slot's size. It once lay on an iron lip in the maw, then on the rune bed and rose from there
  upright: each change of place or pose read as another object.
  The forge flares all through (`*forge-flare*`, `forging-flare`, at its height at the release), its
  grooves turning to the spell's light, and is the room's light: through the wake the rest goes dark,
  down to `*forging-dark*` of it, until the rune flies (`*world-light*`, lights.lisp: a share of the
  ambient light and of every lamp but an altar's, `lamp-altar`, which the forge's and the forging's
  lamps are), the forge's lamp `*forging-forge-light*` brighter at the release and its faces lit by its
  braziers meanwhile (`*forge-fill*`, the forge shader's `fill`). What a spell's forging looks like where it differs is its
  `forging-touch` (`:fire`, `:frost`, `:shock`, `:drain`, `:heal`, `:ward`, `:absorb`, else `:force`).
  Then the sigil fades a texel at a time, the view turns back and the forge comes up again
  (`end-forging`, which takes away the curtains and the sweep). **It follows what is forged**
  (`forging-grandeur`, the ceremony's `grand`, 0 to 1: a free spell 0.15, stamina 0.5, mana 0.75 to 1
  by power; a weapon by its blow's mana against `*max-enchant-cost*`): a weak one plays faster
  (`*forging-pace*`, 1.3 to 0.9 times), and the shake, the curtain and pillar, the release's kick and
  sparks, the sweep's reach, the ring's speed, its burst and its runes (the extra ones join a strong
  forging's ring, `*glyph-ring-scale*`) scale with it (`grand-scale`). **Unweaving or disenchanting**
  (the Unweave or Disenchant button's second click, `forge-destroy-and-show`, which calls
  `forge-destroy` and then `start-forging` with `:undo`; `unforging-tick`, `*unweave-time*` 3.2 s): the
  rune's stone or the weapon flies from its key to hang over the rune bed (`*unweave-arrive*`), its
  sigil burnt in under it, the forge's runes ringing it, shaking harder (`*unweave-shake*`) and spitting
  sparks as the forge flares, and at `*unweave-crack*` cracks (`unforging-crack`: a flash, a kick,
  `forge-release`): a rune crumbles away a column of texels at a time (`voxel-dissolve`, the voxel
  shader's `dissolve`, those about to go burning in its light), a weapon's enchantment is torn out of
  it and the plain weapon flies back to its key (`*unweave-return*`); the dust given back streams from
  it into the hands (`*unweave-dust*`). The room goes `*unweave-dark*` as dark as for a forging.
  **Its sounds** (`audio/sfx.md`): `forge-wake` (the braziers' own crackles, `torch-kindle`, buried it,
  and its first takes were all rumble under 320 Hz, which a headset hardly plays: check a clip's
  spectrum, not only its level),
  `forge-gather` with `forge-dust` at the maw,
  `forge-ring` (the runes' whirl, cut at the height of its rise and started `*forging-ring-sound*` of
  play before the release, `ceremony-pace`), `forge-burn`, `forge-release` with `forge-scatter`,
  `forge-rune`, `forge-rise`; undoing, `forge-strain` (`*unweave-strain-sound*` before the crack, cut
  at its height too), then `forge-release`, `forge-scatter` and `forge-crumble` or `forge-tear`. The
  maw breathes `forge-maw`, a loop at its mouth as loud as the forge has noticed the player
  (`*maw-volume*`, `maw-sound`). All of them play at `*forge-volume*` (2, twice a clip's level), with their clips 6 to 10 dB over the others' level, out to 8 m at full volume. A key or a click ends it at once. The
  rune is made before it starts, so nothing of it is saved (`level-effects` leaves its sprites out) and
  a quit mid-way loses nothing. `preload-forging` stages it in `setup-scene`. `*forging-rate*` below 1
  plays it slowly, to look at a beat. To see it: `(game (setf *forge-anywhere* t) (open-forge))` with a
  draft that can be made, then `(game (forge-make-and-show))`; the debug level's altar stands at `(-7.2 0
  -7.2)`, its rune bed at `(-7.2 1.15 -7.2)`.
- `src/elite.lisp`: elites, a deeper level's stronger monsters. A spawn on a generated level is
  one with the level's `*elite-chance*` (`:elite-chance` in `*run-levels*`): `elite-roll`, from
  `place-block`, draws from `*elite-random*`, a state of its own seeded from the level's, twice for
  every spawn whatever it decides, so elites never move the layout or another spawn. An elite is
  its kind's class with the `elite` mixin first (`elite-imp`, `elite-wraith`, `elite-hag` ...: the
  class its template's `:elite` names and makes, monster.lisp, and its `:elite-denies` the traits it never gets):
  `*elite-health-scale*` (1.75) its health, drawn `*elite-size-scale*` (1.15) bigger but never past
  `*nav-clearance-height*` (the ogre not at all), its body as its kind's, so it goes wherever its
  kind goes, and a rim and lamp (`rim-glow`, monster.lisp) in its trait's colour, `*elite-glow-colors*`,
  none of them the boss's orange. Its one trait (`elite-trait`): `:haste` (cyan, walk and attacks ×
  `*elite-haste*`), `:warded` (violet, its front turns spells back, `shield-views`; never the
  knight's) or `:tough` (bone-white, half the pain chance and the knockback). Summoned and raised
  creatures and the boss never are. A save needn't keep the trait: the rebuild draws it again.
  **What the glow means** shows where the boss bar goes: while the player aims at an elite
  (`aimed-elite`: the creature under the crosshair, `aimed-creature`, is one: the nearest live body
  the line of sight from the eye meets, as an upright cylinder of its body radius plus
  `*elite-aim-margin*` from its feet to its sprite's top, `ray-body-hit`, within `*elite-aim-range*`
  (15 m) and with no wall before it, so a monster in front of an elite hides it; asked every
  `*elite-aim-step*` from the HUD's tick. A cone round the aim, as the seeker's, caught elites a
  metre off at range and missed their heads and feet up close), a bar half the boss's (`*elite-bar-width*`)
  shows its health, its name over it as the boss's title is (`elite-title`: "Elite Gale Wraith")
  and its trait's name under it in the glow's colour (`*elite-trait-labels*`: Haste, Warded, Tough). It stays `*elite-bar-linger*` (0.25 s) after the
  crosshair leaves it, goes when the elite dies, and covers the boss's bar while shown (`shown-foe`, `shown-elite`,
  hud.lisp; the half mark is a `boss-only-element`). A warded elite also shows the boss's
  violet arc round its front (`ward-arc-mixin`, monster.lisp), humming only within
  `*elite-ward-hum-range*` (12 m) of the player, or every warded elite within the 50 m a sound carries would hum at once.
  `*elite-override*` (`:all`, or a trait) makes every block spawn an elite, on any level (on the test
  level, the blocks attached to it: the shrine and the pool). `tools/hd status` shows `elite:<trait>`.
- `src/pickups.lisp`: pickups, which the player takes by touching them. `*pickup-kinds*` has the
  amounts: `:herbs` +15 health and `:shard` +28 mana (2 bolts) restore at once; at full one stays
  where it is, below full it is taken and any excess lost (`restore-resource`). `:health-potion`
  (+40) and `:mana-potion` (+50) have an `:item`, and go into the inventory (`give-item`,
  inventory.lisp) whatever the health, staying only if there's no room. A `pickup` is an upright, fullbright, unfogged effect sprite with no lamp, bobbing
  `*pickup-hover*` over its floor (`pickup-ground`), touched within `*pickup-reach*` across and
  with the feet from `*pickup-below*` under that floor to `*pickup-above*` over it, so one on a
  0.8 m sarcophagus takes a jump. Only the player touches them. Taken (`taken`), it stays in the
  scene undrawn, so `reset-run` only clears the flag, and a save keeps the taken ones' places in
  `*pickups*` (`:pickups`; none in an older save). It flashes the view (`restore-flash`, hud.lisp,
  a `pain-flash` with its own `flash-color`). The blocks say where one may go (`pickup` in a
  blueprint, `*pickup-spots*`), and `place-pickups`, last in `build-level`, fills a generated level
  (`scatter-pickups`) until they restore `*health-per-monster-health*` (0.09) and
  `*mana-per-monster-health*` (0.18) of the level's monsters' health (`monster-health`, their
  `max-health` as built, elites' and the boss's raised: by health, not number, so an imp pack is
  paid for as imps), every `*pickup-potion-every*`th (3rd) of a resource a potion, on a reward spot if one
  is free in a block with no pickup yet and otherwise anywhere. It skips
  the start block and spots the player can't reach (`spot-reached-p`: a floor spot's own cell, or
  for a reward spot a floor up to `*jump-reach*` under it within 2 m), keeps to one a block until
  blocks run out, and likes rooms `*pickup-room-weight*` times as much as corridors. It draws from
  a random state of its own seeded with the level's, so a seed always places the same ones. A save
  names the taken ones by place, so changing how they're scattered would make an older save mark the
  wrong ones taken; it is refused instead (`save-matches-level-p`). Over run seeds 1 to 30
  (`tools/levelcheck --runs 1-30`), 45 monsters on a run's first level (34 to 60), about half of them
  imps (imp packs, imp.lisp), 54 on the second and third and 64 on the last, and 17 in the settlement:
  15 health and mana pickups on the first (4.6 potions, 152 health, 296 mana), 22 on the second and
  third (7 potions, 225 health, 440 mana), 36 on the last (11 potions, 354 health, 710 mana) and 8 in
  the settlement; a run 25 potions, 810 health and 1,590 mana. At 10 health and 15 mana a monster and
  a potion every 2nd it was 66 potions, 1,780 health and 2,670 mana a run, and the bag came to the
  boss full of potions. Mana doesn't regenerate, so they are its only source in a run. A new kind of pickup is a
  method on `collect-pickup`. To try one: `(setf (health *player*) 50)` and
  stand on `(location (aref *pickups* 0))`.
  **An elemental foe teaches its element**: a creature whose `taught-effect` (its template's `:teaches`; the rime
  hag's `:frost`) the player doesn't know, killed by them on a generated or the test level, drops that
  glyph where it fell (`drop-taught-glyph`, from `creature-died`), once a level per glyph; the run's
  placed glyphs stay as they are, and a save keeps the drop (`:drops`). Every kind that can drop in
  play (`dropped-kinds`: what imps steal, every glyph, kill gold) is preloaded by `preload-pickups`
  (`setup-scene`): a pickup drawn with a texture never loaded fails every frame and freezes the
  picture, and a level that placed none of a kind has it nowhere else.
  **Glyphs** are pickup kinds with `:teaches` (`:glyph-frost` .. `:glyph-area`): touched, they teach
  the player an effect for the forge (`learn-glyph`: `known-effects`, a gold flash, a message), and
  one already known stays. Each level of a run has `*glyphs-per-level*` (2), the run's six shuffled by
  the run seed alone (`run-glyphs`), so the first three levels teach them all and the last has none,
  placed after the other pickups (`place-glyphs`, from a random state of their own) on free spots, a
  reward spot first, so the other pickups keep their places. `scatter-pickups` leaves them their spots
  (`:reserve`, the level's glyphs and loot, `src/loot.lisp`, the settlement's relic, a sacked town's
  `*sacked-town-loot*`, and `*pile-spots*` (3) for gold and dust): the settlement's small wing ran out and
  lost a glyph for the run, and before the gold and dust had spots kept, half of a run's first levels
  had neither (run seed 5's first among them). The town's shopkeeper sells the ones the player doesn't know (see "The
  settlement"). The test level has one of each along the hall's south wall, west of the pickups. **Arcane dust**
  (`:dust`, an `:item` with `:count`: the pile's `pickup-count`) is placed last (`place-dust`, from a
  random state of its own, on spots `free-pickup-spots` leaves) until a generated level holds
  `*dust-per-monster*` (2) for each monster (`monster-p`: not the townsfolk), in piles of `*dust-pile*`
  (8 to 20; bigger where few spots are left, so a level gets its whole budget while it has a spot:
  about 60 to 120, three to six spells). Over run seeds 1 to 30 every level got its whole gold and
  dust; one that can't logs "No spot for ...". Sprites:
  `tools/draw_glyphs.py data/sprites/pickups` (a rune tablet per glyph, and `altar-sigil`, no longer
  used). **Altars** are `src/forge-altar.lisp`'s; `reset-run` keeps them.
- `src/loot.lisp`: found weapons and runes. A run starts with the sword, the fire bolt (with Absorb
  Projectiles in its off hand) and heal; the rest is loot. Each level's `:loot` (`*run-levels*`, run.lisp; `loot-property`, which takes the
  settlement's own `(:weapons 0 :runes 1)` before the level it borrows the rest from) gives its
  `:weapons` (level 1 a plain spear, `:first-weapon`) and `:runes`. A weapon is a sword, spear or maul
  (`loot-weapons`: the templates with `:loot`, weapons.lisp, each as likely) with
  the usual stats; only its enchantment varies: `:enchant-chance` (0, 0.5, 0.8) of one costing
  `:enchant-cost` a blow (2-3 on level 2, 3-6 on level 3) with up to `:enchant-effects`
  (`loot-enchantment`). A rune (`make-loot-rune`) is a generated spell made as the forge makes one,
  from a `forge-draft` (`loot-rune-draft`: a delivery from `*loot-deliveries*`, projectile, seeker,
  beam, nova, touch or self, kinds from `*loot-strike-kinds*` or `*loot-self-kinds*` (an Absorb drawn
  with others is drawn again), up to `:rune-effects`, elements, times (`*loot-durations*`) and, with
  `:area-chance`, a burst for a projectile or seeker), its magnitudes sized by bisection (`size-draft`)
  to a power in `:rune-power` (10-18, 16-28, 24-40), drawn again while `draft-fault` (forge.lisp, the
  forge's checks without the dust and bag) refuses it or it falls more than `*rune-power-slack*` short.
  Its tier follows from what it is: over run seeds 1 to 30, level 1's runes were 11 free, 7 stamina and
  12 mana, deeper ones about two thirds mana (`tools/levelcheck`'s "rune tiers"). Or it is one of `*loot-spells*`, which the forge
  can't make: once a run at most, on the first level whose `:authored-chance` (0.35, 0.5) roll from the
  run seed comes up (`authored-loot`). The list is empty now: the tornado, once its only spell, is a
  Scroll of Tornado (`src/flask.lisp`). `place-loot` (after the glyphs,
  before gold and dust; `scatter-pickups` reserves the spots, `loot-count`) stands each as a
  `loot-pickup` (its `loot-stack`, given as a copy so a reset hands out the same) on a reward spot
  first, from a random state of the level's seed, so a load builds the same items; taken, it goes
  into the bag on the next free key with "Found a sword: Frost Edge, on key 4." Its sprite is
  its template's `:loot-strip` (`loot-sword`, `loot-spear`, `loot-maul`) or `loot-rune-<look>` by its spell's look (`tools/draw_loot.py
  data/sprites/pickups`). An enchanted weapon's pickup has the outline it has in hand: `loot-pickup` is a `rim-glow`
  (monster.lisp), its rim in the enchantment's colour, pulsing as the weapon's in hand (never dimmed). A
  rune's stone shows its look, not its first effect as its icon does. The debug level has
  a spear, an enchanted sword and two runes east of the dust (`place-test-loot`, from seed 7 and the
  last level's `:loot`). `tools/hd status` shows an enchanted weapon as `sword[frost-edge]`. A
  stranded ogre's hoard (`place-hoards`, after the dust) is one more item; see "The ogre".
  **Consumables**: a level's `:scrolls` and `:flasks` (`:loot` in `*run-levels*`: 0 and 2 on level 1, 1
  and 3 on level 2, 1 and 4 on level 3, the settlement 0 and 1) are pickups of Scrolls of Tornado
  (`*scrolls-a-pickup*`, 2 each, a reward spot first) and wildfire flasks (1 each, a floor spot first),
  placed by `place-consumables` right after `place-loot`, from a random state of their own;
  `loot-count` counts them, so `scatter-pickups` reserves their spots. A run finds 4 scrolls and 10
  flasks, and the settlement's shop sells both (see "The settlement").
- `src/flask.lisp` (after loot.lisp): the quickslot's consumables, the warrior's answers that need no
  mana. Their `:use` in `*item-kinds*` says what `use-quickslot` does with one (`use-item`, a generic on
  it; `consumable-lines` for the tooltip), at most one each `*quick-cooldown*` (0.6 s, the player's
  `quick-timer`). **Scroll of Tornado** (`:tornado-scroll`, `:use :tornado`): `cast-spell` of `tempest`
  from the eye, so `place-vortex` puts it where the aim meets the floor (`vortex-aim-point`), costing
  nothing, refused while one of the player's own is up (`player-vortex`); a spell cast for the Ashen
  Temple's rule. It was a rune: `migrate-tempest-runes` (after a load and the stairs) turns an older
  bag's tempest rune into `*tempest-rune-scrolls*` (3) scrolls, off its key. **Wildfire flask**
  (`:wildfire-flask`, `:use :flask`), Hexen's flechette with alchemical green fire: `throw-flask` launches
  the spell `wildfire` as a `flask-projectile` (a `spell-projectile` whose `tick :before` adds
  `*flask-gravity*`, 14 m/s², its strip a 4-frame tumble) from the right hand along the aim tipped up
  `*flask-loft*`, at `*flask-speed*` (13 m/s). It bursts on whatever it meets as any projectile does: 14
  to 20 fire over `*flask-burst-area*` (2 m) through `burst-spell` (windows break, rime melts, roots
  burn), **the thrower too** (`*self-harming-spells*`, spells.lisp: the burst spares no caster; a death
  to it reads "your own fire", `:own-fire`). It sounds as two clips, the flask smashing (`flask-shatter`, its impact sound) and the fireball's boom (`flask-explosion`, from its `spell-impact`). Water, deep or shallow, puts it out: it is doused
  where it enters (`projectile-doused-p`, `douse-projectile`, spells.lisp: no burst, no fire; the
  flask's method stands a splash with a puff of steam on the surface, `wildfire-splash`, its waterline
  `*splash-waterline*` art pixels under its middle, throws `*splash-droplets*` droplets of the
  `:water` spark ramp, which the water swallows again, and plays `flask-splash`),
  and a burst on a body standing in water or over it lays no fire there (`water-under-p`). Its `spell-impact` lays a **fire patch** (`lay-fire-patch`,
  not into deep water): a skin (`src/skins.lisp`) of kind `:wildfire` (`wildfire-pitch`, splashes of
  burning pitch keyed see-through; `:glow` 1.1, its bright greens glowing unlit and flickering;
  `:wall-height` 1 m), `*flask-patch-radius*` (2 m) for `*flask-patch-time*` (7 s). Every
  `*flask-patch-tick*` (0.5 s, `patch-burn`) it burns every live creature on it `*flask-patch-dps*` (6)
  a second (`burn`, fire resisted, by the thrower: kills and crimes are theirs) and the player
  `*flask-patch-self-share*` (half) of that while their feet are on its floor, and strikes the skins and
  roots under it with fire (`strike-skins`): a rime patch melts, a bloodroot's carpet burns, and a snare
  whose cell burns lets go (`update-snare`; the throw itself also tears the player free, `break-snare`).
  Tongues of green flame (`ground-flame`, the torch's flame turned green, `*flask-patch-flames*` a
  second, pushed out flush against a wall or pillar they would sink into, `flame-spot`: a flat sprite
  half in a wall showed as a vertical sliver), green embers and sparks (the `:wildfire` spark ramp), a flickering green lamp
  (`*wildfire-light*`, made lazily so a loaded patch has one) and the `fire-patch` loop, all dying down
  over its last second (`patch-strength`). A save keeps a flask in flight (a projectile) and the patch
  (its `skin-record`, the burn timers too); its flames are left out (`level-effects`). Imps steal
  them as they do potions (see "The imp"). To try them on the debug level,
  which starts with 5 of each (`*debug-starting-items*`, Q on the flask):
  `(game (use-quickslot *player*))`, `(game (cycle-quickslot *player* 1))` for the scroll, and
  `(game (lay-fire-patch (v+ (feet *player*) (vec 0 0 -4)) (scene +main+)))`.
- `src/inventory.lisp`: the inventory, the hotbar, the quickslot and the panel. `*item-kinds*` says
  what an item is (name, frame in `data/sprites/icons/items`, what it restores, how many fit in a
  stack); a pickup's `:amount` must match its item's, since a level's budget counts it. Potions stack
  5; arcane dust (`:dust`, the forge's, forge.lisp) and gold (`:gold`, the settlement's coin) 999.
  Weapons and spells are items too: `:sword`, `:spear` and `:maul` (`:weapon`, what they put in hand; their
  entries are their templates', `template-item-entry`, weapons.lisp, which `item-property` reads), a stack
  `(:sword 1 #<weapon-item>)` (`make-weapon-stack`; the **weapon item**, weapons.lisp, is that one weapon:
  its template's name and its enchantment, `stack-enchantment`, each weapon its own; `copy-stack` copies
  it), and
  `:rune`, a spell the hands cast, its stack `(:rune 1 spell)` (`stack-spell`; not `:spell`, a save's
  tag for a spell reference); none of them stack. `give-stack` puts one in the first free cell, bound
  to the first free key (`give-rune` makes a rune's). A stack is a list `(kind count)`. **The bag holds
  every item** (the player's `inventory`, `*inventory-size*`, 20 cells); the hotbar and the quickslot
  only point into it, so binding a key frees no room: a hotbar slot (`*hotbar-slots*`, `:hot-1` ..
  `:hot-9`, the player's `hotbar`, `*hotbar-size*` long) holds a stack in the bag (`eq`), the quickslot
  a kind it takes (`quick-kind-p`: a potion, or a consumable with a `:use`, `src/flask.lisp`). A slot is a cell's index, a hotbar slot or `:quick` (`slot-stack`, which shows the
  quickslot as `*quick-view*`, its kind and the bag's total of it, `kind-total`). A drag
  (`move-stack`): between bag cells it moves, merges or swaps, and the keys bound to the stack follow;
  a bag weapon or rune onto a hotbar slot binds that key (`bind-stack`, off any other), a potion or a
  consumable onto Q binds Q; two hotbar slots swap; a hotbar slot or Q dropped anywhere else is unbound. A stack that
  leaves the bag is unbound (`prune-bindings`, from `sync-wanted` every tick, and `destroy-stack`).
  **Off hands**: each hotbar slot whose stack is a rune may also hold an off-hand rune (the player's
  `offhands`, as long as `hotbar`; slots `:off-1` .. `:off-9`, `*offhand-slots*`, `offhand-index`),
  which the right button casts while that slot's rune is in hand (`offhand-spell`; a weapon's slot has
  none, and `prune-bindings` drops one under a slot that no longer holds a rune). A rune is in one
  place at a time, a slot's or an off hand's: binding it moves it (`unbind-stack`, from `bind-stack`
  and `bind-offhand`). It is set only by a drag in the panel: each rune slot shows its off-hand cell,
  small in its top-right corner (`offhand-position`, `offhand-cell-shown-p`, an `offhand-frame`), over
  which a rune binds it and from which a drag unbinds or moves it; in play the cell shows only while
  it holds one. Bag cells mark the key bound to their stack, or with a ' the key whose off hand holds
  it. A save and the stairs keep them as bag cells (`offhand-cells`, after `hotbar-cells`); an older
  save has none. A rune's cell border is its tier's colour (`*tier-colors*`: green stamina, blue mana,
  plain free). A run starts with `give-starting-kit` (player.lisp's `initialize-instance`,
  `reset-player`): `*starting-hotbar*`'s items in the first cells, bound to keys 1 to 3 (sword, fire
  bolt with Absorb Projectiles in its off hand, heal; an entry is a weapon, a spell or a list of a
  slot's and its off hand's, a spell a name or a spec, `kit-entry`, `kit-spell`), slot
  `*starting-slot*` (the sword) in hand; the rest is found (`src/loot.lisp`). The debug level starts
  with `*debug-starting-hotbar*` instead, keys 1 to 9 (sword, bolt with Absorb, spear, nothing (a NIL
  entry: the tornado's rune was there), heal, maul, a stamina projectile "Flame Lance", a mana beam "Fire
  Ray", a stamina "Force Nova"), so the recipes below that use keys 3 and 6 work there, and
  `*debug-starting-items*` in the bag: 5 wildfire flasks and 5 Scrolls of Tornado, Q on the flask. The hotbar draws in
  rows of `*hotbar-columns*` (5) over the bars (`hot-position`; in one row of nine the hands covered the
  last), each slot with its key, the one asked for framed in gold, the others' icons dimmed in play, an
  enchanted weapon's border in its spell's colour. A rune's icon is its **picture**, the same in the
  bag, the hotbar, its off-hand cell, the tooltip and the forge: a stone disc ringed by its
  delivery's frame in its first effect's colours (streaks for a projectile, an arc and arrowhead for a
  seeker, a ray across for a beam, spikes for a nova, a diamond for touch, a double ring for self),
  that effect's glyph in the middle, and a gem on the rim for each further effect, bottom right then
  bottom left (`rune-picture-frames`, sword.lisp). The disc is the icon (`stack-icon`: weapons and
  runes from the weapon icons, `swap-animation` when the strip changes), and `weapon-icon`'s shader
  lays the glyph and gems over it (`set-icon-marks`, from `show-stack-icon`: frames of the same
  strip, empty but for the part, so no entity more). A tornado's rune is its icon alone. A save
  and the stairs keep the hotbar as bag cells (`hotbar-cells`, an accessor in `saved-slots` after
  `inventory`), and `migrate-bindings` brings an older save's held stacks into the bag, and
  `migrate-known-effects` teaches an older save what a run now starts knowing (Absorb). `give-item
  player kind count` puts items onto their stacks, then into empty cells (how many went in), and binds
  an unbound Q to the first potion or consumable; `take-item` takes from the smallest stacks. Q
  (`use-quickslot`) uses one of its kind from the smallest stack: drinks a potion, not at full, or reads a
  scroll or throws a flask (`use-item`, `src/flask.lisp`); at none it stays bound, dimmed, and shows 0.
  The mouse wheel in play (`cycle-quickslot`) binds Q to the next such kind the bag holds. I
  opens the panel (`*game-state*` `:inventory`, frozen as `:map` is), I or Esc closes it. Parts of the
  panel are `inventory-part`s (`hud-shown-p` only in `:inventory`) with a `late-rank`, so its
  see-through back never covers world drawn after it. The quickslot has a row of its own above the
  hotbar (`quick-position`), the panel right above it
  (`panel-box`). The hint (`*inventory-hint*`) is wrapped to the panel's width (`hint-lines`, up to three
  `panel-hints`; `panel-box` grows to hold them) and goes blank while the pointer is on a stack, and a
  tooltip beside it (`update-tooltip`, up and right of the pointer, kept on screen; not while dragging)
  gives it in detail, under the item's picture a screen pixel an art pixel bigger than its cell's
  (`tooltip-icon`, `tooltip-icon-size`), its name beside it, one line each in `stack-details`, wrapped to `*tooltip-width*` (`wrap-text`,
  hud.lisp) up to `*tooltip-lines*`: a rune's delivery, cost and every effect (`spell-lines`,
  `effect-lines`: magnitude, time, area, an element's chill or stagger); a weapon's damage, reach,
  swing time and its enchantment (`enchantment-lines`; the sword's shield too); a potion's restore,
  this stack and the bag's total; dust's and gold's use (`:about`). A rune's says what it costs ("39
  SP/cast"; not why it is of its tier, which the forge's gauge shows) and whether it overcharges. Its parts are `tooltip-part`s with
  the highest `late-rank`s, at depths in front of the hotbar's and quickslot's labels (which sit at
  -0.08 for it). A new item is an `*item-kinds*` entry and a frame in `tools/draw_item_icons.py`
  (potions, dust, gold, the reliquary, the scroll and flask, the jobs' items), then
  `tools/restyle.py --house data/sprites/icons/items.png`, which leaves the existing frames as they were. To try it: `(game (give-item *player* :health-potion 3))` and `(game
  (open-inventory))`; `tools/hd status` shows the hotbar (the slot asked for starred), the quickslot
  and the bag.
- `src/status-icons.lisp` (after inventory.lisp, whose cell size it shares): the player's statuses
  as a row of icons in the top-left corner, under the frame counter while it shows. One cell per
  status in `*status-order*` (damage, slow, heal, ward; one of each kind at most, so four cells,
  and a fifth, `:bless`, for the priest's blessing, which isn't a status but shows as one, from
  the player's `blessed` over `*bless-time*`, a sixth, `:snare`, while a
  bloodroot's roots close on or hold the player, from their `snare`, and a seventh, first in the row,
  `:chill`, the Winter Crone's freeze meter, its number the chill and, blinking, the seconds left
  frozen; the unneeded ones not drawn), like a hotbar slot: its border and time bar in the status's colour
  (`*status-colors*`, by element for damage), its icon (`*status-icon-frames*`, a frame of
  `data/sprites/icons/statuses`, drawn by `tools/draw_status_icons.py data/sprites/icons/statuses`, then `tools/restyle.py --house data/sprites/icons/statuses.png`:
  burn, frost, shock, regen, slow, ward, bless, snare, chill), the seconds left (a ward's points instead, which run out
  first) over the bottom-right corner, re-uploaded only when they change, and a bar along the
  bottom for `left` over `duration`. In its last `*status-warn-time*` (3 s) the icon blinks. An
  instant heal or ward-less spell leaves no status and so no icon; its flash is the feedback.
  To look at them: `(game (afflict *player* :ward 12 20.0) (afflict *player* :slow 30 6.0))`.
- `src/hud.lisp`: HP, mana and stamina (SP) bars in the lower-left corner, an AIR bar over them while
  breath is short (`breath-element`; `hud-top` moves up a row with it), and the red pain flash over
  the view (`pain-flash`, from the player's `pain`). HUD pieces are `hud-element`
  entities drawn in pixel coordinates (origin bottom left) at the near plane, in the HUD pass at
  the window's size whatever the render scale (see "Passes" under "Per-frame code"); place them
  on whole pixels, since a half-pixel position drops an edge row. Overlapping elements
  take a depth in `place` (below 0 is further back). `hud-top` is where the bars end.
  **What a bar lost** stays drawn as a trail in its ramp's palest tone (`*health-trail-color*` and
  the rest, flat, from the palette) for `*bar-trail-hold*` (0.4 s), then drains to the value at
  `*bar-trail-drain*` (0.6 of the bar a second), a whole art pixel at a time (`update-bar-trail`,
  the shader's `trail_fraction`, rounded as the fill is). It is kept in points, so the trainer
  raising a maximum is no loss. Only a drop of `*bar-trail-least*` (1 point) in one tick holds it,
  and a second one during the hold or the drain holds it again from where it is: running, the
  maul's charge, an overcharge and an Absorb lose less a tick and the drain keeps up, so steady
  spending shows none, and breath never trails. A gain draws none and cuts it back. It holds and
  drains only in `:playing`. **A refusal for want of mana or stamina** blinks what is left of that
  bar (at least its first art pixel, so an empty bar blinks too) in the same tone, flat, three times (`refuse-for-want`, player.lisp: the player's `mana-blink` and
  `stamina-blink`, `*bar-blink-time*`; the shader's `blink`), once however many ticks it is refused
  in a row (`*refusal-quiet*`): a cast that can't be paid (`player-cast`, with `:cast-fizzle`), a
  beam's pulse or a held Absorb run dry, an overcharge or the maul's charge that can't grow, a jump,
  the maul's press, a sweep or an earthshake (with `:refused`), and the shield giving way for want of
  stamina (`hurt-player`). Other `hud-bar`s (the boss's) draw neither. Not saved. To see them:
  `(game (hurt-player *player* 25 (v+ (feet *player*) (vec 0 0 -2)) :by :lava :shove nil))`, and
  `(game (refuse-for-want *player* :mana))`.
  `hud-shown-p` decides whether an element draws (by default, not on the main menu). The
  frame counter (`fps-display`) sits in the upper-left corner while `*show-fps*` is on,
  on every screen, counting frames in its render and updating every `*fps-interval*`.
  The hands, like the
  sword, draw at `*weapon-depth*` (hands.lisp), behind every HUD element. The player's statuses are icons (`src/status-icons.lisp`),
  and a ward, the priest's blessing and healing over time also show as **veils** at the screen's
  edges (`status-veil`, one each, `update-veils`): a ward's honeycomb along the left and right
  edges, the blessing's rays in the corners (blinking over its last `*veil-warn-time*`), healing's
  motes rising along the bottom, chill's frost crystals along all four edges, deeper as it builds and
  glassed over (its flared tile, held) while the player is frozen, each `*veil-band*` deep and fading inward in four steps, faint at
  rest and flaring for `*veil-flare-time*` when the effect acts (`flare-veil`: from `absorb-ward`,
  `hurt-player`'s blessing and the heal tick). They are tiles of `data/sprites/veils/veils.png`,
  drawn by `tools/draw_status_veils.py data/sprites/veils`, repeated by the fragment shader at the
  HUD's art pixel size. To see them: `(game (afflict *player* :ward 20 30.0) (afflict *player* :heal 2
  20.0) (setf (blessed *player*) 100.0))`. **Damage shows its direction**: a blow lays a band of the
  veils' pain tile (frames 6 and 7, blood red cracked with veins) on the screen's edge facing where it
  came from (`pain-veil`, `note-pain` from `hurt-player`'s FROM), along a rounded oval: its inner
  edge touches the middle of each side and curves a little further in at the corners (`*pain-oval*`,
  its exponent, 3: at 2, a true oval as the low-health vignette's, the corners of a 16:9 screen
  were big wedges and the bands read too large). The edge is a compass, ahead up and
  behind down as on the automap: each edge art pixel's angle round the middle is set against the
  source's bearing from where the player faces now (`pain-bearing`), so the band slides up as they
  turn to it; full within `*pain-arc*`, thinning and fading in steps to nothing at `*pain-arc-end*`,
  so a corner fills only for a blow from that quarter. Up to four at once (`*pain-hits*`, a source within `*pain-merge*` renewing
  its band), each deeper and stronger with the damage (`*pain-band*`, `*pain-band-alpha*` over
  `*pain-band-damage*`), at least `*pain-unseen-strength*` when the source is out of view, flared
  for `*pain-band-flare*` and gone after `*pain-band-time*` of the world running (they hold through
  hit-stop and the death fall). A FROM within `*pain-near*` across of the feet has no band: so harm
  from underfoot or with no direction (burns, lava, drowning, crashes, the firestorm and the wildfire
  patch) passes the player's feet. A blow with a band flashes the view only `*pain-flash-least*` of
  `*pain-color*`'s 0.4 at 8 damage or less, whole at 25 (`*pain-flash-damage*`, `*pain-peak*`); the
  killing blow and harm with no band flash whole. To see one: `(game (hurt-player *player* 10 (v+
  (feet *player*) (vec 0 0 3)) :shove NIL))`, a blow from behind at yaw 0. Gold has
  no label of its own: it is stacks in the bag.
  `show-message` puts a line across the view for `*message-time*` (a glyph's, kill gold the bag
  had no room for, the watch's warnings; `hud-say` formats one), and `*interact-prompt*` under it says what E does with
  what the player looks at or stands at (`prompt-line`; a new string only when it changes, so the
  tick tells by EQ). A pickup of a
  counted item (dust's pile, gold's, a kill's gold) puts "+25 arcane dust" just above
  the crosshair for `*pickup-note-time*` (`note-pickup`, the `pickup-banner`; the item's `:note`,
  else its name), pickups of one kind in quick succession adding up.
- `src/low-health.lisp` (after hud.lisp): the low-health warning. At or under `*low-health-on*`
  (a quarter) of the player's `max-health` (so it follows the trainer's raises), and until health is
  back over `*low-health-off*` (0.30, so a few points healed at the line don't flicker it), a
  `heart-veil` beats: a first-person `heartbeat` one-shot every `beat-interval`, 0.85 s (about 70 a
  minute) at the line to `*heartbeat-fast*` 0.42 at 1 health, louder as it falls
  (`*heartbeat-volume*` to `*heartbeat-loud*`). One-shots timed by the code, not a loop, since a
  loop's tempo is its file's. On each beat the screen's edges swell: drawn as the status veils are
  (hud.lisp), a whole-screen quad whose shader lays a 64 px tile (`data/sprites/veils/heart.png`,
  `tools/draw_heart_veil.py data/sprites/veils`: mottled clotted blood and veins in the palette's
  darkest reds, solid, so it darkens rather than glows; a second tile for the beat) in an oval round the
  view: measured from the centre over the screen's half-size, 1 at each side's middle and 1.41 at a
  corner, so past `*heart-inner*` (0.98) it barely reaches the sides' middles and reaches furthest in
  at the corners, in whole HUD art pixels and four steps of fade over `*heart-soft*`. Its reach
  (`*heart-inner*` to `*heart-inner-deep*`, less `*heart-inner-beat*` at a peak) and opacity grow with severity (`*low-health*`, 0 at the
  line, 1 at 1 health), and `heart-swell` peaks on the clip's two thumps (`*heart-dub*` apart, so
  the clip's take must keep its first thump at its start: `start=` in its pick). Its `late-rank` is
  -0.5, so the veils, flashes and bars draw over it. The music dips to `*low-health-music*` (0.7,
  `music-target`, music.lisp) meanwhile. It runs only in `:playing` (`low-health-p`): the pause, the
  map, the inventory, death and victory stop it, and a heal over the line fades it over
  `*heart-fade-out*`. Settings' Low health warning (`*low-health-warning*`, saved) turns it all off.
  Nothing saved: health says whether it is on. Its tick allocates nothing. To see it: `(game (setf
  (health *player*) 10))`.
- `src/menu.lisp`: the main menu and the Esc pause menu, built with Alloy (Trial's UI
  toolkit) in their own pass, which draws only while a panel is up, laid over the game by the
  HUD pass (`menu-overlay`, main.lisp). Their font is Jersey 15
  (OFL, `data/fonts/`, `*menu-font*`): the menu pass answers Alloy's `:default` request, which is
  Arial in Alloy, with its MSDF atlas, and the build's `hexmaw-fonts` hook (dist.lisp) deletes the
  Arial atlas Trial and Alloy copy in. Alloy scales a font by its baseline, so Jersey 15 draws
  about 1.24 times as wide as Arial did at a size. Text is measured from the atlas's advances
  (`menu-text-width`: an advance × size ÷ base × 32/35, as Alloy's MSDF renderer lays it out, exact to
  the pixel; `wrap-to-width`, `fit-to-width`, `text-height`, menu.lisp), which the forge and the
  dialogue use; nothing counts characters. To make the atlas again from the TTF:
  `tools/hd '(org.shirakumo.alloy.renderers.opengl.msdf::cache-font (data-path "fonts/Jersey15.ttf") :cache-file (data-path "fonts/Jersey15.json"))'`.
  `*game-state*`
  (`:title`, `:playing`, `:paused`, `:map`, `:inventory`, `:talk`, `:forge`, `:forging`, `:dead`, `:victory`, defined in creature.lisp) decides which is up;
  anything but `:playing` makes `frozen-p` true, which stops everything that moves.
  Transitions: `start-game` and `start-debug-level` (both `start-level`: set `*level*`
  to `:generated` or `:test`, put the loading screen up (`:loading`) for
  `*loading-frames*` ticks, then rebuild the scene; `*new-run*` tells `setup-scene` to put
  the new player at the spawn point, fresh, and start play), `descend` (the next level of the run:
  the same loading screen and rebuild, by `load-level`, see "A run"), `pause-game`, `resume-game`, `show-title`,
  `exit-to-title` (back to the main menu saving nothing, with the level put back in place by
  `reset-run`, no scene rebuild: the death and victory screens' exit, and the pause menu's where
  the run has no save), `save-and-exit` (the pause menu's Save and exit: `save-run`, then
  `exit-to-title`; if saving fails it stays paused, titled "Saving failed", with Exit without
  saving offered), `continue-game` and `load-run` (`load-game`, save.lisp) and `exit-game` (quits;
  main menu only).
  Zero health on a generated level sets `:dead` (`player-dies`, player.lisp; every other level
  still queues `reset-run`): the world freezes, the pain flash holds, and `fall-dead` drops the
  eye to `*death-eye-height*`, rolls the view (`*death-roll*`, the player's `project-view`) and
  sinks the weapons. After `*death-panel-delay*` the `death-screen` comes up with the mouse
  released: `death-stats` (killed by, time survived, monsters slain, areas explored, damage
  taken, the seed) and one button, back to the main menu: death ends the run, and its save went
  with the killing blow (`delete-run-save`). Esc does nothing there.
  `hurt-player`'s `:by` says what killed the player (a creature, named as it kills them by `killer-phrase`:
  a named boss by its name and title, "Miredam, Mother Root", any other by its kind, "an elite gale wraith"; `:lava`,
  `:drowning`, `:tornado`): a new source of damage passes it. `run-time` and `damage-taken` are saved.
  Killing the boss sets `:victory` (`win-run`, boss.lisp) and the `victory-screen` comes up:
  `victory-stats` (the boss slain, then `run-stat-lines`, the rows it shares with the death
  screen) over the `victory` splash, and the same button back. Both columns are `*run-screen-width*` (560) wide: the longest
  killer beside its label, "Threngorn, Archnecromancer", needs about 520. Esc does nothing there.
  A new menu is a `menu-panel` subclass with `panel-title` and `panel-buttons` (the
  loading screen is one with no buttons). A `panel-buttons` row is `(label action)`, a
  button, `(label :toggle variable)`, a checkbox (`menu-toggle`) that sets that special
  variable, or `(label :slider variable)`, a slider from 0 to 1 (`menu-slider`: the whole row,
  filled from the left, the percentage at its right, `*menu-slider-step*` a key or wheel notch);
  an action may also be a closure. `(:pair (label action [class]) (label action [class]))` is a
  button with a narrow one at its right (`panel-pair`, `*menu-side-button-width*`). Hovering a row gives it the keyboard focus, so
  one row is lit at a time. `panel-width` is the column's width (`*menu-width*`; Load
  game's is wider, for its labels). `panel-lines` adds `(label value)` rows of text
  between the title and the buttons (`menu-stat`, `*menu-stat-height*`; the death screen's stats).
  **A panel's column is never sized from its rows.** Alloy sends a pointer event only to the
  children of a layout that contains it, so a row hanging out of its column is drawn but can't be
  clicked, and text measures taller than any guess (Jersey 15 at 20 is 35 px, at 32 is 55): the
  old guessed height left the death screen's button 7 px of its 48 to click. So
  `panel-backdrop` gives the column (`panel-column`, a `menu-column`) the screen's whole height,
  and the column lays its rows in it at their real sizes: centred, or from `panel-top` down as far
  as they leave room, so a panel too tall for its top rises instead of hanging off the screen
  (Settings over the main menu at 1280 × 720). The forge's two columns share one grid row as tall
  as the taller, centred so. After changing a panel, open it and run `tools/hd '(game (menu-layout-problems))'`
  (every element sticking out of its parent, and how much of a row can still be clicked) and
  `tools/hd '(game (menu-click-problems))'` (the pointer moved over a 5 × 3 grid on each row,
  through the menu pass, and the points Alloy doesn't call that row hovered at); NIL from both
  means every row clicks wherever it is drawn. Check at 1280 × 720 and at a bigger window, where
  Alloy's scale changes (`(game (trial:resize *context* 1920 1080))`: 1.25 from 1920 px across).
  **The menu pass owns the mouse cursor, not Alloy.** Alloy set the hand on every move over a
  button and then, since nothing in it takes a pointer move, the arrow, so the cursor flickered
  while the mouse moved. `menu-ui` drops Alloy's sets (`(setf alloy:cursor)`), and after each move
  `set-menu-cursor` makes it the hand over any row (`menu-focusable`, sliders and toggles too) and
  the arrow elsewhere, only when that changes; hiding the last panel puts the arrow back. The third
  check, `tools/hd '(game (menu-cursor-problems))'`, moves the pointer over the same grid and off
  the rows after each, records every cursor set (`*cursor-trace*`), and lists the moves that set it
  other than once on entering or leaving a row; NIL when it is right. All three look at boxes, not
  text, so a fourth, `tools/hd '(game (menu-text-problems))'`, looks at every text as Alloy laid it
  out (a value set since the last frame first reaching its shapes): wider than its box (cut off),
  taller than it by more than a line's spare room (drawn over its neighbours or, much taller, not
  at all), or a row's left label and right value running into each other. Look at a screenshot with
  the longest text too.
  Settings (`open-settings`, on both menus) covers the menu it came from while
  `*settings-open*` is true; Back or Esc (`close-settings`, which writes the settings file)
  returns to it. It has Fullscreen (`*fullscreen*`), Render scale (`*render-scale-setting*`: the
  world drawn at a whole fraction of the window, full to a quarter, `render-divisor`), Mouse sensitivity
  (`*mouse-sensitivity-setting*`, shown as `sensitivity-text` writes it), Music and Sound
  volume (`*music-volume*`, `*sound-volume*`, music.lisp), Screen shake (`*screen-shake*`, player.lisp), Low health
  warning (`*low-health-warning*`, low-health.lisp), Show FPS (`*show-fps*`), Controls
  (`open-controls`) and, in a debug version (`*debug-version*`), Debug minimap (`*map-debug*`:
  the automap shows every block, creature markers and block names, not kept in the file).
  The rows' variables are in `src/settings.lisp`. A toggle or slider row calls
  `setting-changed` with its variable after each change (Fullscreen's method switches the
  window), and a slider row's optional fourth element is a function writing its value
  (`describe`; a percentage without). The main menu's Debug level and Boss fight are also debug-version only.
  The main menu is Continue (the run played last, while any can be loaded) and Load game while any
  run has a save, New game always, Settings and Exit game; the pause menu Resume game, Settings and Save and exit (Exit to main
  menu for a run with no save). Load game covers the main menu while `*load-menu-open*`: a row per
  save (`save-label`) with Delete at its right, greyed (`menu-muted-button`) if it can't be loaded,
  the one played last first, `*load-page-rows*` (6) a page with Previous and
  Next (`*load-page*`, `show-load-page`), and Back or Esc (`close-load-menu`). Two `save-question`s
  cover it: `refused-menu` while `*load-refused*` (why it can't be loaded: Keep it, Delete save) and
  `delete-menu` while `*delete-target*` (Delete run, Cancel; titled Deleting failed if it did), Esc
  keeping or cancelling. **No double click deletes**: a question's column stays clear of the list's
  Deletes (so under 480 wide), and both questions about a save have as many lines, so Cancel is
  where Delete save was; keep it so. The panels read the
  saves as they are made, so after changing the files set `*menu-refresh*`. See `src/save.lisp`.
  `panel-splash` names a picture in `data/splash/` to cover the screen with (the main
  menu's `title`, the loading screen's `loading`, the death screen's `death`, the victory screen's `victory`, and Settings' over the main menu; see
  "Splash screens" below); NIL, the pause menu's, dims the game behind it instead. `panel-top` places the menu from the top
  of the screen (T, the default, centres it; the main menu's `*title-menu-top*` puts it
  in the maw's throat, under the upper fangs of its splash).
- `src/settings.lisp` (after forge.lisp, whose row helpers it uses): the settings file and the
  Controls screen. **The settings file** is `settings.lisp` in the user directory
  (`settings-file`: `$XDG_DATA_HOME/hexmaw/`, `%LOCALAPPDATA%\hexmaw\` on Windows; every
  checkout and the build share it, unlike the saves), a plist written
  by `save-settings-file` (on closing Settings or Controls, after each rebinding or reset) and
  read by `load-settings-file`, which `launch` (main.lisp) calls before the window opens. It
  keeps `*settings-variables*` (fullscreen, mouse sensitivity, the volumes, screen shake, Show FPS; a new
  setting is a `defvar` there and a row in `settings-menu`) and `:bindings`. A value of the wrong
  kind is ignored with a warning, an action the file doesn't name keeps its default
  (`merge-bindings`), and a file that can't be read leaves the defaults. Trial's own settings file
  isn't used: every Trial game shares it. **Fullscreen** (`apply-fullscreen`) is Trial's `show`
  on the context: the monitor's own resolution, or a `*window-size*` window. The window always
  opens as a window and goes fullscreen once it is up (`main`'s `initialize-instance`); a resize
  has the menu controller make the panel again, since Alloy left its rows uneven.
  **Mouse sensitivity** (`mouse-sensitivity`, what the player's `mouse-move` turns a pixel) is
  `*mouse-sensitivity*` times `*mouse-sensitivity-span*` (4) to the power of 2u − 1, u the
  slider: ¼× to 4×, 1× at the middle. **Controls** (`controls-menu`, while `*controls-open*`,
  over Settings; Back or Esc, `close-controls`) has a page of `*controls-pages*` at a time, two
  columns of `binding-row`s, a note line and Reset to defaults (`reset-controls`). A click on a
  row queues `begin-capture`, so `*capturing*` (input.lisp) holds the action; the next key or
  mouse press reaches `capture-input` (from the menu controller's `key-press` and
  `mouse-press`), which binds it (`rebind`; the note says what was taken from what) or, for Esc,
  cancels. `*capturing*` stays `:done` until every input is let go (`update-capture`, from the
  controller's tick): meanwhile `input-action` answers NIL and the panel's buttons ignore
  clicks, so the press bound does nothing else. To drive it: `(game (open-settings)
  (open-controls) (begin-capture :jump))`, then `(game (issue (scene +main+) 'key-press :key :q))`.
- `src/music.lisp`: music, through Harmony (`trial-harmony`; `main` is its `main`, which starts
  the sound server: PulseAudio here). In play the `music-director` (entered by `add-music` in
  `setup-scene`, which stages every track's voice) plays the level's playlist at random
  (`music-playlist`, from `*music-moods*`: the five exploration and seven combat loops, assets
  `music-explore-1` to `-5`, `music-combat-1` to `-7`, `data/music/<name>.ogg`, on Harmony's
  `:music` mixer; exploration only in the settlement, combat only on a run's level with the
  boss's arena, both elsewhere, the debug level too), crossfading over `*music-fade-time*` to
  another (`pick-track`, from `*music-random*`, never the one playing) every `*music-track-time*`
  (3 min) of play. From a boss's gate dropping its theme plays instead (`boss-music`): one of
  `*boss-themes*`, three generated (see "Sound and music"), picked once a fight and held through it
  (`boss-theme`, the arena's `arena-theme`: from the run's seed on a run's level, so a load plays the same,
  at random on the debug level), its first half (`music-boss-1`) and from its turn at half health its
  enraged half (`music-boss-1-rage`), crossfading, at `*boss-music-gain*` (1.4, `track-gain`: levelled alike, they
  sounded quieter in the game than the combat loops); silence once it is dead, until the victory screen's;
  each starting from the top. `*screen-music*` gives the main menu `music-title` (composed, see "Sound and
  music"), the death screen `music-death` (the first explore-2, a drone) and the victory screen
  combat-4; a screen's track starts from the top whenever its screen comes up (`restart-track`,
  which seeks in the mixing thread). `music-wanted` says which track the game state wants and
  `music-target` how loud: `*music-pause-volume*` under the pause menu, silent on the loading
  screen, full everywhere else. A playlist track faded out pauses and picks up there when it comes
  round again. (Music that followed the fighting, combat while a monster hunted the player, was
  dropped: monsters notice and lose the player every few seconds, so it swapped back and forth.)
  `*music-volume*` and `*sound-volume*` (Settings, saved) set the `:music` and the `:effect` and
  `:speech` mixers' volumes (`apply-volumes`), the music's times `*music-scale*` (0.4,
  `music-mixer-volume`): at full the tracks drowned the effects, so the default slider (0.5) plays
  them 14 dB down. A settings file before version 2 held the mixer's volume; `migrate-music-volume`
  divides a chosen one by the scale and leaves the old default 0.5 to mean the new, quieter one. **Every track is
  started once and then only paused and unpaused** (`connected-voice`, `*connected-voices*`, which
  outlives rebuilds; `harmony:paused-p` is a flag on the voice's unpacker: paused, its source stops
  decoding and it outputs silence). Never `harmony:stop` and `play` again: `play` only queues the
  voice's connection for the mixing thread, while `stop` decides on the game thread, from whether
  it is connected yet, to do nothing. A rebuild that picked a fresh exploration track and then hit a
  fight at once stopped it before it was connected, and its next start left it silent for good,
  though it read as playing and its position advanced. To check what really reaches the speakers,
  record the game's own PulseAudio stream: `parec --monitor-stream=<its sink-input index>` (`pactl
  list sink-inputs`, application name `trial`). An error in Harmony's mixing thread doesn't reach the
  runtime-error guard: it waits in the debugger (seen in `./run.sh`'s output), the queue stops, and
  every later start, stop and `harmony:with-server :synchronize T` hangs (connecting a stereo voice
  to the `:effect` mixer, a space mixer, does it).
  To watch it, `(levels (node :music-director (scene +main+)))`, `(current ...)` and `(wanted ...)`. See "Sound and
  music".
- `src/audio.lisp` (before sound.lisp): which output the sound plays through, and on Linux an ALSA
  output of the game's own; see "Sound output on Linux" under "Standalone build".
- `src/sound.lisp`: sound effects, through Harmony like the music. `audio/sfx.md` lists every
  sound the game needs and where its hook goes. `(play-sound :clip at)` plays a one-shot at a
  vec (positional clips; without AT, at the listener) or unplaced (first-person clips);
  `start-loop` holds a loop's voice, `move-loop` moves it each tick (allocating nothing) and
  `stop-loop` gives it back, returning NIL for the holder's slot: a projectile, circle, vortex,
  sign or channel keeps its loop in a slot and stops it in its `leave :after`. `cut-sound` silences a one-shot
  `play-sound` returned (the maul's cry, `charge-voice`, cut as its blow comes down). Clips are
  keywords from `data/sfx/index.lisp`; a clip not made yet plays nothing. Each clip keeps
  voices of its own (Trial's sound assets play one copy at a time): `*sfx-voices*` per file,
  taken in turn, the oldest cut short when all are busy, and `*loop-voices*` per loop, made
  once by `add-sounds` (from `setup-scene`) and kept in `*sounds*` across rebuilds;
  `(reload-sounds)` then a reset picks up re-made files. Freeing voices (`free-voices`) frees
  their unpackers too: Harmony keeps a freed voice's for the next voice made, ended and still
  paused if it was, and a clip swapped in on those (after its paused loop or a cut cry was freed)
  played nothing until it was swapped in again. **The game thread never touches a
  voice's connection**: `play-sound` pushes a request, and the `sound-director`'s tick hands
  Harmony's mixing thread one function, `sound-frame`, that starts them, moves the listener
  (`*listener-location*`, the player's eye) and the loops, and pauses the loops whenever
  `*game-state*` isn't `:playing` (not under hit-stop). Harmony's queue holds 64 jobs, and an
  error in its thread stops all sound for good, so `sound-frame` keeps its errors in
  `*sound-error*`. The space mixer's axes are the other hand to the game's, so `copy-into`
  mirrors Z (checked by recording: a sound on the player's left plays in the left channel);
  a positional sound is at full volume within `*sound-min-distance*` (4 m) and then fades as
  (distance / min)^-`*sound-rolloff*` (0.75: 4.5 dB a doubling; at 1 and 2 m, as it was, sounds
  were barely heard across a room), no quieter past `*sound-max-distance*` (50 m). A big sound keeps
  full volume further out (`*clip-min-distances*`: the tornado and the ogre's leap roar 12 m, its
  landing, the firestorm's roar and the wildfire flask's smash 10, its explosion 12, the ogre's footsteps, the blizzard and the forging's clips 8 (the forge's maw 6), a boss's omen cues, its break, its enrage roar and its room's turn 16, so they carry across its arena over the combat music, and the Thunder Ring's thunderclap 20). `tune-voice` sets them on a voice as it connects;
  `(game (retune-sounds))` re-tunes those connected already after a change.
  **That distance is the way to the sound through the doorways** (`src/hearing.lisp`): a voice
  keeps its `source` and is placed where it is heard from (`hear-voice`: `location`, `gain`,
  `cutoff`), a one-shot once as it starts (nothing plays with no way under 50 m), a held loop every
  tick (`hear-loops`; round a corner its side eased over `*hearing-ease*`, since two ways round a
  ring as long flip it). Ambient loops pick their nearest sources by the way and fade out over the last quarter
  of their reach (`*ambience-fade-from*`). Each positional voice is made with a low-pass for the
  muffling (`tone-voice`, in the mixing thread), and libmixed has traps there: its biquad filters
  at twice the frequency given; given from a quarter to under a half of the sample rate it is
  unstable, and the float overflow would end the mixing thread (`filter-frequency` keeps out of
  it); it glides to a new cutoff over about a second and from silence until `mixed:start`; and on
  silence it sticks in denormals, so it is bypassed while its voice is silent (`rest-filter`).
  **Never give a voice a volume of exactly 0**: libmixed takes a new volume where the output
  crosses zero, so a resampled (44.1 kHz) voice at 0 stays silent for good (`sent-volume` floors
  it at `*silent-volume*`, -80 dB; the room tone died so after a dive). A source behind the
  listener has its right channel inverted by the space mixer: sum left and right as power, not as
  samples, when measuring a recording.
  A creature's clips are its template's `:sounds` and its abilities' `:sound` (monster.lisp; `creature-noise` plays one),
  a spell's `*spell-sounds*` (spells.lisp), a weapon's its template's `:sounds` and its blows' `:sound` (`weapon-sound`, sword.lisp).
  `hold-loop`, called every tick, keeps a holder's loop in a slot while it is wanted (the
  player's slide on ice, the water and the wind, a creature floundering, the boss's ward).
  The player's footsteps and strokes are `body-sounds` (player.lisp); the torches', lava's and
  water's loops and the room tone are `update-ambience` (liquids.lisp, `*ambient-sources*`),
  holding `ambient-voice`s on the nearest few sources. `audio/sfx.md` says where each clip
  plays and how the hooks differ from its tables.
  To hear one: `tools/hd '(game (play-sound :imp-pain (v+ (location *player*) (vec -3 0 0))))'`.
  To find which sound misbehaves, `tools/hd '(game (mute :ambience))'` silences a clip or a group of
  `*sound-groups*` (`:music`, `:effects` for every clip), loops already playing too, and `(unmute)`
  brings everything back.
- `src/hands.lisp`: the first-person casting hands, the weapons' steel gauntlets with fire burning
  behind the fingers, sunk Hexen-style below the bottom edge (idle loop, cast, walking sway). Each
  frame is both hands, drawn at `sword-scale` like the weapons and placed by its aim (`*hands-aim*`,
  the pictures' middle) on the screen's middle; each hand is its own entity drawing its half
  (`hands-split`), `*hands-spread*` (28) art pixels out from the middle, closing up for the frames
  where the fire joins between them (`*hands-together*`: the gather, the fireball held, the release,
  the Absorb void, the ward's honeycomb). The cast's release frame is timed to `*cast-release*`.
  **Motifs** (`*hand-motifs*`, `hand-motif`): a spell cast on yourself shows its own magic, never fire,
  by its first effect. **Absorb**: at rest a small black void in each palm ringed in pale blue; held,
  a void as big as a head between the hands, streaks of light spiralling into it (its `:stance`).
  **Healing**: at rest a band of pale green light running up ribbons round the forearms; cast, the
  ribbons unwind and rise, wrap the forearms tight as it lands, then come apart into motes. **Ward**:
  at rest three gold hexagons over each palm, one above two, each bold in turn; cast, the hands push
  forward, gold lines join the fingertips into a honeycomb pane as it lands, which breaks up. Everything else is **fire**: its idle flicker and the attack's cast. Each
  motif has an idle loop (`:idle`, 4 frames, the ward's 3, `*hands-idle-time*` a frame), a cast (`:cast`, `:cast-frames`,
  `:release`) and Absorb its stance. Each hand shows its own rune's idle (`hand-idle-spell`: the left
  the slot's, cast with the left button, the right its off hand's, cast with the right), so a hand of
  fire and a hand of void sit side by side; a cast or a held spell takes both (`last-cast`,
  `cast-position`, `hands-frame`). A held beam lowers them (`channel-ease`, `*channel-hands-drop*`)
  round the cupped frames, and an overcharge holds the cupped fireball (`*overcharge-hands-frames*`),
  trembling at full (`*overcharge-tremble-rate*`). Each hand's fire takes the look of its spell
  (`hand-look-spell`). A look's strip is `*hand-looks*`, by `spell-look`: a tornado's `:storm`, else
  its effects', one strip per look, each the fire strip recoloured, `tools/recolor_strip.py
  data/sprites/hands/hands data/sprites/hands/<look> --hue H` (storm 268, frost 205, shock 58
  `--saturation 0.65`, drain 345, arcane 295); healing, ward and Absorb, which show no fire, take the
  strip as drawn. Then
  `tools/restyle.py --palette art/style/palette.txt data/sprites/hands/<look>.png`; `add-hands`
  preloads them all, since `swap-animation` changes the strip mid-game. The recipes (the hotbar's
  defaults) work as before: `(select-weapon *player* :1)` is hotbar key 1, the sword at the start.
- `src/weapons.lisp` (before hands.lisp): what a weapon is. A **template** (`weapon-template`,
  `define-weapon`, registered by name in `*weapon-templates*`, a `defvar` plist in definition order:
  `find-weapon`, `weapon-templates`) is a kind of weapon: its name (a keyword, also its item kind and
  the player's `weapon` while in hand), `:title`, `:icon`, `:strip` and `:frames` (where its strip's
  idle loop, swing, alternate blow, jolt and charge start), `:aim`, `:sounds` (`:draw`), `:loot` and
  `:loot-strip`, `:forge-noun`, and its moves: `:swing` (the left button), `:alternate` (a press of
  the right button) and `:guard` (a guard's name, held up with the right button). A move is a
  **blow** (`blow` and its subclasses `thrust`, `charged-blow`, `bash`, `sweep`, `earthshake`: frame
  times, hit frame and the cached `blow-hit-time`, reach, arc, damage, knockback, pain bonus,
  stamina, sound, speed, `:wall` (what a wall strike throws) and `:tip` (where its weapon strikes on
  screen), and its class's own numbers). A **guard** (`guard-template`, `define-guard`, `find-guard`:
  the shield) has its strip, raise time and frames, margin, sound and `:bash` blow.
  `swing-blow` and `second-blow` (the alternate, else the guard's bash: what runs on `bash-time`)
  take a template's name. Every holder keeps the name and looks the template up, and a redefinition
  replaces the template in its place, so reloading a weapon's file updates the one in hand. Nothing
  in a definition is evaluated. The hands are a template too (`hands-template`, hands.lisp): both
  buttons cast, and their frames follow the spell in them, not the template. A **weapon item**
  (`weapon-item`: its template's name and its enchantment) is one weapon the player owns, the third
  element of its bag stack (inventory.lisp).
  **Adding a weapon** is a file with its `define-fx-animation` strip and a `define-weapon`, in
  `hexmaw.asd` after maul.lisp, reusing the blow classes: a halberd that thrusts and sweeps is
  `:swing (thrust ...)` and `:alternate (sweep ...)` with its own numbers, `:frames`, `:aim`, `:icon`
  (a frame in `tools/draw_weapon_icons.py`), `:loot-strip` (a sprite in `tools/draw_loot.py`),
  `:forge-noun` and `:loot T`. Its sprite, item, tooltip, loot, forge name, sounds, wall strikes,
  hotbar icon and saves follow from the template. A new kind of move is a `blow` subclass with
  methods on `start-blow`, `swing-strike` and `swing-miss` (as a swing) or `bash-strike` (as a
  second blow), `blow-frame` if it draws other frames, and `blow-lines` or `second-blow-lines`.
- `src/sword.lisp` also has **enchantments**: a weapon's spell (a sword's or spear's its own stack's,
  `stack-enchantment`, so two swords differ; the shield's in the player's `enchantments` plist under
  `:shield`; `weapon-spell` asks for the one in hand, `held-weapon-stack`; made at the forge or found,
  `src/loot.lisp`; `migrate-weapon-items` gives an older save's `(:sword 1)` or `(:sword 1 spell)` its
  weapon item (`stack-item`), and `migrate-enchantments` moves an even older save's `:sword`/`:spear`
  entries onto the bag's first such weapon, after a load and the stairs) goes with every blow of it that lands
  (`enchant-strike`, from `swing-hit` and the bash), for `enchant-cost` mana (`*enchant-cost-scale*`
  of the spell's power, `spell-power`) out of the pool; with too little left the blow is plain, and a miss costs
  nothing. Its self effects land on the player. The weapon's border on the hotbar and in the bag takes
  the spell's colour, dimmed while mana can't pay (`weapon-enchantment`, `spell-tint`), and so does its
  sprite on screen: `weapon-sprite` (and so the shield's) is a `rim-glow` (monster.lisp), whose rim
  `rim-weapon`'s enchantment colours each tick, pulsing on `*light-clock*` (`*weapon-rim-strength*`,
  `*weapon-rim-pulse*`) and dimmed by `*enchant-dim*`; `*weapon-rim-width*` (2 texels, `rim-width`)
  since the weapons' art is fine-grained. The shield's rim is the shield's own enchantment.
- `src/sword.lisp`: the sword and weapon switching. The player holds one weapon: whatever the hotbar
  slot asked for holds (`wanted-slot`; keys 1 to 9, `select-slot`, or `select-weapon` with the key
  `:1` .. `:9`): the sword, the spear, or the casting hands with a rune's spell (`weapon` `:hands`,
  `held-spell`), or nothing for an empty slot. `sync-wanted` (every tick of `update-weapons`) reads
  `wanted-weapon` and `wanted-spell` off the slot, so a drag in the inventory changes what is in hand:
  a weapon or rune dragged off the slot leaves the player empty-handed. Switching lowers one off
  screen and raises the next, from one spell to another too; `settle-held` takes it in hand at once
  after the stairs or a reset. Loading restores the weapon and rune on screen independently of
  the requested slot, so a switch queued during a swing or bash waits for it to finish.
  The sword is a single sprite against the bottom-right corner (its arm runs off that edge,
  so `*sword-overhang*` must exceed the sway). Its template (`define-weapon :sword`, see
  `src/weapons.lisp`) has its numbers: the slash, its swing blow, plays its frame times and lands on
  its hit frame: the nearest creature within its reach (2 m) and arc (0.8 rad), not behind a wall.
  The sword's slash and the spear's thrust are both swings, through the same `swing-time`, each
  timed and dealt by its template's swing (`swing-blow`, `blow-frame-times`, `blow-hit-time`,
  `blow-reach`, `blow-damage` and the rest). On screen each template with a strip has a
  `weapon-sprite` (`add-weapon-sprites`, `setup-scene`; its `sprite-kind` the template's name), drawn
  while that weapon is in hand (`sprite-shown-p`), laid out by the template's `:aim` (NIL keeps it
  against the bottom-right corner) and showing `weapon-frame`: the alternate blow's frames while it
  runs, the jolt (`:jolt`) while `weapon-jolt` lasts, else `blow-frame` of its swing (the swing's
  frames from `:swing`, the idle loop's `:idle`; a `charged-blow` shows its charge first). The mouse wheel is the quickslot's (inventory.lisp). Weapon and rune icons are frames
  of `data/sprites/icons/weapons.png` (a weapon's its template's `:icon`; a rune's by its spell's first effect, `spell-icon-key` into `*spell-icons*`:
  damage by element, a flame, a snowflake, a lightning bolt; drain a drop of blood, heal a cross, ward a
  shield, slow an hourglass, knockback a shockwave; a vortex the tornado), drawn by
  `tools/draw_weapon_icons.py data/sprites/icons/weapons`, then `tools/restyle.py --house
  data/sprites/icons/weapons.png` (the palette; Absorb's whirlpool is frame 12), then
  `tools/split_icons.py data/sprites/icons/single`, which writes each as a picture of its own for the
  menus (Alloy draws whole images: the spellforge; the menu pass caches each by path for the
  session, so a re-drawn one shows after a restart). After the thirteen icons come the forge's
  delivery icons (`*delivery-icons*`), its damage and Remove tiles, then the rune pictures' parts, 20
  art pixels like every icon: a disc for each delivery of `*rune-deliveries*` in each look of
  `*pip-keys*` (from `*first-disc-frame*`), a glyph for each look (`*first-glyph-frame*`, drawn for
  11 pixels in `GLYPHS`: the 20-pixel icons shrunk smear), and a gem for each look bottom right and
  again bottom left (`*first-pip-frame*`). A new weapon or effect kind needs a frame there (an effect
  kind a disc per delivery, a glyph and two gems too, and its names in `split_icons.py`).
  The left hand holds a shield, a sprite of its own (a `guard-sprite`, one per guard, its
  `sprite-kind` the weapon it sinks with) against
  the bottom-left corner, at the sword's art pixel size (`sword-scale`), so it doesn't slide
  off on screens whose whole-number scale shows fewer art pixels across. It drops and sways
  with the sword. Both draw at `*weapon-depth*`, behind the bars, the hotbar and the
  pain flash. Holding the right button raises the shield over its guard's raise time (0.12 s;
  `define-guard :shield`, sword.lisp)
  (`block-raise`, 0 to 1; not during a swing, and it comes down before a weapon switch);
  fully raised, a blow from within `*block-arc*` of the view (`shield-blocks-p`, player.lisp,
  asked by `hurt-player`, so it covers creatures' spells too) does `*block-damage-scale*` of
  its damage and shoves `*block-shove-scale*` as far, for `*block-stamina-scale*` stamina a point
  of the blow's damage (a beam pulse's own, `*arc-block-stamina*`, see "The arc votary"); a blow with `:guard-break` (the knight's,
  the ogre's slam) also knocks it aside (`break-guard`: down at once, and `guard-broken`
  keeps it down), a blow with more cost than the stamina left goes through in full and knocks
  it aside for at least `*stamina-guard-break*`,
  and `:unblockable` ones (the ogre's shockwave, the grave circle) ignore it. Raised, it slows
  the player to `*block-speed-scale*` of a walk, no running. A left click with it raised bashes
  (`start-blow` on the guard's `bash` blow): on its hit frame the nearest creature within its reach
  and arc (1.6 m, 0.6 rad) takes its damage (2-4) and is pushed at its knockback (6 m/s).
  It rolls for pain with `*bash-pain-bonus*` only if the creature is winding up an attack
  (`winding-up-p`, creature.lisp), and never otherwise: a timed interrupt, not a stunlock.
  Every bash that lands leaves the creature poised (`bash-poise`, `*bash-poise-time*`), when
  another bash can't stagger it and shoves it only `*poised-bash-knockback*` as far
  (`bash-hit`, `swing-target` with the bash's reach and arc). The guard sprite's `weapon-frame` picks the strip
  frame: idle, its guard's raise frames rising, the block held, then the bash's.
  `block-raise` is the template's guard's (`weapon-guard-of`; a weapon with none has no guard), and
  the second blow (`second-blow`: the template's alternate, the spear's sweep and the maul's
  earthshake, else its guard's bash) runs on `bash-time`, landing through `bash-strike`. What the
  buttons do are generics (weapons.lisp): `weapon-attack` and `weapon-alternate` on the template
  (the left button starts its swing, or with its guard fully up its guard's bash; the right starts
  its alternate; the hands' `hands-template` casts), `start-blow` on the blow (a swing on
  `swing-time`, a charged blow's charge, a second blow on `bash-time`, `start-alternate` paying a
  sweep's or earthshake's stamina). A swing that lands goes through `swing-strike` (player, blow,
  target) on its blow's class, whose `thrust` method makes a counter, and one that finds no one
  through `swing-miss`; a second blow through `bash-strike` (player, blow): `bash-hit`, `sweep-hit`,
  `earthshake-hit`. `blow-reaches-p` is the test every melee blow makes of one creature (reach, arc,
  height, a clear line), `looked-at-creature` the nearest that passes it. The sprite's tick asks
  `weapon-frame` for its strip frame, `rim-weapon` the enchantment its rim shows.
  **A blow that finds no one strikes the wall**: the slash and thrust (`swing-miss`'s default
  method), the maul when there is no corpse to pulp, the bash (`bash-hit`) and the spear's sweep
  (`sweep-hit`) call `wall-strike` with their reach. The line goes from the eye through where the
  weapon's tip is on screen in its hit frame (`weapon-tip-direction`: the blow's `:tip`, an art pixel
  of the strip's cell, through the sprite's placement, `*weapon-sprites*`, and the camera's fov), so
  the sparks start at the tip at any window size: the sword's blade tip low right, the spear's
  point, the maul head's top, the shield's upper rim, the sweep's spearhead. REACH is how far
  ahead, so an off-centre line reaches as deep a wall. A re-made strip whose hit frame moves needs
  its tip measured again (the topmost opaque pixel of that frame; the sweep's rightmost).
  `wall-strike-point` (gore.lisp) finds where the line first meets a solid, floors and ceilings
  too, and nothing past a liquid: 0.05 m steps of `solid-at`, bisected to the face, the face's
  normal (`strike-normal`; a wedge's diagonal has its own). About 20 µs a blow, and it allocates
  nothing.
  The solid's `solid-strike` (its surface's, `*surface-strikes*`) says what it throws
  (`wall-sparks`, sparks.lisp) and sounds like: `blade-hit-stone` or `maul-hit-stone`,
  `blade-hit-wood`, `footstep-snow`; the bash plays `shield-block`, the haft `bone-hit`. Each
  blow's counts, speed, sound and feel are its `:wall`, kept below a hit's: the maul kicks
  the view 0.2 to 0.4 and hit-stops 0.02 to 0.04 s by charge (`(:charge least full)`,
  `wall-strike-value`), the bash shoves the player back 1.5 m/s; the sword, the spear and the haft
  have none (the spear's jolt frame pulled its point away from the sparks). `tools/spark_shots.sh`'s
  `wall-*` shots stage each at its hit frame.
  **A blow that strikes shows it in the hand** (`land-blow`, from the default `swing-strike` and
  from `wall-strike`; the view never moves, the sword and spear having no camera kick). Its
  `:stopped-frames` show its hit frame instead, so the weapon stays where it struck and a miss sweeps
  through: the slash's follow-through (5, the blade carrying on down; it holds 0.13 s) and the
  thrust's pull back (5; 0.22 s, since 0.12 felt shorter than the sword's), the swing's timing
  unchanged (`swing-stopped` on the `wield`, cleared as a swing starts, read in `blow-frame`). Its
  `:sprite-recoil` kicks the sprite back against the blow, art pixels right and down: the slash 7
  right and 3 up, against the cut, which sweeps left and a little down through its hit frame (never
  more than `*sword-drop*` up, or the arm's cut-off end shows; 2 right and 3 down, toward the fist,
  read as the swing carrying on), the thrust 8 down its shaft; × `*shield-recoil-scale*` (1.5) off a
  covering shield, × `*wall-recoil-scale*` (0.5) on a wall. It snaps out, holds through the hit-stop
  (its `recoil-left` runs down in `update-weapons`) and `*weapon-recoil-hold*` (0.03 s) more, then
  eases back over `*weapon-recoil-return*` (0.08 s) in whole art pixels (`weapon-recoil-pixels`, laid
  on by `layout-sword`, taken back off by `weapon-tip-direction`, so wall sparks start at the
  unrecoiled tip). The counter, the brace, the bash, the sweep and the maul have neither. Not saved.
  To see it: under `*hit-stop*` 1000, `(setf (swing-time *player*) 0.24)` and
  `(land-blow *player* (weapon-swing (find-weapon :sword)))`.
- `src/spear.lisp`: the spear, held in both hands, so no shield. Against the sword it reaches further
  (its thrust's reach, 3.5 m against 2) in a narrower arc (0.3 rad), staggers more (pain bonus
  35) and is slower: the thrust (a `thrust` blow, `define-weapon :spear`) takes 0.68 s against 0.53
  and lands at full extension (0.24 s in, against 0.23).
  Its sprite is a `weapon-sprite` like the sword's, drawn from `data/sprites/spear/spear`,
  at the sword's art pixel size (`sword-scale`) and sunk as far (`*sword-drop*`), but placed
  by its aim (the template's `:aim`: the point at full extension) on the screen's
  middle rather than against the right edge, so the thrust goes where the player looks on any
  screen width. A re-made strip whose extended point moves needs its `:aim` measured again
  (`art/spear/spear-frames.txt` says how).
  **The counter**: a thrust whose blow lands on a creature `charging-p` (creature.lisp: hunting the
  player and coming at them through the air, a leaper `airborne`, the imp's pounce or the ogre's
  leap, or a flyer with `dive-left`, the harpy; not a crouch, nor a melee blow's lunge, which stops
  a moment into its wind-up) skewers it (`spear-counter`): the thrust's counter damage (18 to 26)
  and knockback, a flinch whatever the roll (`hurt`'s `:force-pain`; a boss rolls with its counter
  pain bonus), the jolt frame for its jolt time (`weapon-jolt`), the enchantment,
  and `impale`: a leaper drops out of the air where it is (`falling`, `impaled`) and lands with no
  quake (an imp's own `react-to-hit` throws it down; a diving harpy is downed as by any hit). A
  knight from a view its shield covers takes it as a plain thrust. The thrust lands 0.24 s after
  the click, so a click late in the crouch or early in the flight meets a pounce or leap, and one
  a little into a dive meets the harpy as it comes down within the player's height.
  **The sweep**: a press of the right button (`:block`, `player-press`, player.lisp; it holds
  nothing up, so the player isn't slowed) swings the haft across (`start-alternate`, the template's
  alternate, a `sweep` blow: 15 stamina, none without it, nor during a thrust), landing on its hit
  frame (`sweep-hit`) on every creature within its reach (1.8 m) and arc (1.4 rad): its damage and
  knockback, and the bash's rules for the rest (a stagger only in a
  wind-up and not poised, `bash-poise`; a covered knight glances and the player reels back once).
  No enchantment goes with it. The strip: 4 idle frames, the 8 of the thrust, the jolt
  (`:jolt` in its `:frames`), then the sweep's 4 (`:alternate`).
- `src/maul.lisp`: the maul, two-handed, no shield: the slowest weapon, its blow charged. **The
  charge**: its swing is a `charged-blow` (`define-weapon :maul`). A press of the left button
  (`start-blow` on a `charged-blow`, from `player-attack`) pays its stamina (15; with less, nothing happens) and starts
  `charge-time`; the maul rises for its min charge (0.4 s, the least charge, whatever the button
  does), and while `attack-held` (a player slot `player-press` sets and `player-release` clears, so a
  quick click is a least-charge blow) it winds on to its full charge (1.35 s from the press) for its
  charge stamina (30) a second past the least, about 29 for a full one; with no stamina it stops
  growing. Full, it trembles between two strip frames (its tremble rate). While it charges and
  through the earthshake (`heaving-p`, weapons.lisp) the player walks at `heave-speed-scale` (the blow's
  charge speed 0.6, the earthshake's speed 0.3), with no run, no jump and no stamina coming back
  (`update-stamina`). Let go once it is up, `update-blow-charge` (from `update-weapons`) puts the
  charge, 0 to 1 (`blow-charge-at`), in `blow-charge` and starts the swing (`player-swing`, so
  `swing-time` and its frame times, landing 0.19 s after the release and done 0.4 s later: a quick click
  takes 1 s in all, a full blow 1.95).
  **The blow** (`swing-strike` on a `charged-blow`): one creature within its reach (2.2 m) and
  arc (0.6 rad); damage, knockback, pain bonus and hit-stop run from the least charge's to
  the full one's by the charge (`charge-lerp`: 18-24 to 34-44, 8 to 15 m/s, 10 to 60, 0.06 to 0.12 s).
  Its knockback has **heft** (`push-creature`'s `:heft`, the square root of `knockback-scale`: the
  knight 0.59, the ogre 0.39; not a boss's, whose cap stands), so it throws things into walls, other
  bodies, lava, deep water and across ice ("Impacts", `src/creature.lisp`): an imp hit full a metre
  from a wall takes about 16 more from it. A full blow always flinches (`:force-pain`; a boss only
  rolls), and on a shield or ward that covers it (`shielded-p`) knocks the guard aside
  (`knock-guard-aside`): the creature's `reel` (creature.lisp, `*maul-reel-time*` 1.2 s, a boss's
  `*maul-boss-reel-time*` 0.5) holds its flinch's stagger frame (`creature-hurting-p`), stops it
  thinking, and makes `shielded-p` false, so a spell reaches its front. Its kills gib from
  its gib overkill (0.1; `hurt`'s `:gib-overkill`, `gib-p`), the undead's from any overkill, so a
  skeleton it kills always shatters and can't be raised. A blow that finds no one living
  (`swing-miss` on a `charged-blow`) pulps a corpse in its reach that `raisable-p` says could be
  raised (`tear-apart`). The enchantment goes with every blow that lands. **The earthshake**: the right
  button (`:block`, `start-alternate`, the template's alternate, an `earthshake` blow: 30 stamina,
  none without it, nor while charging or swinging) runs on `bash-time` (landing 0.3 s in, 0.8 s in all):
  `earthshake-hit` puffs `ogre-dust` round the player (`kick-dust`, ogre.lisp) and reaches every live
  creature whose feet are within its reach height (0.4 m) of the player's and its body within its
  reach (3 m) all round, with no wall between (`shaken-p`): its damage (3-6), a flinch whatever the
  roll unless poised (a boss rolls with its boss pain bonus), and a shove out at its knockback (5 m/s,
  with heft). No shield stops it, and nothing off the floor feels it (a hovering flyer, a leap or
  pounce in the air). It shares the bash's poise (`bash-poise`, set to its poise time, 2 s), so the
  shake, a bash and a sweep never flinch one creature twice running. The strip
  (`data/sprites/maul/maul`): 4 idle frames, the charge's 3 (`:charge` in its `:frames`: raised,
  wound up, wound up a pixel aside), the blow's 4 (`:swing`) and the earthshake's 5 (`:alternate`:
  lifted, coming over, the slam, held, recovery), placed by its `:aim` (the impact's head on the view's middle).
  The tooltip's weapon lines are `weapon-lines` (inventory.lisp): its swing's `blow-lines`, then the
  right button's `second-blow-lines` (its alternate's, else its guard's), generics on the blow's class.
  To try it on the debug level: `(select-weapon *player* :6)`, then `(setf (attack-held *player*) t)
  (player-attack *player*)`, and `(setf (attack-held *player*) NIL)` 1.35 s later for a full blow;
  `(player-press *player* :mouse-right)` shakes the floor.
- `src/player.lisp`: first-person controller and box collision. What the weapon in hand is doing is
  the player's `wield` (class `wield`): `swing-time`, `swing-pending`, `charge-time`, `charge-voice`,
  `blow-charge`, `block-raise`, `bash-time`, `bash-pending`, `weapon-jolt` and `guard-broken`, which
  the player's accessors of the same names reach, so a save keeps them by those names (an older
  save's `spear-jolt` is read as `weapon-jolt`, `*renamed-saved-slots*`, save.lisp). The buttons held,
  `attack-held` and `block-held`, are the player's: casting reads them too. Walking backward keeps
  `*backpedal-scale*` (0.75) of the speed. A vertical move (`move-axis`) stops short of a solid
  and never passes where it started, so a solid the body is already inside can't drop it through
  the floor. Below `*kill-height*` the player goes back to the start (`respawn`), and the log gets
  the last 2 s of movement, each tick that jumped or ended inside a solid (`report-fall`,
  `*fall-trace*`): send it with a fall. Mana doesn't regenerate:
  only a pickup, a new run or a load refills it, or an Absorb (magic.lisp).
  **Casting** (`player-cast`): what a spell takes is its tier's (`spell-price`: nothing, stamina or
  mana, spells.lisp; `can-pay-p`, `pay`), and with too little it fizzles. A free spell's next cast is
  `*free-cast-cooldown*` (0.5 s) off, the rest `*cast-cooldown*` (0.35). Each hand casts (`cast-hand`,
  `:main` on the left button, `:off`, the off hand's rune, on the right; `hand-spell`, `hand-held-p`),
  but one cast at a time (`busy-casting-p`): the hands share the cooldown, and a held spell or an
  overcharge occupies both. A beam or an Absorb is held (`held-spell-p`, `hold-channel`,
  `update-channel`): a beam strikes every `*beam-pulse*` from the release, paying `beam-pulse-share` of
  its price a strike (`update-beam`), only every `*beam-pain-every*`th strike rolling for a flinch, its
  light from low between the hands (`channel-light-start`); an Absorb strikes nothing. Either ends when
  its button is let go, what it draws on runs out, or the slot changes; the player walks at
  `*channel-speed-scale*` with no run, and a stamina beam or an Absorb stops stamina coming back. A button held
  down with a held spell in its hand starts it as soon as the hands are free (`start-held-casts`,
  every tick): a press during a cast's cooldown or a weapon switch isn't lost, and Absorb held
  through a Fire Bolt's 0.5 s comes up after it; silent while it can't be paid for. **Overcharge**: a
  striking stamina or mana spell (`overchargeable-p`) still held when the hands reach the release stays
  in them (`overcharging-p`, `overcharge-step`), its `overcharge` growing from `*overcharge-delay*`
  (0.25 s) after the press to 1 at `*overcharge-full*` (1.35 s), paying its price again over that
  (stopping when it can't), and goes on release, as `overcharged-spell` (`release-spell`); meanwhile the
  player walks at `*overcharge-speed*` with no run or jump and no stamina back, as with the maul's
  charge. A full one strikes past a shield or ward (`knock-guard-aside`) and makes its target flinch.
  A nova bursts from `*nova-height*` over the feet. `stamina` (`*max-stamina*`) comes back at
  `*stamina-regen*` except while running, which costs `*run-stamina*` a second, on foot or
  swimming with Shift (`update-stamina`); running it empty leaves the player `winded`, walking,
  until it is back to `*winded-recover*`. A jump costs `*jump-stamina*` and needs it, and a blow
  on the raised shield costs stamina too (`hurt-player`, see `src/sword.lisp`). In water to the waist
  (`*swim-waist*`) the player swims, Quake-style (`swim`): W and S along the view, A and D
  level, Space up and C or Ctrl down, at `*swim-speed*` (`*swim-run-speed*` with Shift)
  against `*water-drag*`, sinking at `*swim-sink*` when swimming nowhere below the surface and
  floating with the eye `*float-eye*` over it. Pushing forward into a ledge at the surface no
  more than `*climb-out-height*` over the water, or no more than `*climb-out-depth*` (0.3 m) under it
  (a ford's sill, a waterfall's lip), climbs out (`climb-out`, `ledge-ahead-p`). `breath`
  (`*breath-time*`, 20 s) runs down while the eye is under water and comes back at
  `*breath-refill*`; with none left the player drowns, `*drown-damage*` a second
  (`update-breath`, through `burn-due`). **Chill** (the Winter Crone's phase two, hag.lisp): `chill`, 0 to
  100, built by `add-chill`, slows the walk by up to `*chill-slow*` (0.45) of it (`chilled-slow-factor`,
  with the slows and winds, no slower than `*chill-slowest*`, 0.35); it holds `*chill-hold*` (6 s) after
  the last gain, then drains at `*chill-drain*` (20 a second). Full, the player freezes solid for
  `*frozen-time*` (1.5 s, `frozen`, `freeze-player`): no walk or jump, on ice too, no look, no press of a
  button or drink (`player-press`, the mouse-move handler, inventory.lisp's drink), a held Absorb or beam
  dropped, the shield down, the hands and weapon suspended where they are (the tick skips casting and
  `update-weapons`); then `*freeze-guard-time*` (2.5 s) in which no chill builds, so a freeze can't
  chain. All four are saved. To try it: `(game (add-chill *player* 100))`. **Camera shake** for heavy blows: `(kick-camera strength)`
  (0 to 1; a kick weaker than what is left of the running one does nothing) jerks the view's pitch and
  yaw up to `*camera-shake-angle*` (0.045 rad, about 21 screen pixels at 720 rows) and its roll up to
  `*camera-shake-roll*` (0.03 rad), to and fro `*camera-shake-rate*` (15) times a second, each swing at
  least `*camera-shake-swing*` (0.6) of the most, falling evenly to nothing over `*camera-shake-time*`
  (0.5 s), unless Settings' Screen shake is off (`*screen-shake*`, a toggle, saved). Moving the eye a few centimetres
  instead shifted nothing past a metre or two by more than a pixel, and a fade eased out (squared) with
  swings down to 0.4 was one nod and some wiggles: an ogre's slam seemed to shake the view once. `kick-camera-from`
  scales a kick by distance (full within 2 m, nothing past its reach). It turns only the view matrix
  (`project-view`), never `location` or `rotation`, so aim, hearing and hit tests stay put; it runs in the
  player's tick (`update-camera-shake`, allocating nothing), so it holds through hit-stop and starts after
  it, shows only in `:playing`, draws from `random` and isn't saved. Kicks: the maul's blow
  (its camera shake, 0.45 to 0.8 by charge, 1 full), the earthshake
  (0.7), the ogre's landing (`*quake-camera-shake*` 1, to 16 m) and slam (0.7, to
  10 m), the boss's Shockwave (1, to 20 m), a crash (`hit-surface`, `*camera-shake-impact*` 0.4 to 1 by
  damage) and a shoved blow taken of `*camera-shake-hurt-from*` (8) or more (`hurt-shake`, 0.3 to 0.9 at
  25: an ogre's slam that lands, 14 to 22, is 0.5 to 0.8). Not the sword or spear.
- `src/level.lisp`: `build-level`, which builds the level `*level*` names (`:test`, `:gallery`
  or `:generated`), then links rooms and builds the nav grid; and the greybox test level
  (`build-test-level`). A new room or doorway in it needs its `add-room` / `add-portal`, or
  torches light through its walls. Its corridor ends in the `shrine` block, and the `pool`
  (deep water, liquids.lisp) hangs off the shrine's west doorway, `attach-block` by its
  `connector_east` facing `:east`, the two doorways sharing one portal (`drop-portal`) and the
  pool's others plugged. Its hall is empty of monsters unless `*debug-hall-monsters*` is on (then one of each,
  `debug-spawn`, and a second imp beside the first, spawned after the ogre so the others keep their
  places in `*creatures*`: a pack), and has along its south wall one of each pickup and a pile of 60 arcane dust;
  `*debug-level-monsters*` (a list of kinds, NIL for all) keeps only those in the hall and leaves out
  the annex's imp, the blocks' monsters and the boss.
  A doorway in the middle of that wall leads down a 12 m corridor to the `arena` (`build-boss-wing`)
  and a boss of a random kind with random powers, a new one at every build (`tools/hd reset`);
  `*boss-override*` fixes them. To try a block with one kind only,
  bind `*spawn-override*` (blocks.lisp) around its `attach-block`. The debug `ice-rink` block
  (an ice field, a raised ice step, a stone strip, a dry pit to slide into, an imp and a
  knight on the ice; no tags, so never generated) is retired for now, the pool in its place;
  `(kit-goto "ice-rink")` in the gallery still reaches it. A doorway
  also needs floor under its wall's thickness: without it the nav grid has no cell there,
  and no creature can path through it (the player just steps over the gap), and
  `check-reachable` warns.
- `src/main.lisp`: `main`, `setup-scene` and its passes, the tick cap, `status`, `launch`,
  `dev-launch`. `launch` carries on past GLFW's harmless errors (`*passing-glfw-errors*`, `pass-glfw-error`: logged,
  the first ten and every hundredth): GLFW holds an error until the next call asks for it, mostly the
  input loop's event polling, and a clipboard another program owned in a format GLFW couldn't read as
  text (FORMAT-UNAVAILABLE, X11) stopped the main thread in the debugger and froze the game. Trial
  ignores polling errors only in a `:trial-release` build, which this isn't. main.lisp also redefines
  Trial's `await-event-queue` (package `org.shirakumo.fraf.trial.glfw`): Trial's waited on a request's
  argument where the input loop marks its type, so reading the clipboard (`(clipboard context)`, the
  only request that waits for an answer) never returned. A newer Trial that fixes it makes the
  redefinition unneeded; check before updating the dists.
- `src/dist.lisp`: the standalone build's entry point (`dist-main`) and its Deploy hooks; see
  "Standalone build" above.

Units are metres, +Y is up, and the player spawns at `*spawn-point*` facing −Z
(north). Collision is axis-aligned boxes in `*solids*`, resolved one axis at a time, and
wedges: a solid with a 7th value is a box with one vertical corner cut away along the
diagonal between the corners beside it (`make-solid`'s `cut`: 1 north-east, 2 north-west,
3 south-west, 4 south-east; `corner-cut`), a 45° wall when the box is square. Its 8th
value is its footing (`src/footing.lisp`) and its 9th its strike kind (`surface-strike`, from
`*surface-strikes*`: `:wood`, `:ice-rock`, `:ice`, `:snow`, `:glass` for a window's pane; none is
stone, `solid-strike`),
what a melee blow on it throws; a 0 stands in for a value before one given. Every
question about solids goes through greybox.lisp: `solid-overlapping` (an upright box),
`solid-at` (a point, gore.lisp), `solid-covers-p` (heights over a point); all of them
apply the diagonal (`%wedge-depth`). Moving into a diagonal stops flush against it
(`solid-flush`) and turns the stopped part of the move along the wall (`slide-along`;
the player's `move-flat`, `move-creature`), so walking straight at a 45° wall slides along
it as in Doom. Once a level is built, `index-solids` files every solid under the 4 m
columns it reaches into, and a question looks only in the columns it touches
(`do-solids-near`): a body question takes about 0.08 µs, a point (`solid-at`) 0.06 µs and a
10 m `clear-path-p` 0.025 ms on seed 11, against 75 µs and 5 ms when they walked all 586 solids
with untyped arithmetic. The column arithmetic is typed (`column-index`, the specials read with
`the single-float`): left generic it took twice as long (0.12 µs a point or body). None of them
allocates. To measure allocation, run the loop inside `(game ...)`: `sb-ext:get-bytes-consed`
counts every thread, so measured from the eval thread it adds the frames drawn meanwhile.
When `*solids*` isn't the vector indexed (the nav grid binds it to the solids near a tile)
or has grown since (a box added from the REPL), they walk it whole, typed.
Actors (the player and live creatures, not corpses) are bodies: upright boxes that block
each other the same way, found by `body-overlapping` rather than kept in `*solids*`,
since they move. A new kind of actor gives methods on `body-feet`, `body-radius`,
`body-height` and `body-solid-p`. An actor already inside another body (a revival on
top of the player, say) may walk out of it; a corpse waits to revive until its spawn point is clear.
A walking player steps up and down ledges of up to `*step-height*` (0.45 m); anything
taller needs a jump (0.45 m is also the most a block can rise per step in level design).
On a step the camera holds its height and eases to the new one.

To test movement without a mouse or keyboard (in play, not on a menu), hold keys from the eval server:
`tools/hd '(game (setf (vy (rotation *player*)) 0.0 (input-held :w) t))'`, wait, then
`(setf (input-held :w) nil)` and check `tools/hd status`. Yaw 0 faces −Z, π/2 faces +X. Hold
the input the action is bound to (input.lisp): W while Forward is W. A press goes through the
event: `(issue (scene +main+) 'key-press :key :e)` and `'key-release`.

## Creature movement

`build-level` ends with `build-nav-grid`, which cuts the level into 0.5 m cells
(`*nav-cell*`), measured a tile of `*nav-tile*` cells at a time against only the solids
near it, and records for each its floor height, headroom and clearance (the widest
body that fits, to 0.125 m, up to 2 m; solids less than 0.45 m above the floor don't count,
so steps aren't walls, nor more than 2 m above it, `*nav-clearance-height*`). A body taller
than that (the ogre) asks a second clearance instead, `tall-clearance`, measured from
`*nav-tall-lift*` (0.9 m) up to `*nav-tall-height*` (2.7 m), and must have a `step-height` of
0.9: a body 1 m out from its centre on a stair reaches over the next two steps, 0.83 m up,
so with the usual 0.45 a stair was a wall to it. Measuring everyone's clearance to 2.7 m
instead let the lintel of every 2.5 m `narrow` doorway close the cells in front of it to the
player. A creature fits a cell when clearance ≥ its `body-radius` and
headroom ≥ its `sprite-height`, and moves to a neighbour when the floors differ by at most
its `step-height`, so one grid serves every size. The grid is layered: each 0.5 m column
keeps every floor with room above it, lowest first (a room and the room above it, or a
hall and its roof), so a cell is `i j k`, and stairs join the layers because neighbouring
floors are a step apart. Deep water's surface is a floor too, a step below the ledge round
it, and each cell's `nav-water` says whether it is such a surface (1) or a floor under deep
water (2): walkers' paths keep out of both, a flyer's (`:ignore`) go over the surface, and
`*nav-hazards*` `:swim` (the player's reachability) goes through both and dives from a
surface to the bottom under it (`nav-dives`). `show-nav` tints surface cells teal. A wedge counts over a
point only past its diagonal (`solid-over-p`), as for `fits-at-p`: 45° walls and pit edges run through cell
centres, and counted there they gave the floor under them no headroom. A point
is in the layer under it, the highest floor at most
`*nav-layer-above*` above its feet (`nav-layer`, `nav-floor-at x y z`), so anything that
asks about a place passes its height too. A straight walk (`nav-line-clear-p`) must also end
on the floor its target is on, not the one above or below. The geometry questions
go through `floor-candidates`, `ceiling-above` and `fits-at-p`, which ask the solid questions
above, so wedges' diagonals shape the grid like any wall. The test level's annex, east of the hall through its east doorway, is a lower room
with an upper room right on top of it and a stair shaft joining them; an imp lives upstairs.

A creature wanders: it stands for `*wander-pause*` seconds, then `nav-reachable-spot` picks
a random cell it can walk to within `wander-radius` of its home (or of itself, if knocked
too far away), and it follows the smoothed path at `walk-speed`, facing the way it goes.
`settle` eases it onto the floor under it. A hit stops it for `*hurt-pause*`, then it plans
afresh. **A slow turner turns, then walks** (`walk-share`, by `turn-speed`: bosses, the ogre, the knight, the votary): full speed
within `*walk-free-angle*` (0.6 rad) of the way it goes, less from there, none past `*walk-stop-angle*` (1.4), where it only
comes round; before, it set off at once and glided backward (7 to 24% of what bosses walked while wandering, 0 to 17% hunting; now none,
and they attack as often). Not flyers, nor in lava, nor within `*walk-near*` of a point. Its feet step as it turns on the spot, or
faces about while hunting (`shuffle-feet`, `*shuffle-frames*` walk frames a radian; `shuffling`, which `creature-walking-p`
asks): turning in the standing pose slid. **Its legs keep to the ground it covers**: `stride` is half the way from toe to toe in
its walk strip's side view, feet apart, over 64 (measure a new or re-made strip; the ogre's 0.6, the knight's 0.33, 0.39 without
its shield, the hag's 0.26, the votary's 0.25, the skeleton's 0.26), and a slow gait surges (`gait-offset`, `note-gait`): a pose holds while its foot is planted, so a body gliding on evenly
through it skated (the Black Knight half a metre a pose). It is drawn slowest with both feet down and fastest while a leg is
up (`*gait-surge*` 0.5: half to one and a half times its speed, never stopping: held still through each pose, it stood with its leg in
the air), whole up to `*gait-slow*` (3.5) walk frames a second and not at all from `*gait-fast*` (8). `walk-frame` shows the
leg-up poses (a strip's odd frames) for `*gait-lift*` (0.4) of a step, and below `*gait-least-rate*` (2) walk frames a second
its steps come quicker and shorter than its art's (`gait-quickening`: the Warlord strolling). Only where it is drawn
(`apply-transforms`): its `location` moves evenly. It slides along any body in its way (`move-creature`, which also moves knockback);
stopped dead by another creature's body (`body-ahead`), it steps round it for
`*sidestep-time*`, mostly across the way it walked (`*sidestep-across*`), on the side away
from the other's centre, and the other side if that one is shut too (`walk-path`); blocked
for `*stuck-time*`, it gives up the path and plans another after `*stuck-pause*`.
The nav grid ignores bodies, so a wanderer's paths run through them. A hunter's don't run
through bodies that stand still: while it plans (`chase-path`, `flank`) it binds
`*nav-bodies*` (nav.lisp) to `standing-bodies`, the player and every other live creature not
walking, within `*body-avoid-range*` and level with it, but not one it already touches. Each
is a disc of the two bodies' radii that shuts the cells whose centre it covers
(`nav-layer-near`) and every point of a straight walk (`nav-line-clear-p`, which ignores one
its start or end lies in, so it may walk out of one or up to the player).
`*nav-body-mask*` (`nav-body-mask`) stamps the columns the discs may shut into a small
bit array when the plan starts, so the search asks the bodies only there: a flood over
25 m of the test hall takes 7 ms with or without them (10.8 ms with them and no mask). Walking bodies don't count, since they have
moved by the next replan; a hunter that walks into a body that stopped after its plan
replans at once, round it, instead of stepping round it (`walk-path`). With bodies in
the way and no way round, it finds no path and waits its turn: five imps down the test
level's 3 m corridor, two attack side by side and three stand 2 to 3.5 m back. Over three
runs of five imps hunting a strafing player, contacts between imps fell from about 45 to
11.

### Targets and sides

A creature hunts a **target**, the player or any other actor, and everything below that says "the
player" means its target: attack slots, flanks, lunges, retreats and every monster's specials (the
imp's pounce, the ogre's leap, the harpy's dive, the necromancer's circle and skulls, the wraith's
sign and tornado, the riftwalker's rifts, a boss's powers) aim at it, so an ogre leaps at a guard as
at the player. `hunt-target` is the creature's `quarry`, else the player when it is hostile to them,
so off the settlement it is always the player. What a hunt asks of a target is a small protocol
with a method for the player (player.lisp) and one for a creature (creature.lisp): the body's
`body-feet`, `body-radius` and `body-height`, and `aim-height` (the chest), `target-facing`,
`target-live-p`, `target-guarding-p` (a raised shield: only the player's, so flanking is theirs),
`target-swimming-p`, `strike-target` (the player's `hurt-player`, with the shield, block, guard
break, shove and lift; a creature's `hurt` and a shove, `*creature-blow-shove*`) and `shove-target`.
The helpers read `hunt-target`: `target-within-p`, `target-angle`, `target-distance`, `face-target`,
`target-bearing`, `sees-target-p`. Spells, circles, quakes and rifts strike any actor already; a
homing projectile follows its `homing-target`, what its caster hunted as it cast. What stays the
player's: the shield, block, bash and guard break, theft from the bag (an imp steals only from the
player), the HUD, the spear's counter, the arena's trigger and the watch's crimes.

**Sides.** `hostile-p a b` says who fights whom, from each actor's `allegiance`: `:player`,
`:monsters`, or a faction (the settlement's townsfolk); a summoned creature (a raised skeleton, a
boss's summons) is on its `summoner`'s side. Monsters are hostile to every other side, townsfolk to
the player only while `provoked`, any other faction's people to the player at standing
`*hostile-reputation*` (-50) or under, and none of a side to another of it, unless one bears the
other a **grudge**: three blows (`*grudge-strikes*`, `hurt` only, not burn ticks) within
`*grudge-window*` (12 s) from a creature of another kind (`same-kind-p`: an elite or boss is of its
kind) turn it on that one (`note-grudge`), so a stray ogre landing doesn't set the level fighting.
`*spectating*` (debug) makes nothing hostile to the player, to watch a fight. `notice-targets` every
`*look-interval*` keeps what it hunts while it still sees it, else takes the nearest hostile actor it
sees (`look-for-target`; off the settlement only the player is ever a candidate), and gives up one
dead, at peace with it or out of its reach (`keeps-target-p`: a townsperson goes no further than
`*town-leash*`, 20 m, from its post). Struck by a hostile actor, a creature turns on it unless
what it hunts is in its reach (`harmed`). Attack spots are claimed round each hunter's own target,
among the hunters of that target; a new target starts its spots afresh (`set-target`). A creature
`sent` at its quarry (a raid) keeps after it unseen and walks up to `*sent-max-walk*` (60 m). A blow
between two creatures doesn't hit-stop: only one the player deals or takes, or one from no one (lava).
`(stage-fight a b)` (level.lisp) sets two fighting on the test level, a class, a townsfolk role
(`"guard"`, preloaded there) or a creature each; a class takes a creature of it the level has, so
set `*debug-level-monsters*` to the kinds wanted first.

A creature with `attack-damage` also hunts (`think`). It notices the player in front of it
within `*sight-range*` with nothing solid between them, or anywhere within `*hearing-range*`,
and whenever it's hit; it stays alert for `*alert-time*` after the last time. While alert it
runs at `chase-speed`, straight at the player when the nav grid allows a straight walk, else
along `nav-path-to`, replanned every `*chase-replan*`, as long as the walk is at most
`*chase-max-walk*` (25 m: a room overhead is a long way round by the stairs). Within
`*slot-range*` (6 m) a melee hunter makes for its `attack-slot` instead of the player, so
a pack surrounds the player rather than queuing behind its leader. It claims a direction
round the player (`slot-yaw`, kept while it hunts in range, so a hunter shoved out of reach
steps back to the same spot): the free one nearest the way it comes from, looking a quarter
of `*slot-spacing*` (0.8 rad, two imps side by side) at a time either side
(`nearest-open-spot`), at least that far from every other claim and from every hunter
already standing within its reach of the player. A spot is open when its body fits on the floor there, a step from
the player's height and not in lava, with no wall between it and the player (`open-spot-p`;
not a walk from the player's feet, which against a wall it doesn't fit), or on a floor lower than
that from which the player's feet are under its head by `*raised-target-margin*` (0.15 m): a player
on a sarcophagus, a block or a shelf is struck from the floor round it (`slot-point` puts the spot
there, and a hunter with no path to the player walks to one), and its blow's clear line runs just
over the player's feet (`blow-clear-p`, `blow-height`), so the block isn't a wall to it. Starting an attack
moves its claim to where it stands, unless that crowds another's claim. It yields its claim to
a nearer hunter that claimed close to it or one standing on it, and gives up (`ban-slot`, off it for `*slot-ban-time*`) one it has no path to (the player and
the standing pack are in the way of its path) and one it got stuck on the way to. With no spot free (the player's back to a wall leaves two or three)
it waits: within `*slot-wait-radius*` (2.5 m) plus 1.5 it stands, from further off it comes
in to that radius and from a metre inside it backs out to it, clear of the others waiting. A path search
costs a few milliseconds in an open hall, so keep the limit no longer than levels need. Within `*attack-start-reach*` of its
`attack-reach` it stops and attacks: the frames run on `attack-frame-times` (it turns to
follow the player through the first), and on `attack-hit-frame` the blow lands if the player
is still within `attack-reach`, inside `attack-arc` and not behind a wall (`hurt-player`:
damage, a shove, the pain flash, hit-stop). Until the blow lands it lunges: steps in along
its facing at `lunge-speed` (imp 3.5 m/s, skeleton and knight 3, ogre 2.5; not a boss's power)
until within `*lunge-stop*` of its reach, so backing off at a walk doesn't escape it; running
back does, and so does a sidestep from a slow turner once its facing is set (the imp turns at
once, so it follows a sidestep through its wind-up). A hit breaks the attack off. Then it stands `attack-pause` and hunts on.

A creature that `flanks` (the imp, the skeleton, the riftwalker) doesn't attack into a raised
shield: within `*flank-range*` and in front of it (`shield-facing-p`, the shield's arc plus
`*flank-margin*`) it walks an arc round the player (`flank`, `*flank-steps*` points) to just past the arc, on
the side it is on, or the other if another creature already makes for that spot (with both
taken it doesn't flank), and attacks from there. While `flanking` it neither attacks nor
replans; the flank ends as soon as the shield no longer faces it (lowered, or got past). After one flank it waits
`*flank-cooldown*` before the next, so a player who keeps turning to face it takes the blow
on the shield.

A caster (a creature with `attack-spell`, the acolyte) hunts from range instead
(`hunt-from-range`): within `attack-range` and with a clear line to the player it stops and
casts, turning to follow the player until `attack-hit-frame`, when the spell leaves aimed at
where the player stands then (no leading, so a sidestep dodges it), from `cast-offset` to the
right of its centre line, where the casting hand is. Closer than `keep-away` it backs off
`*retreat-step*` metres along a straight walk the nav grid allows (`retreat`), and casts
point-blank when cornered; after `*retreat-steps*` (2) steps back running with the target still that
close it stands its ground for `*hold-ground-time*` (4 s) and casts at point-blank (`backs-off-p`,
`retreat-count`, `hold-ground`): a player on foot outwalks its steps back, and it had done nothing
else. A caster boss (`:caster` trait) never backs off: it fights a player on top of it with its
attacks and its powers. Kept 2 m in front of it for 12 s, the Archnecromancer had walked away 9
samples in 60 and thrown no skull, the Winter Crone walked 21 and threw no shard; now neither walks,
and they threw 4 skulls and 16 shards; out of range or sight it closes in as a melee creature does. At zero health the player dies on a generated level (the death screen, see `src/menu.lisp`), and elsewhere the run starts over (`reset-run`).

### Flyers

A `flyer` (flyer.lisp; the harpy) plans on the same nav grid from the floor under it
(`ground-point`, which every planner uses), but hovers `hover-height` (2 m) above that floor,
bobbing, and lower where the ceiling is: `nav-room-around` gives the lowest ceiling within
`*hover-look-ahead*` (1.25 m), so it ducks under a lintel before reaching it. Its `step-height`
(1.3 m for the harpy) only decides where it paths; moving, it ignores no ledges
(`move-lift` 0.05), since low solids pass under it. In a 4 m hall the hovering harpy's talons
are above the player's 1.8 m, out of the sword's reach (`swing-target` needs the body level
with the player's); in the 3 m corridor it flies at 1.1 m, in reach. Bolts reach it anywhere.

It hunts as a caster does (`ranged-p`, `hunt-from-range`: back off within `keep-away`, attack
within `attack-range` with a clear line), but its attack is a dive (`attack-step`): it hangs
and rises `dive-rise` for `dive-windup` (0.5 s, the warning), then flies a straight line at
`dive-speed` toward the player's head (`strike-height` above the feet) as it was when the dive
left, `dive-overshoot` beyond, skimming the floor. The talons strike once, `attack-damage`, if
the player comes within `attack-reach`; a sidestep makes it miss. It then stands
`attack-pause`, climbing back at `climb-speed`, low enough for a swing. A hit during the dive
itself always downs it, whatever the pain roll (`always-pained-p`; `downed`): it falls, lies on the floor for `*downed-time*` and climbs back
before it hunts again. Dead, it falls under `*flyer-gravity*`.

It flaps (`flap-animation`, four frames per view) one beat per bob, the bottom of the stroke
where the bob is highest, and shows `dive-animation`'s wind-up frame, then its dive frame,
through the attack (`show-own-pose`, the hook `update-creature-look` asks after the flinch,
block and attack). Downed, it plays `downed-animation`, front view only like a death
(`show-front-frame`), timed by `downed-frame`: tumbling while it falls, the crash for
`*crash-time*` on landing, sprawled, stirring (head up) from `*stir-time*` before it gets up,
pushing up on its wings from `*push-time*`, and launching for `*launch-time*` as it leaves the
floor. To look at one, under hit-stop set `(downed harpy)` and `(landed harpy)` (or
`(launching harpy)`) on a harpy at the floor. It dies the same way, through the same hook
(`update-creature-look` asks `show-own-pose` before its collapse): tumbling as it falls, the
crash as it lands, then sprawled, head down, as the corpse (`dead-frame`, `landed-dead`). Hit
in the air it plays its `hurt-animation` like any creature (jolt, then stagger); hit while it
lies downed or launches it keeps its knockdown frame, squashed (`flinch-p`, which
`creature-hurting-p` asks).

### The acolyte

The `acolyte` (acolyte.lisp) hunts from range: it backs off within `keep-away` (4 m) and throws
`cinder`s (fire, 5-8, 9 m/s). Since Absorb Projectiles (magic.lisp) turns hostile projectiles into
mana, a lone acolyte was a mana spring: the player stood holding Absorb and swallowed its cinders
without end. So, from the second level of a run on (`:abilities` in `*run-levels*`,
`level-ability-p`, run.lisp: never on level 1; always off a generated level, the debug level
included), it also calls down a **firestorm**, an ability (`:firestorm`, monster.lisp's
`ability`) on `*firestorm-cooldown*` (16 s × `(depth-scale :cooldown)`, starting at
`*firestorm-first*`, 4 s). Its `hunt-from-range` takes it when it is ready, none of its own is up
(`acolyte-storm`), the target is within `*firestorm-range*` (10 m), in sight, on a floor and
neither swimming nor whirled (`firestorm-ready-p`), and one of: the player holds Absorb with the
acolyte in front of them (`absorbing-at-p`; not for the High Acolyte, since a boss answers no press), the player has swallowed `*firestorm-swallow-trigger*`
(2) of its cinders since its last storm (`swallowed`, counted by `note-absorbed`, which
`absorb-projectile` calls on the projectile's `launcher`), or a `*firestorm-chance*` (30%) roll on
`*roll-random*` each time it would throw a cinder (`wants-firestorm-p`).

`begin-firestorm` lays a `firestorm` (a `spell-circle` of the spell `firestorm`, radius 2.5 m) at
`floor-under` the target's feet and starts the ability, whose frames are `(0.35 1.25 8.0 0.4)` on
the cast strip, hit frame 2: the raised fireball through the **telegraph** (`*firestorm-telegraph*`,
1.6 s: the sign, `tools/draw_fire_sign.py data/sprites/firestorm`, draws itself in, a fire `aurora`
in `*firestorm-aurora-colors*` rises round it and a lamp brightens), then the release frame held
while it **burns** (`*firestorm-time*`, 8 s; `storming-p`). The storm follows its caster's state as
the gale sign does: a flinch or death in the telegraph takes the sign away (`casting-firestorm-p`;
`*firestorm-retry*`, 4 s, before it tries again), and once it burns, the moment the acolyte stops
holding it (a flinch, its death, the 8 s over) it dies down over `*firestorm-fade*` (1 s). While it
holds a storm, its pain chance is `*firestorm-pain-bonus*` (20) higher. Burning
(`ignite-firestorm`, `burn-storm`), every `*firestorm-pulse*` (0.5 s) it strikes everything with feet
in it but its caster (`storm-pulse`): the player through `hurt-player ... :shove NIL :unblockable T
:by` the acolyte, a creature through `burn` (fire resisted; no flinch or grudge), and both an
afterburn status (`*firestorm-afterburn*`, 2 a second for 2 s) that shows the burn aura and icon:
about 9 a second standing in it. Its centre drifts after the target at `*firestorm-drift*` (2.5 m/s,
`drift-storm`) along the floor, never up or down more than 0.5 m a step, judged from the floor under it (so it climbs stairs at its pace: the annex's flight and the hall's platform steps), its height easing to that floor every tick at `*firestorm-drift-climb*` (1.5 m/s: snapped, a step looked like a jump), not onto deep water (nor lava with `*firestorm-avoid-lava*`, off for now), nor where a solid stands more than a riser over its floor (`storm-floor-ahead`; tested over the floor ahead, the nav grid's 0.5 m cells put a stair's next tread in the way and it stuck halfway up). With its way shut it turns off it, `*firestorm-drift-turns*` (up to 2 rad) on its side (`drift-side`), and slides round: before, a pillar between it and its target held it fast, and it sank into a lava pit, its scorch and column shrinking to the pit and springing out again as it left. A walk (4 m/s) outruns it, a walk holding Absorb (2 m/s) doesn't. No shield stops it and Absorb
can't take it.

**How it looks once it burns** is `src/firestorm-look.lisp` (before acolyte.lisp, which makes these in
`light-firestorm` and keeps them up to date in `show-firestorm`), after a fire tornado the author
found (`hexmaw-art-attic/reference/fire-tornado-*.png`), held to the house style. Its sign gives way to
the scorch once it burns (`render :around` on `firestorm`), and its rim aurora sinks to
`*firestorm-rim-height*` (1.5 m) so the column shows over it; the telegraph is as it was.
- **The column** (`fire-column`, on the tornado's `funnel-vao` with shaders of its own, `late-rank`
  0.5): opaque, writing depth, every cell (a texel of the grid, `*fire-column-texels*`; two texels a cell looked blocky) one colour
  of `*fire-column-colors*` (ten of the palette's muted fire colours, rust through brown-orange to
  pale peach: the saturated reds and yellows made it two flat colours) or `*fire-column-smoke-colors*`
  (warm greys), or not drawn. Rows of streaks (`*fire-column-streaks*` 9 a metre, each climbing one
  row a turn: one helical streak) race round it at `*fire-column-spin*` (1.4 turns a second), broken
  into lengths along the helix (about three a turn), each its own brightness that changes twice a
  second (lengths per row showed a seam down the column where the rows meet), brightest along its middle and
  tapering to its ends, over a body of orange; darker toward its edges and on its inside (the view
  angle), so it reads as round. It bends as it goes, a wave running up it, its top swinging up to
  `*fire-column-sway*` (0.45 m) off its foot. Its edges are wispy: blobs of smooth noise over its wall
  (`wall_noise`), turning with the flame and rising, let the view through, never single cells (a
  scatter of them read as noise) nor part-transparent. Its top breaks up the same way into billows
  rising off it, with smaller tongues licking up faster in the open (a top cut column by column
  looked unfinished: hairs standing up). Under a ceiling its top flares out along it into a wide
  whirling sheet of smoke, about 3 m across (`*fire-column-spread*` 1.7 m past the flare, kept inside
  the room's walls), as the reference's funnel opens into its cloud: fire into the flare, burning
  down to rust and then smoke as it spreads, the streaks going round at the column's own spin, and
  its outer half see-through, fading by distance from the middle in four alpha steps the billows
  break into lumps. The mesh's last rows fold back in along the ceiling to the middle, closing the
  funnel, fire over the column and smoke further out (open, looking up it showed the ceiling through
  a hole; all smoke, the cap read as a dark hole). The sheet has no wisp holes (its wisps' discards
  are off there, and it thins with the storm as it forms and dies by the same fade), and its smoke is
  lit by the fire under it: unlit, its darkest smoke against the ceiling read as holes too. A top cut short
  of the ceiling looked unfinished, an ordered dither read as a net of holes, and a separate disc
  of smoke under the ceiling, seen through a column faded before it, looked wrong. **In the open** (a
  high hall, the 9 m arenas) its top spreads the same way at its full height into a cloud, domed
  (`*fire-column-dome*`: the rim curling up 0.4 m, the middle 0.9 m over the column) and lumpy, billows
  turning with it over the dome, so its outline is never a lampshade's: ending in ragged billows there,
  the column looked cut off. The dome shrinks to nothing as the headroom over 4.5 m falls to none
  (`column-open`, the shader's `dome`). From
  `*fire-column-foot*` (0.45 m) to `*fire-column-mouth*` (0.95 m), its top flaring out
  `*fire-column-flare*` (0.6 m), `*fire-column-height*` (4.5 m) or to 5 cm under the ceiling,
  where it flares `*fire-column-spread*` (1.7 m) more and rolls out flat along the ceiling
  (`column-spread`, the shader's `roll`). **Its life**, after the reference's (`show-firestorm`): through
  the telegraph a thin funnel of smoke rises out of the floor to its height (`column-strength` up to
  0.75, `column-fire` 0); as the storm comes down fire catches at its foot and climbs it over
  `*fire-column-ignite*` (0.7 s), smoke above the fire's ragged line (`column-fire`, the share of its
  height burning); as it dies it lifts off the floor (`column-lift`) and turns back to smoke
  (`column-smoke`), thinning away. Its flare keeps inside the room's walls (the scorch's room radii,
  `column-room`), and `light-firestorm` looks for the ceiling at once, so the telegraph's smoke stops
  under it. From inside (`camera-inside-column-p`) only broken streaks draw,
  `*fire-column-inside-detail*` times finer, so the player caught in it can see out. GLSL ternaries:
  the shader toolkit reprints `a + (c ? x : y)` without its parentheses, which then won't compile;
  use `step` or `mix`.
- **The scorch** (`storm-scorch`, the funnel mesh laid flat, `late-rank` 0.45): a disc of the
  storm's radius on its floor, drawn twice: the floor multiplied by its char (`*storm-scorch-char*`,
  as glass's filter is), then light added: `*storm-scorch-cracks*` (9) cracks wandering out from the
  column's foot, a texel or two wide, glowing in waves (`*storm-scorch-colors*`), embers round the
  foot, and a ring of texels burning on the rim, where the storm burns. Its texels are the floor's
  world grid. It is cut to the room: `fit-scorch`, every tick it burns, looks for a solid every
  `*scorch-probe-step*` (0.25 m) out in 16 directions `*scorch-probe-height*` (0.6 m) over its floor, over a lava pit's rim and a step (at 0.3 m, down in a pit, the rim was the room and the column ran into the ceiling unflared) (`scorch-room`, about 160
  `solid-at` a tick, nothing allocated), so it never shows through a wall onto the next room's floor
  as the sign could.
- **Debris** (`storm-debris`, an `fx-sprite`: fullbright): fireballs, the acolyte's cinder
  (`cinder-flight`), bursting where they land or meet a wall (`bolt-burst` and `:lava` sparks,
  `debris-burst`), and `*storm-debris-stones*` (0.35) of them small stones from the debris strip,
  its art fire-lit, bursting into grit (stones alone looked out of place, and the strip's wood had
  no business in a dungeon). `*storm-debris*` (3) a
  second caught up off the floor by the foot (`throw-up-debris`, at most `*storm-debris-most*` (14)
  in the scene, `debris-count`), going round the column on a rising helix `*storm-debris-gap*` (0.6
  to 1.5 m) outside it (`column-radius`), the way the column turns and a little faster
  (`*storm-debris-spin*`, 1.15 of its spin: at 2.6 rad/s it looked becalmed), each a piece of the
  strip tumbling a quarter turn a frame (`storm-debris-frame`; a fireball plays its own loop), thrown out at its top
  (`*storm-debris-fling*` out, at most `*storm-debris-fling-most*` along its way) to fall and burst
  into grit (`kick-grit`; a fireball bursts), or at once on meeting a wall; when the column dies down,
  whatever it holds falls. The strip is the two small stones of a generated sheet of 8 (the rest a
  bigger stone and charred planks, splinters, a beam end and a brand), each turned
  by `tools/turn_frames.py`:

  ```bash
  P=art/prompts; tools/gen_image.py art/firestorm/debris.png --prompt "$(cat $P/firestorm-debris.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/gibs/flesh-gibs-2.png --size 1536x1024 -n 2
  python3 tools/slice_frames.py art/firestorm/debris-1.png /tmp/debris --pixel 5.4 --filter box debris:8
  tools/turn_frames.py /tmp/debris/debris data/sprites/firestorm/debris --frames 5,6
  tools/restyle.py --house data/sprites/firestorm/debris.png
  ```

  The column's `stage :after` stages the scorch and the debris too, so nothing else preloads them.

Round it the storm turns (`*firestorm-whirl*`, 5.3 rad/s, about 0.6 of the column's spin; everything
turns one way, from +X toward +Z, the column's streaks too): flame wisps flare up round the column's
foot, out to `*firestorm-flame-reach*` (1.3 m) past it, a burning ring, and go round the centre
(`storm-flame`, an `upright-fx` on the burn aura's strip, `*firestorm-flames*` 14 a second, each
`*firestorm-flame-life*`); embers and `:lava` sparks whirl round inside (`storm-whirl`,
`*firestorm-whirl-sparks*`); and cinders, `*firestorm-cinders*` (5) a second, are thrown out of the
column's flared top to land on a random point of the storm (`falling-cinder`, the cinder's strip,
under the ceiling, `nav-room-around` once a second), bursting on the floor with `:lava` sparks; embers
rise round its rim. A save leaves the flames, cinders and debris out, as it does auras. Its sounds are
`firestorm-sign`, `-ignite` and `-roar` (`*spell-sounds*`); the High Acolyte's own moves play
`backdraft`, `ash-step` and the loop `fire-ring` (at the ring's middle); its fire beam the player's beam's
`beam-cast` and `beam-channel`, first-person. A save keeps the storm (`target`,
`burning`, `fading`, `pulse-timer`) and the acolyte's `swallowed`; the storm relinks to its caster on
its first tick, and its column, scorch and lamp are made again then. The High Acolyte (boss.lisp) storms too, but holds its hand out only 0.5 s as it comes
down (`*boss-storm-frame-times*`) and fights on: its storm burns its whole 8 s alone while it lives
(`storm-held-p`), with no pain bonus, so its cinders and volleys come at a player walking out of it. It
bursts a **backdraft** at a player who keeps close (`backdraft-ready-p`: `crowded`, saved, counts the
seconds they stand within `*backdraft-reach*` of it on any side, and falls as fast out of it; counting
only behind it counted almost nothing, since it turns after a player at its back; at `*backdraft-crowd*`, 1.5 s, it winds up 0.8 s, a Move, then the `backdraft` nova, 3.5 m,
10 to 15 fire and knockback 8; `*backdraft-cooldown*` 8 s). Against a player who keeps off, its **ash step**: `distant`, saved, counts the
seconds they stand past `*ash-step-reach*` (4.5 m), holds while they are nearer, and starts again only
within `*backdraft-reach*` (at 9 m and falling as fast, a player pelting from 6 m never set it off); at
`*ash-step-wait*` (5 s) it winds up 0.9 s, a Move ringed with the backdraft's reach round where it will
come up (`ash-step-spot`, `*ash-step-gaps*` 1.2 then 2.2 m from their body, on its side of them or round
it), bursts into embers and ash, comes up there, and `*ash-step-burst*` (0.6 s) later bursts the backdraft
(`ash-burst`, saved, `update-ash-burst`; `power-run` keeps the ring up): the same move, so no window between
(`*ash-step-cooldown*` 12 s, first after 8). Its **fire beam**, which Absorb can't take: the damage it takes
kindles it (`pyre`, saved; `harmed :after`), a point of a spell's, an enchantment's or a status's
`*pyre-magic-scale*` (2), a blow's `*pyre-blow-scale*` (0.5), and not while it holds a beam or for `*pyre-cooldown*` (8 s) from one's release; at
`*pyre-full*` (32, about four starter Fire Bolts at its fire resistance, or five sword blows) it winds up
1.3 s, a Move, with its target in sight, then holds a beam of fire (`pyre-beam`, 3 to 4 a strike every
`*beam-pulse*`, a raised shield paying `*pyre-block-stamina*` a strike) along its facing tipped to their
chest for up to `*pyre-hold*` (3 s), turning at `*pyre-turn*` (0.9 rad/s), letting go after
`*pyre-lost-time*` of striking nothing hostile (`hold-pyre`, `pyre-strike`); its light is the player's
beam's ribbon, broader (`pyre-ribbon`, `*pyre-width*`). Its phase two is the **ring of fire**
(`:ring-of-fire`, a boss power in acolyte.lisp, a standing field): a ring `*fire-ring-radius*` (5 m) round
where the player stands through a 1.2 s wind-up, then a wall of fire there for `*fire-ring-time*` (7 s):
tongues of the torch's flame (`fire-ring-tongue`, `data/sprites/firering/tongue`, the torch's flame strip
copied, as the wildfire flask's are), `*fire-ring-flames*` (65) a second, each `*fire-ring-flame-size*`
(1.3 to 2 m) tall for `*fire-ring-flame-life*` (`ring-flame`, left out of saves), and a lamp over its
middle, burning `*fire-ring-damage*` (3 to 4) every
`*fire-ring-pulse*` and the storm's afterburn on whatever stands within `*fire-ring-band*` of it, no
shield helping (`update-fire-ring`; `ring-left` and `ring-centre`, saved, the curtain made from them).

Measured with a storm pinned in the debug hall's middle, burning, the world frozen, vsync off, against
the same view with the storm and everything it made taken away: GPU 2.5 ms a frame against 2.1 from
6 m, 3.05 against 2.1 standing in its middle and 2.5 against 2.05 looking up at its top from below
(the look before, two inner auras and an added-light column: +0.4 ms from 6 m, +2.3 standing in it).
Under llvmpipe ("Slow machines"), the same way, frame ms at full scale and ½: from 6 m 148 and 55.7
against 134 and 46.4 without, in its middle 167 and 58.6 against 133 and 47.4; master's storm,
measured alike the same day, from 6 m 152 and 51.0 against 132 and 45.6, in its middle 178 and 58.7
against 129 and 45.2. So it costs about as much from afar and less from inside; runs differ by
several ms.

To try it on the debug level: `(setf *debug-hall-monsters* t *debug-level-monsters* (list 'acolyte))`,
Debug level, then with the player 4 to 10 m from it
`(let ((a (aref *creatures* 0))) (setf (getf (cooldowns a) :firestorm) 0.0 (swallowed a) 2 (alert a) 30.0))`.
`(acolyte-storm a)` is the storm, `(burning storm)` how long it has burnt; `(hurt a 1 :force-pain t)`
breaks it. With slot 2 in hand, `(setf (block-held *player*) t)` holds Absorb.

### The arc votary

The `arc-votary` (votary.lisp) is a caster, an `ability-user` with one ability, `:arc-beam`, whose
attack is held rather than thrown (a blind storm-priest in storm teal under a crown of lightning rods): the first monster that makes cover, circling and the shield's
stamina matter more than a sidestep. It backs off within `keep-away` (4 m) and starts a beam with its
target within `*votary-range*` (11 m) and in sight. Its frames are `(0.3 0.6 2.0 0.4)` on
`votary-cast`, hit frame 2:

- **The charge** (`*votary-charge*`, 0.9 s; `charging-arc-p`, so a bash or the earthshake breaks it):
  an arc crackling between its hands (`crackle`, through `hand-arc` every `*votary-crackle-time*`,
  closer together and fiercer as it grows), a lamp swelling at them
  (`votary-glow`, `*votary-light-color*`), the `votary-charge` crackle, and a ranging line: faint lightning
  (`ranging-bolt`, every `*votary-aim-time*`), one thread an art pixel wide from the knot between its
  hands to where the beam would stop, broken up and only drawn now and then, firming as the charge
  grows. It turns at its `turn-speed`, `*votary-turn*`
  (2.5 rad/s).
- **The hold** (`holding-beam-p`, up to `*votary-hold*`, 2 s, the release frame held; 3 s, tried first, made a hold
  that wasn't countered about 42 damage): every
  `*beam-pulse*` (0.25 s) `votary-pulse` strikes what `beam-end` reaches along `votary-aim` (from
  its hands, across the way it faces, tipped to its target's chest) with `arc-beam` whole, 3 to 4
  shock a pulse, about 14 a second, through a `beam-pulse` source (spells.lisp): on the player a
  flash, no shove or hit-stop, and a raised shield meets it at `*arc-block-stamina*` (12) a pulse,
  so a full bar lasts about 2.3 s, a whole hold; less, and the pulse goes through and the guard is
  knocked aside. Absorb does nothing: it isn't a projectile. While it holds, its turn is
  `*votary-beam-turn*` (0.9 rad/s, `turn-speed :around`), so running round it within about 8 m
  leaves the beam behind (at 1.2, within 6), and its pain chance is `*votary-pain-bonus*` (20) higher. After
  `*votary-lost-time*` (0.75 s) of pulses striking nothing hostile (behind a pillar, circled), or
  with its target dead, it lets go (`end-hold`) and recovers.
- **What it reaches takes it**, its own allies too, with their flinch and pain: a body in the way
  blocks the beam (and three of its hits from another kind give an ally a grudge against it,
  `note-grudge`). **The floor round what it strikes is electrified** (`floor-strike`, `floor-live`,
  `floor-point`): every other live body standing on that floor (feet within 0.4 m of it, so a jump
  clears it; not in water, which the water rule has; not the votary) within `floor-reach`
  (`*arc-floor-reach*` 3.5 m, the Hierophant's 5) of it, in a clear line, is struck with
  `floor-spell`, the beam at `*arc-floor-scale*` (half, 2 a pulse), through a `floor-pulse` source: it
  comes up from below, so no shield meets it (`effect-unblockable-p`). The body the beam strikes isn't
  struck again by its floor, so a shield that takes the beam still covers the player. Shown as the
  shock nova's bolts with no circle (`floor-bolts`, redrawn with the beam): `*votary-floor-bolts*` a
  redrawing at random spots thinning out toward its reach, so no edge is drawn, most rising off the
  floor and the rest crawling over it, none through a wall from the middle or within 0.9 m of the
  player's eye. Each bolt's foot throws a spark or two (`spray-sparks`, so it stands in the room and
  not on the screen), and a flash lights the floor: one lamp a votary while its floor is live
  (`flash-floor`, `floor-lamp`, `*votary-floor-flash*`), jumping to a bolt's foot at a flickering
  strength each redrawing and put out with the floor (`douse-floor`). A lamp with no source is placed
  in its room once (`update-lamps`), so a votary's lamps are marked to be placed again
  (`located` NIL) whenever they move. Half its pulses play `arc-zap` there. A first try, the beam
  jumping from an ally to the nearest foe and sparing the ally, read as the beam passing through it,
  however it was drawn.
- **Water** (`in-water-p`: feet in `:water` or `:shallows`, or afloat): a body struck in water takes
  `*arc-water-scale*` (1.5) times as much (`wet-spell`, a `scaled-spell` made once), and so does
  every other body in water within `*arc-water-reach*` (6 m) of it, in a clear line, the votary's
  allies too (`water-strike`). A beam that stops on a water surface (`water-beyond-p`) strikes the
  water there, so a swimmer can't duck under it. While it does, the water is electrified as the floor
  is (`water-live`, `water-point` on the surface, `water-surface-at`), redrawn with the beam
  (`water-bolts`): `*votary-water-bolts*` bolts skating over the surface at random spots out to
  `*arc-water-reach*`, thinning toward it, only where there is water under them, none through a wall
  from the middle or by the player's eye, a few spiking up off it; an arc over the surface to each
  other body it strikes (`water-bodies`); and a flash jumping between them (`water-lamp`,
  `*votary-water-flash-radius*`, `flash-lamp`). No sparks: water puts them out.

At rest it crackles, as the shock nova's bolts do (`votary-sparks`, `idle-arcs`, every
`*votary-arc-time*` while the player is within `*votary-arc-reach*`): an arc between its hands
(`*votary-hand-arc-chance*`; not while it charges, whose crackle is there) and arcs between the tips
of its crown's five rods (`*votary-crown-arc-chance*` each pair, the head 8 cm toward its face), sized
by its `sprite-height` so the Hierophant's are bigger. Both lie in the plane its sprite is drawn in.
Creature sprites don't hide bolt lines behind them (the lines are added light and write no depth), so an
arc placed round its body in the world showed through it from behind: the hands' arc, and the charge's
crackle with it (`hand-arc`), go where the view its sprite shows draws its hands (`billboard-view`,
`*votary-hand-spots*`, measured on its turnaround: across, either side, height; mirrored with the
view), and from straight behind, where its body hides them, there is none. Its lamp, at its hands
(`*votary-hand-height*` of its height, where the beam starts), is lit while it lives: at rest at
`*votary-idle-glow*` of its strength in its lightning's yellow (`*votary-light-color*`), so its idle
lightning lights it and what is round it, rising through the charge to full while it holds; dead, it
goes out (`douse-votary`). The held beam is lightning, not the player's ribbon (`beam-bolts`, every
`*votary-bolt-time*`): a broad bolt with a white core and a thinner one forking about it, as the shock
nova's, from its palms where its hold pose draws them (`palm-point`, `*votary-palm-spots*`, as the hand
arcs' spots) to where the beam stops (`bolt-end`), straying `*votary-bolt-roughness*` of its length. On a
creature it ends in the middle of its body at the height struck (`aim-bolt-end`), where its sprite is
drawn: the beam touches a body at the edge of its reach, an imp's 0.55 m and an ogre's 1.2 m short of
the sprite. A bolt ending at the player's eye has no forks and its jagged part stops
`*votary-bolt-clearance*` (1.5 m) short of it (near the camera perspective blew its jitter and forks
up across the whole view); a short, nearly straight stretch carries it on into the bottom of their
view, where their chest is (`last-stretch`, `*votary-bolt-chest*`). The charge's ranging
line is lightning too, but faint (`ranging-bolt`), and ends the same ways (`bolt-span`). The beam's
burst plays where it stops, but not within `*votary-burst-clearance*`
(2.5 m) of the player's eye (on them, or on the water they swim in), where sparks stand in for it.
A hold cost about 0.4 ms of GPU a frame with its first, straight ribbon (seen from 7 m); its lightning, about 150 bolt segments alive at once, isn't measured. Over run seeds 1 to
60 there were 3.3 votaries and 0.6 elite votaries a level from depth 2 on, none on level 1, and the
Hierophant was 4 of the 60 bosses. A save keeps `pulse-timer`, `lost-timer`, `static-charge` and `recoil`; the light, lamp and loop come back in its tick.

**Static recoil**, from level 3 of a run (`(level-ability-p :static-recoil)`), for the player who has
learnt to close in on it: the damage it takes, from anyone, is stored (`harmed :after`,
`static-charge`; it holds for `*recoil-hold*`, 3 s, after the last damage stored, `charge-idle`, then
dissipates at `*recoil-drain*`, 12 a second, its sparks scattering out of it and the whine stopping), and at `*recoil-charge*` (18: a sword blow
leaves it part of the way, the next sets it off; two or three Fire Bolts) it goes off. The tell is
that it goes dark, since a brighter glow would be lost in its own lamp and lightning: as the charge
fills (`recoil-k`) its lamp dims by up to `*recoil-dim*` (`votary-glow`), its idle arcs and the charge's
crackle die away, its sprite darkens toward `*recoil-tint*` (`darken-votary`, every tick, even frozen,
under any stronger hit flash), sparks stream in from `*recoil-ring*` round it into its chest
(`*recoil-motes*`, 130 a second at full and a third of that from the first blow stored, fast enough to
draw as streaks, `*recoil-mote-speed*`) and the `votary-whine` loop rises in volume. Full (`begin-recoil`), it
lets go of its beam and stands `*recoil-beat*` (0.5 s) dark and silent, hands together on a dead knot
(`show-own-pose`), unflinching (`react-to-hit :after`). Then `discharge-static` bursts the
`static-recoil` nova round its chest (`:nova-radius` 4 m, 6 to 9 shock and knockback 8; it spares only
itself), with a `shock-burst` flash, `votary-recoil` and a camera kick, and blinks along a bolt to
`recoil-spot`, `*recoil-blink*` (6 to 9 m) off, away from its target first, in its sight and beyond its
`keep-away` (`teleport-actor`, riftwalker.lisp). `*recoil-cooldown*` (14 s, × `:cooldown`) before it stores
again (`:static-recoil` in its `cooldowns`). The Hierophant's is `hierophant-recoil` (5.5 m, 8 to 12),
every `*boss-recoil-cooldown*` (8 s, not by depth), and its blink keeps to its side of the arena's walls
(`free-spot`); `recoil-spot` tries each way round at a random distance, then the least and the most, so one
backed against a wall still gets out past its target. To see it: `(setf (static-charge v) 12.0)` for the tell, `17.9` and a blow for
the burst.
It resists shock 0.75 and teaches it (`taught-effect`): killed by a player who doesn't
know shock, it drops the shock glyph. Kill gold 10. It spawns from level 2 of a run on (weight 1 in
both pools), and the 30% spawn of the `pool`, `cistern`, `canal-end`, `creek-cavern`,
`creek-spring`, `creek-sink` and `creek-sink-sump` is `arc-votary|acolyte`, so it stands on their
ledges and banks from level 2 on (an acolyte on level 1). As a boss it is the Arc Hierophant
(`votary-boss`: `hierophant-beam`, 4 to 6 a pulse, its floor electrified 5 m round; a power in play stops its beam).
**A beam stopped on stone** (`stone-strike`): a pillar (`struck-stone`, a solid no wider than `*stone-widest*`
either way, so not a wall) standing in water runs it into the pool, any votary's: `water-strike` from its
foot, and every body in water within `*stone-reach*` (2.5 m) of the pillar's sides, behind it too, with the
wet beam, no shield meeting it (`conduct-strike`, an arc from the stone's side to its ankles; bolts down the
face, `stone-bolts`). So in the Hierophant's lair, where every pillar but the one by the door stands in a
pool, hiding in the water behind a pillar is the worst cover. Its Stone conduit adds the dry ones round it
(the electrified floor's strike) and the floor at the foot of any stone, a wall's too, with bolts crawling
round the pillar's corners.
On the debug level it stands behind the hall's north-west pillar.

To try it on the debug level: `(setf *debug-hall-monsters* t *debug-level-monsters* (list
'arc-votary 'imp) *revive-time* NIL)`, Debug level, then with the player 5 to 11 m off and in its
sight `(let ((v (find-if (lambda (c) (typep c 'arc-votary)) *creatures*))) (stop-walking v 0.0)
(setf (alert v) 30.0))`. The debug level's `pool` (deep water, x -15.5 to -8.5, z -34.5 to -27.5)
has a ledge to stand it on for the water rule.

### The knight

The `knight` (knight.lisp) is an `ability-user` with two abilities: `:mace`, its blow, and from
level 2 of a run on (`(level-ability-p :shield-charge)`) the **shield charge**, its answer to a
player who turtles behind a raised shield or stands off. Its `ranged-p` is NIL (an ability-user's
default is a caster's), and its tick puts the mace back once an attack is over. `special-attack`
starts a charge (`charge-ready-p`) with the cooldown ready (`*charge-cooldown*` 10 s ×
`(depth-scale :cooldown)` from setting off, `*charge-first*` 3 s from its making, `*charge-retry*`
3 s after a tell broken off), its target `*charge-min*` to `*charge-max*` (3.5 to 10 m) off, within
`*charge-rise*` (1 m) of its height, not swimming, in sight, and a straight run on the nav grid
(`nav-line-clear-p`, `:avoid`) to where the two bodies would meet: always at a target whose shield
faces it (`target-guarding-p`; never the Black Knight's reason: a boss answers no press), else on a
`*charge-chance*` (30 percent) roll on `*roll-random*` each
time `hunt` asks.

- **The tell** (`*charge-windup*`, 0.8 s; `winding-up-p` holds, so a bash or the earthshake breaks
  it): crouched behind its shield, the shield's foot on the floor and only its horns and eyes over
  the rim (`show-own-pose`, `charge-frame`: the `knight-charge` strip's frame 0; see "Monster
  sprites"), scraping grit
  (`kick-grit`) every `*charge-paw-interval*`, the bellow (`knight-alert`, the charge
  ability's wind-up `:sound`). It turns to its target at its `turn-speed` (3 rad/s).
- **The run** (`charge-step`, `run-charge`): along the way it faced as the tell ended, at
  `*charge-speed*` (7.5 m/s), turning at most `*charge-turn*` (0.3 rad/s), to `*charge-overshoot*`
  (3 m) past where its target stood, at most `*charge-max-run*` (14 m), still crouched, pushing
  the grounded shield along the floor: the strip's two running frames, one each `*charge-stride*`
  (0.9 m), its steps quickening with it, and its shield's foot
  dragging sparks and grit off the floor (`scrape-shield`, every `*charge-scrape-interval*`, by the
  floor's `*wall-strike-kinds*`: only grit off ice, snow or wood). They start where the sprite draws
  the shield's foot: `*charge-scrape-ahead*` in front and a little to its left, with the part of
  that along the line of sight dropped (the sprite is flat) and `*charge-scrape-near*` toward the
  eye; they fan up and out and keep `*charge-scrape-carry*` of its speed (spray-sparks' `:carry-x`
  and `:carry-z`), so seen from the front they spray round its foot rather than fall behind the
  sprite, and from the side they trail it. A sidestep of a metre makes it
  miss. Its shield stays up in front (`shielded-p`, and `block-hit` doesn't brace mid-attack), so
  frontal spells still reflect. Each tick it looks ahead:
  - **its target** within `*charge-reach*` between the bodies and `*charge-hit-arc*` (0.7 rad) of
    its heading, or the body in its way: `charge-strike`, `*charge-damage*` (14 to 20), thrown down
    the line at `*charge-shove*` (11 m/s) and up at `*charge-lift*` (3), a raised shield knocked
    aside for `*charge-guard-break*` (1.2 s; blocked, a quarter of the damage and the stamina); then
    it stands `*charge-recover*` (0.7 s) and the mace follows. Thrown into a wall, the player takes
    the impact as well ("Impacts" under `src/creature.lisp`): 16 from the charge and 6 from the wall
    behind, in the test hall;
  - **lava, water or a drop** deeper than it steps (`charge-edge-ahead-p`; no floor inside a wall
    is the wall): it stops short;
  - **another creature**: bowled aside once a charge (`bowl-aside`, `charge-bowled`),
    `*charge-bowl-damage*` (3 to 5) and `*charge-bowl-speed*` (8 m/s) off the line, mostly sideways,
    and the run goes on; one too heavy to move holds it up, and after `*charge-stall-time*` the run
    ends;
  - **a wall**: it crashes (`crash-charge`): sparks and grit off the face (`wall-sparks`), dust, a
    camera kick (`*charge-camera-shake*` within `*charge-shake-reach*`), `maul-guard-break`, and it
    reels (`reel-from-charge`, `reel`) `*charge-crash-reel*` (1.5 s), its guard down so spells reach
    its front: the punish window. It shows the strip's crash frame for `*charge-crash-pose*`
    (0.45 s; `crash-pose`, with `flinch-p` NIL meanwhile), then the flinch's stagger.
  On ice the run's speed goes on as its `momentum` (`end-charge`), so it skids.
- **Answers.** The spear's thrust: `charging-p` is true for the run, so from behind or the side the
  counter works as on any charge (`impale` ends it); from the front, where the shield covers it, the
  thrust **sets the spear against the charge** (`brace-against-charge`, spear.lisp): no harm to it,
  the run stops dead and it reels `*charge-spear-reel*` (1 s), the crash frame first. The maul's earthshake flinches it out
  of the run, a full blow knocks the guard aside. A bash or sweep from the front glances as ever.
  A flinch, a reel, a vortex (`break-flight :after`) or its death ends a charge.
- **Boss and elites.** The Black Knight (`knight-boss`, `(boss knight)`: it doesn't leap) charges too: its
  powers come first in `special-attack`, then the charge; its damage is × `*boss-damage-scale*`
  (`charge-damage`), its reels shorter (`charge-reel-time`: `*charge-boss-crash-reel*` 0.6 s,
  `*charge-boss-spear-reel*` 0.5), and Haste and enrage speed it through the scaled `dt`, as an
  elite's haste does. In its phase two it casts the shield aside (`:cast-shield`): from then on its
  charge meets the spear's counter from the front, not the brace, and it wears its look without the
  shield (`apply-knight-look`, "Monster sprites"), the shield lying flat on the floor beside it. Its
  phase-two speed lengthens its steps (`stride-scale`, `*knight-boss-stride-haste*`) as well as
  quickening them, and its walk without the shield has its own stride (`*bare-knight-stride*`).
- **Saving**: `charge`, `charge-yaw`, `charge-left`, `charge-stall`, `charge-bowled` and `crash-pose`, besides
  the ability-user's `ability` and `cooldowns`; a save mid-run loads mid-run. `tools/hd status`
  shows `charge:windup` or `charge:running` beside a knight's brain. `*charge-debug*` logs every
  charge, refusal and stop. Its run holds the `shield-scrape` loop at its feet (`scrape-sound`,
  `*charge-scrape-soft*` as loud off a floor that throws no sparks); its other sounds are reused
  (see `audio/sfx.md`).

To try it on the debug level: `(setf *debug-hall-monsters* t *debug-level-monsters* (list 'knight)
*charge-debug* t)`, Debug level, then stand 6 m in front of it, in the hall's east (the west has
the lava pit, which it won't run across), and `(let ((k (aref *creatures* 0))) (setf (alert k)
30.0 (getf (cooldowns k) :shield-charge) 0.0 *charge-chance* 100))`. `(charge k)` is `:running`
during the run: move the player 2 m aside then for a miss into the south wall.

### The necromancer

The `necromancer` (necromancer.lisp) hunts from range as the acolyte does, backing off within
`keep-away` (5 m), but it has three abilities, and its `hunt-from-range` picks one, in order:

- **Raise** (cooldown 7 s): the nearest corpse within `*raise-range*` it can see that is
  `raisable-p` (dead past its `death-duration`, not gibbed, with `gibs`; so not the acolyte,
  which burns). It turns to the corpse and channels for 2 s (the cast's held frame), the
  corpse twitching (`stirring`) under a growing green lamp; a hit that pains it breaks the
  channel, and it tries again later. Released, it tears the corpse apart (`tear-apart`, the gibs as a blow
  would) and stands a `skeleton-warrior` up out of it (`spawn-raised-skeleton`): `summoned`,
  `rising` for its death strip played backwards (`show-rising`, no thinking meanwhile), then
  alert. There's no cap on how many: kill them fast or go for the necromancer. A skeleton cut
  down leaves a pile of bones that can be raised again; one shattered (gibbed, which its low
  `gib-overkill` makes likely) is gone, so the supply is finite.
- **Grave circle** (cooldown 14 s): the player within `*nova-range*` and in sight. A short
  cast, then `grave-spikes` is drawn on the floor under the player as they stand at release
  (spells.lisp). It strikes 2.5 s later whatever happens to the necromancer, for 14 to 22 and a
  shove away from its centre (back from where they face, if they never moved), and no shield
  stops it, so it makes the player move; and it hurts the necromancer's own living allies.
- **Grave skull**, otherwise: homing, 6 m/s, turning 1 rad/s.

Its cooldowns run in its tick (`cooldowns`, by name), from when an ability takes effect. Its
spells spare the undead (`spares-p`, `undead`). `reset-run` takes summoned creatures out of
`*creatures*` instead of reviving them, and the test level's revival skips them. On the
test level the necromancer stands at the back of the hall, behind the imp; set
`(setf *revive-time* nil)` so corpses stay down for it, kill the imp with
`(hurt (aref *creatures* 0) 30)` (no overkill: a corpse, not gibs) and set it hunting with
`(setf (alert necromancer) 30.0)`.

### The imp

The `imp` (imp.lisp) is the monster met most (`*spawn-pool*` weight 3), small, quick and craven.
Every trick has a tell and an answer. `skittish-p` is NIL for an imp boss, which keeps only the
pounce.

- **Pounce** (`special-attack`, `start-pounce`): from `*pounce-min*` to `*pounce-max*` (3 to 7 m) it
  crouches `*pounce-windup*` (0.45 s, attack frame 0) and leaps, the leaper's arc with the imp's
  numbers (0.7 m up under `*pounce-gravity*` 22: 0.5 s for 5 m), every `*pounce-cooldown*` (5 s).
  Coming within `*pounce-reach*` of the player in the air it claws (`pounce-strike`, from its
  `keep-height :after`: `*pounce-damage-scale*` of its claw) and bounces off. The raised shield takes
  the claw and throws it down (`knocked`, then `downed` for `*imp-downed-time*`, the flinch's stagger
  frame pressed flat), and so does any blow that lands while it flies (`knock-down`, from
  `react-to-hit`). A bash in the crouch interrupts it like any wind-up. `hurt-player` returns
  whether the shield took the blow.
- **Flank leap** (`start-flank-leap`, asked before the pounce in `special-attack`): an imp in
  front of the player (within `*flank-leap-front*`, 1.1 rad, of their facing, `*flank-leap-min*` to
  `*flank-leap-max*`, 1.5 to 7 m) leaps past or over them to a free spot at their side or back,
  with no claw in the air. Only when the front is held (`front-taken-p`: a packmate in reach there,
  claiming a spot there, or pouncing) or the raised shield faces it; only in a pack
  (`*flank-leap-courage*` 1.1, more than a lone imp's whole health); one imp of a pack at a time;
  on the pounce's cooldown, so it is one or the other; never a boss, a thief or a fleeing imp; and
  from level 2 of a run on (`(level-ability-p :flank-leap)`, the run level's `:abilities`; always
  off a generated level). `*imp-flank-leaps*` NIL turns it off. `plan-flank-leap` tries the back, the
  back quarter on its own side, the other, then the sides, each free in `attack-slot`'s sense
  (`slot-free-test`, creature.lisp), at the attack spot's radius, then `*flank-leap-radii*` (1.6
  and 2.4 m); the spot must be `open-spot-p` with no body on it. Its arc is the pounce's low one
  where that misses every body, else a vault `*vault-rise*` up (2.4 in a 4 m room, capped under the
  ceiling, `leap-apex-under`): `arc-clear-p`'s `:bodies` sweeps its box past the player and its
  packmates. Over the head it must come down 1.6 to 2.4 m behind them (it reaches the 1.9 m it
  needs there only 0.25 s from the ground). In a 3 m corridor it can't vault (its feet reach
  1.4 m), and the player fills too much of it to leap past, so it doesn't leap there. In flight it passes packmates that moved into its way since (`leap-passes-bodies-p`, in
  `fly-leap`) but drops if the player steps into it. The tell: the crouch is longer
  (`*flank-leap-windup*`, 0.55 s), lower (`*flank-leap-crouch*`, `attack-squash`), turned to where
  it will land, and screeches (`:vault`, `imp-alert`, not the pounce's `imp-claw`); the landing
  thumps (`step-light`). It claims the spot it lands on (`slot-yaw`), stands `*flank-leap-recover*`
  (0.25 s), and within `*flank-leap-strike-reach*` (1.8 m between bodies) goes straight into its
  claw, lunging in: about 0.6 s from landing to the blow. `flank-leaping` is the landing's yaw from
  the crouch, `:landed` until it sets off again, and is saved: a save with an imp 2.2 m up
  over the player's head (run seed 6, level 2) loaded with it at the same point of its arc, and it
  landed and clawed as the unsaved game went on to, blow for blow. The spear's counter and any blow in
  the air knock it down as they do a pounce; over the head nothing reaches it.
- **Hit and run** (`release-attack`): after every claw it springs back `*imp-spring-speed*`
  (6 m/s, about 1.3 m) on its `momentum`, `*imp-spring-angle*` to one side, and gives up its spot
  (`ban-slot`), so it comes in again from elsewhere. Its `attack-pause` is 0.35 s.
- **Morale** (`courage`, `test-courage`, from `react-to-hit` and a packmate's `creature-died`): its
  share of health plus `*imp-pack-courage*` (0.3) a live imp within `*imp-pack-radius*` (8 m).
  Below `*imp-break-courage*` (0.5), once a life (`shrieked`), it stands `*shriek-time*` throbbing
  pale (attack frame 1), then `raise-alarm`: every creature that fights within `*shriek-range*`
  (15 m) on its storey hunts for `*shriek-alert-time*`. It then runs (`fleeing`, `*imp-flee-time*`, at
  `*imp-flee-speed*` its chase speed): `flee-path` floods `*flee-walk*` for the cell furthest from
  the player along a walk that comes no nearer them, else a `retreat` step; past
  `*flee-safe-distance*` it stands and watches. With nowhere to go it fights (`cornered`). A lone
  imp breaks below half health; one with a packmate below a fifth, or when the mate dies.
- **Thief**: a claw that lands unblocked, with `*imp-steal-chance*` (35 percent, on
  `*roll-random*`), takes one consumable (`steal-item`, inventory.lisp: a potion, scroll or flask, its kind drawn alike
  from those the bag holds, whatever Q is bound to) and the view
  flashes `*stolen-flash-color*`; a wandering imp goes for a pickup of `*stealable-kinds*` (herbs, shards, potions, flasks and scrolls) within `*thief-sniff-range*`
  (`wander`, `seek-loot`, `reach-loot`) and takes it (`taken`), but only with the player within
  `*thief-witness-range*` (15 m) on its storey: left to wander unseen, 13 of a level's imps had
  carried off its pickups in three minutes. `stolen` is the pickup kind it
  carries (`stolen-count` how many of its item: one from the bag, a floor pickup's own count), shown over its head by a `carried-loot` (pickups.lisp, `*loot-scale*`). Carrying, it
  holds back (`holds-back-p`, which `think` asks before striking) and runs from a player within
  `*thief-keep-away*`, fighting only when cornered. Dead (`creature-died`, from `hurt` and `burn`), it
  drops it as a new pickup (`drop-loot`), past `*built-pickups*`; `reset-run` takes those away
  (`restore-pickups`) and a save keeps them (`:drops`).
- **Packs**: `place-block` notes each imp it spawns in `*pack-leaders*`, and `spread-packs`, in
  `build-level` after the nav grid, gives `*imp-pack-chance*` (0.6) of them one more imp, or two
  (`*imp-pack-three*`), `*pack-spacing*` to their sides (`pack-spot`), drawn from the level's seed by
  a state of its own, so layouts and saves stay put.

To try it on the test level (with `*debug-hall-monsters*` on, the hall imp is `(aref *creatures* 0)`, its packmate `(aref *creatures* 8)`): stand 5 m
off and `(setf (alert imp) 10.0 (idle-timer imp) 0.0)` for a pounce (`*leap-debug*` logs it), with
`(setf (block-held *player*) t)` to see it thrown down; `(hurt imp 18)` on a lone one for the
shriek and flight; `(setf *imp-steal-chance* 100)` and `(give-item *player* :health-potion)` for a
theft. For the flank leap, on the debug level (any level but a generated one allows it) stand 4 m in
front of the two hall imps with `*leap-debug*` on and set both hunting with
`(leap-cooldown imp) 0.0`: one pounces or comes in, and the log says where the other leaps ("flank
leap 3.14 rad round, 2.4 m off, apex 2.40"), or why not. `tools/hd status` shows each imp's brain.

`tools/imp_surround.sh [TRIALS] [MODES]` measures how a pack of three surrounds the player
(`tools/imp_surround.lisp`, loaded into the running game): on the debug level with only its imps,
the player, health topped up, either tracks the nearest imp (`track`: turning to it at 3 rad/s and
backing off 2 s in 4) or faces north and strafes (`strafe`), 20 s a trial, with the flank leap off
and on and the shield down and up. It prints the seconds imps stood in reach in front, at the flank
and at the back, the claws from each and those blocked, the flank leaps and those cut short, touches
between imps, and when an imp first stood at the flank or back. Imps steal nothing while it runs
(`*imp-steal-chance*` 0, put back after): the debug level's flasks and scrolls made every imp a thief by the
third configuration, and a thief keeps away, so the pack stood off.
Over 5 trials of each, the flank leap made 4.2 leaps a trial against a tracking player with the
shield down, 5.2 with it up, 1.6 and 3.4 against a strafing one; 6 of those 72 were cut short. With
it, the share of the time imps stood in reach at the flank or back rose from 37% to 43% against the
tracking player with the shield down (claws from the back 0 to 0.8 a trial, the first flank or
back contact 3.8 to 2.9 s), from 79% to 86% and 79% to 84% against the strafing one, and fell from
51% to 48% against the tracking player with the shield up, where it turns to each imp as it lands.
Walking round already put the pack at the player's flank: the leap gets there about a second
sooner, more than it changes where the pack ends up. Touches between imps: 3.0 to 6.0, 10.8 to 5.0,
5.4 to 7.0 and 8.0 to 8.8 a trial.

### The bloodroot

The `bloodroot` (bloodroot.lisp) is a heart-bulb 1.4 m tall, rooted in the floor (`rooted-p`): it never
walks (`wander` only waits, its hunt never closes in or backs off), its `momentum` is zeroed every tick,
no vortex takes it, a riftwalker never calls it (`callable-p`), and it turns to what it would hunt, so it
notices all round. 110 health, pain 10. It spawns on the third `*run-levels*` entry only: its pool, and
the `hall`'s and `crypt`'s named spawns (`bloodroot|...`, which the pool filter drops on earlier
levels, so their picks stay); a settlement before the last level borrows that level's pool without it
(`*last-level-kinds*`, `settlement-keys`, run.lisp). It isn't in `*spawn-pool*`: the debug hall
spawns one by name, west of the middle, after every other `debug-spawn`. Its body (0.6 m) can stand in
a way, on a cistern's 2 m ledge or between a vestry's benches: `build-level` takes out every one whose
body alone cuts a doorway off from the spawn point (`uproot-blockers`, kit.lisp, after `spread-packs`;
it draws nothing, so the layout stays), and `tools/levelcheck --strict` fails a level where one still
does. Over run seeds 1 to 60 it was 183 bloodroots on 57 of the 60 last levels before uprooting, 4 of
them in a way; none on any other level or in the settlement. Its sounds are `bloodroot-*`,
`seed-impact` (its root diving into the floor), `bloom-swell`, `bloom`, `root-drink`, `snare-*`,
`roots-burn`, `burrow-rumble` (a loop at the burrowing root's head, `burrow-sound`) and `burrow-erupt`
(`audio/sfx.md`). Its lamp (`update-bloodroot-light`) is a dim red glow at rest, swelling to
`*bloom-light*` through a Bloom's tell, and out once it is dead.

**Its roots.** A `root-carpet` (not an entity: the bloodroot owns it) is a window of the nav grid's
cells round where it grew from, every layer, each empty, rooted or burnt (and a rooted one frosted
for a while). It grows a ring every `*root-ring-time*` (0.4 s, halved in Glut, faster for a haste
elite; `root-speed`) while the bulb hunts, from its frontier through `nav-step` at a thin body
(`*root-body*`), so never through a plugged doorway, over lava or into water, out to `*root-reach*`
(10 m; the Mother Root's 20). Each ring its edge, a circle round where it grew from
(`carpet-spread`, saved), moves out `*root-spread*` (0.1 m, 0.25 m/s), and a frontier cell grows only into
neighbours inside it, so it spreads round rather than in the squares a cell's eight neighbours make;
toward its target or a floor splat within `*root-lean-reach*` the circle bulges, up to twice as far
straight toward one (`lean-factor`), and a burst of rings (its first three, a Bloom's surge, a seed's)
moves it twice as far all round. A rooted cell beside a wall
notes the wall's face and how high it goes (`find-walls`), and the roots climb it to `*root-climb*`
(2.5 m) over `*root-climb-time*`, a look only. The arena's gate, a solid the nav grid doesn't know,
is checked by `solid-at`. `roots-at x y z` is the bulb whose live roots a point stands on.

**Underfoot** (`feed-on`, only its target: monsters cross unharmed). Grounded on its roots, the
player is slowed `*root-slow*` (a `:slow` status) and drained `*root-drain*` (3) a second, taken
every `*root-drain-tick*` as whole points (`hurt-player ... :shove NIL :unblockable T`), the bulb
healing what they lost. `*snare-stand*` (1 s) on them, unless `snare-guard` still runs, starts the
**snare** (the player's `snare`, player.lisp): a `*snare-tell*` (1.1 s) tell, `*snare-sprites*` (6)
`snare-sprite`s, 1.4 m roots, shooting up out of the floor in `*snare-rise*` and writhing in a ring
`*snare-sprite-ring*` (1.1 m) round the feet, far enough out that they reach the lower third of the
view looking straight ahead (closer in, they stood under the view). Off the floor at any moment of
the tell (a jump) or more than `*snare-reach*` from where it started, the roots close on nothing.
Otherwise they hold (`snared-p`: no walk, run or jump, on ice too; hands and casts work) for
`*snare-hold*` (1.5 s) at `*snare-drain*` (8) a second, taller roots (2.2 m, `snare-grip`) surging up
in the tell's place, arching over and coiling, over half the view's height. Any blow of the player's
as it lands, not as it is pressed (`break-snare`: the swing's hit frame, `swing-hit` in
`update-weapons`, so a slash, a thrust and the maul's blow; a bash's, a sweep's and the earthshake's,
`bash-strike`; a spell's release, `release-spell`, and a beam's first strike), the earthshake also
tearing up the roots within its reach (`tear-roots`), fire or frost reaching the cell, or the bulb's
death free the player; each starts `snare-guard` (`*snare-guard*`,
2.5 s). The status icons show it (`:snare`, first in the row, a red border): blinking through the tell,
steady while it holds, with its seconds left.

**Drinking** (`drink-splats`), made to be seen: dark blood on the red carpet was lost even drawn over
it (the roots lie `*root-floor-lift*`, 2.5 mm, under the splats). Every `*drink-scan*` a splat lying
on its live roots (a floor splat over a cell, a wall splat beside one below the roots' climb) starts to
glow (`set-splat-glow`, bit 6 of the splat's side, which the blood shader draws lit from within in
bright crimson, pulsing `*splat-glow-rate*` a second). After `*drink-delay*` (1 s) glowing it is drunk
(`start-splat-drink`, `start-drink`): for `*drink-time*` it sends up `*drink-motes*` blood motes and
`root-drink` plays, then the splat itself, made round (`flow-splat`, gore.lisp: bit 7 of its side,
which the roots' scan leaves alone), slides along the floor straight to the bulb at
`*drink-flow-speed*` (4 m/s; `carry-splat`, `move-splat`), and dissolves as it arrives. A wall splat
dissolves where it is and a flowing one of its blood sets off from the floor at its foot
(`spawn-flowing-splat`). Under it the roots and tufts glow: round drops, the leading one
`*drink-flow-width*` across its radius and two smaller ones trailing it within `*drink-flow-tail*`,
hot pink at the head, stepped in whole texels (`drink_glow` in both root shaders, from uniform arrays
of `*max-drink-lanes*`, `set-drink-uniforms`). A bulb dying or reviving dissolves the splats it was
carrying (`spill-drinks`). As it arrives (`drink-arrives`) the bulb
flushes red for `*gulp-time*` (`own-tint`) and heals `*drink-per-area*` of the blood's area, at most
`*drink-max*`. A splat drunk within `*drink-merge*` of one not yet on its way joins it, and a bulb has
`*max-drinks*` under way. Its `drinks` and `gulp` are saved. `*glut-drink*` (15) arriving within a second
sets off Glut. Its own wounds spray sap (`:drain` embers), not blood (`bleeds` NIL), or it would heal
off every hit.

**The burrowing root**, its attack (`:burrow`, cooldown `*burrow-cooldown*` 3 s, 1.5 in Glut, first
after `*burrow-first*`; `attack-damage` its harm, so it hunts): at a target in sight between
`*burrow-min*` (2 m) and `*burrow-range*` (20 m), on the spit strip's frames, a root runs under the
floor at `*burrow-speed*` (9 m/s) toward where they stood (`start-burrow`, `update-burrow`), throwing up
grit, sparks and dust as it goes and leaving a trail of roots bursting up behind it (`sprout-trail`,
`burrow-root`: every `*burrow-trail-step*` a tuft of the `root-tendrils` strip within
`*burrow-trail-jitter*` of its line, every `*burrow-spike-every*`th a tall thorned root of the snare's
strip, each rising over `*burrow-rise-time*`, standing and sinking back over `*burrow-sink-time*`;
a save leaves them out). It erupts there (`end-burrow`, `burrow-erupt`): a patch of roots grown at once
(`plant-seed`, `*burrow-rings*`, `*seed-patch-radius*` 1.25 m) that drains and snares as the main
carpet does and lasts `*seed-patch-time*` (12 s), shrinking over its last second (a bulb keeps
`*max-seed-patches*`, 4); its harm (5 to 8, no shield) to a player within `*burrow-reach*` (1.2 m) on
the floor, and the snare's tell under them. A sidestep or a jump dodges it; a wall, a gap or a step stops
it, a liquid doesn't: it runs on under it, the surface over it spitting sparks and embers (lava) or
droplets (water) with a sizzle or splash every 0.2 s (`stir-surface`), so it is seen coming across. It is saved (`burrow`). So it fights at every range with one attack, and its patches
are how its roots reach a player who stands off. **Bloom** (`:bloom`, cooldown 20 s, first after `*bloom-first*`): with the target within
8 m in sight, or `*bloom-crowd*` (4) bodies in reach past `*bloom-crowd-gap*`, a 1.2 s tell (the
clench held, its lamp swelling red, motes drawn in, `bloom-swell`; a flinch breaks it), then `bloom`,
a drain nova of `:nova-radius` 8 m (`*bloom-radius*`) that spares only the bulb and no shield stops
(`*unblockable-spells*`). It heals the bulb all it drains (`drain-share` 1), its own side's too; then
its roots surge `*bloom-surge*` rings and it gluts. **Glut** (`*glut-time*`, 6 s): roots twice as
fast, burrowing twice as often, and the sprite washed red, pulsing 0.35 to 0.5 twice a second
(`own-tint`, creature.lisp, after the flash and status tint, only where stronger).

**Fire, frost and the maul.** `touch-roots at radius element`, from `strike-skins` (skins.lisp:
bursts, novas, a projectile's impact at 1 m at least, a beam's end, the firestorm's pulses): fire
burns the rooted cells there (burnt, regrowing from their neighbours after `*root-burn-hold*`), frost
holds them for `*root-frost-time*` (no growth, drain or snare; drawn rimed), `:tear` (the earthshake)
as fire. A rime patch over a carpet holds the cells under it (`frost-under-rime`, each ring). Its
death withers every carpet over `*root-wither-time*`.

**Drawing.** One `root-floor` (`add-root-floor`, `setup-scene`) draws every carpet from one buffer:
a quad per rooted cell on its floor and one up each wall beside it, as high as the wall goes. Each
corner carries its cover, the share of the four cells round it that are rooted, and the shader cuts
the edge where cover falls short of a hashed threshold in clumps of texels, so it is ragged rather
than square; each vertex carries when its cell rooted, and the shader spreads it in over
`*root-grow-in*` and climbs its wall from then on `*root-clock*`. So the cells are written only when a
carpet changes (`*roots-dirty*`), 0.2 ms for a full carpet of 1032 cells (each cell's floor is kept,
`carpet-floors`, and the loops are typed). The texture is `bloodroot-roots` (`data/textures/bloodroot.png`,
keyed to see-through), lit as floors and walls are. Measured with 1032 cells and their walls
filling the view, world frozen, vsync off: GPU 3.69 ms a frame against 2.40 without the root floor.
Lying flat, dark red-brown on a brown floor, the carpet was easy to miss, so it stands up and glows.
**Tufts** (`root-tufts`, `*root-tufts*`, entered with the floor and written with it, `write-tufts`):
on `*root-tuft-share*` (0.55) of the rooted floor cells one of the eight tufts of the `root-tendrils`
strip (`data/sprites/bloodroot/tendrils`, 25 to 50 cm), picked, placed within `*root-tuft-jitter*` of
the cell's middle and sized within `*root-tuft-scale*` by a hash of the cell (`tuft-hash`, so a rewrite
puts it back where it was), turned about +Y to face the camera plane as a billboard is, its tip
swaying by whole art pixels; it rises out of the floor over `*root-tuft-grow*` once its cell roots
(staggered by up to `*root-tuft-stagger*`) and sinks back as its carpet withers, the floor hiding the
rest. 599 tufts on a full carpet, rewritten in 0.12 ms with nothing allocated; GPU 4.9 ms a frame
against 4.2 without them, the whole carpet in view. **The heartbeat**: in both shaders the veins (the
texture's saturated reds, `root_beat`) glow unlit, fogged as lamp light, at `*root-vein-glow*` and
flare by `*root-beat-glow*` as a lub-dub every `*root-beat-period*` (1.3 s) runs out from the bulb at
`*root-beat-speed*` (6 m/s; each vertex carries its distance from its bulb), stepped in quarters;
frost puts it out.

**Saving.** `root-state` turns its carpets into plain data (cells by window index, how long ago they
rooted, burn and frost left) and back, finding their walls and frontier again on the rebuilt nav grid;
the player's `snare` and `snare-guard` are saved too. **Elite and boss**: `elite-bloodroot` (haste
grows its roots faster; never `:warded`, since it always faces the player); the Mother Root,
`bloodroot-boss` (traits `:caster :rooted`: no leap, blink, tornado or ward), whose roots don't spread
(`root-spreads-p`): its main carpet, the whole arena's window, holds only what its **root snake** lays.
The snake's head (`root-head`, `update-heads`, `steer-head`) comes up at its body and runs over the
floor after its target at `*head-speed*` (1.5 m/s, × `*head-glut-speed*` 1.5 in Glut), turning at most
`*head-turn*` (1.5 rad/s, three times that within `*head-close*` of its goal, so it strikes rather than
circling a target that stands): it never backs up, so a player lures it off and has its way back to
strike the bulb. Lured 10 m off, it came back to sword reach in 6.9 s (5 to 5.7 s at 2.5 m/s). It
follows a plan of its way on the nav grid (`head-way`, `plan-head-way`, every `*head-path-time*`), round
lava pits and walls, and goes straight for its aim within `*head-close*` of it. Behind it lies a trail
`*trail-width*` (1.5 m) across whose cells die `*trail-life*` (5.5 s) and up to `*trail-jitter*` after the
head last passed (`lay-trail`, `age-trail`: a rooted cell's `hold`), draining, slowing and snaring as
roots do; reaching its target (`*head-reach*`) the head starts the snare's tell at once (`head-catch`).
It slides along walls and round pits, never into a liquid (`head-floor`, which judges footing by the nav
grid's cells, hazards and water as its plan does; judged by the exact point, it refused the corner of a
pit its plan cut across, was boxed in, and dived again and again), and boxed in for `*head-stuck*`
it dives and comes up at the bulb `*head-emerge*` later (`dive-head`, `raise-head`). Fire reaching it
stalls it `*head-burn-stall*` (1.5 s), frost `*head-frost-stall*` (3 s), only fire landing within
`*head-hit-margin*` of it and then not again for `*head-stall-guard*` (4 s; Fire Bolts thrown at the bulb
past it had held it where it lay), the earthshake tears it back
under the bulb (`touch-heads`), and it veers to a splat on the floor within `*head-blood-reach*` ahead
of it (`head-blood`). It shows as two tall writhing roots and the burrow's tufts and spikes, and rumbles
(`show-heads`). In phase two (`heads-wanted`) a second head comes up on the other side; it makes for a
point `*head-flank*` (3 m) to the target's side away from the first while it is far off (`head-aim`), and
steers off the first within `*head-spacing*` (3.5 m; `head-want`), so the two never run over each other:
round a player standing still they kept 1.6 m apart at the least. Its burrowing
root comes only at a target `*mother-root-burrow-min*` (6 m) from its middle or more (`burrow-min`), aims
`*mother-root-burrow-lead*` (half) of the player's velocity over its run ahead of them (`burrow-aim`), and
erupts as a patch lasting `*mother-root-patch-time*` (6 s; `seed-patch-time`); like any bloodroot's, it
runs on under lava and water (stirring their surface), so a pit is no cover from it; a Bloom no longer surges
its roots. Unlike its kind it takes fire as anything else (`element-resistance`, not half again): the free
Fire Bolt from anywhere had won three fights alone in under a minute. Saved: `head-state`. Kill gold 18; it teaches drain (`taught-effect`).

The debug level lays puddles of blood round each bloodroot as it is built and whenever one revives
(`lay-debug-blood`, `*debug-blood-spots*`, 2.5 to 7 m off), which its roots reach and drink one after
another. To try it on the debug level: `(setf *debug-hall-monsters* t *debug-level-monsters* (list 'bloodroot))`,
Debug level, then `(setf (alert root) 30.0)` with `root` the bloodroot in `*creatures*`;
`(rooted-count (carpet root))`, `(patches root)`, `(snare *player*)`; `(start-ability root :bloom)` for a
Bloom, `(start-glut root)`, and `(strike-skins :fire (vcopy (feet *player*)) 1.5 nil)` to burn.

### The ogre

The leap belongs to the `leaper` mixin (its slots, `keep-height`, `attack-step`, `show-own-pose`,
`try-leap`), so a knight boss leaps too, and the imp pounces with it; a leaper with no
`leap-animation` poses with the first three frames of its attack strip. Its limits and timing are
generics whose defaults are the ogre's parameters (`leap-min-distance`, `leap-max-distance`,
`leap-max-rise`, `leap-max-drop`, `leap-rise`, `leap-min-rise`, `leap-max-speed`, `leap-gravity`,
`leap-windup`, `leap-recover-time`, `leap-cooldown-time`), and what a landing does is `leap-landed`
(the ogre's quake by default). `*leap-debug*` logs every leaper, by class.

The `ogre` (ogre.lisp) is the big one: 2.7 m tall, a body 1 m out from its centre, 120
health, slow, barely moved by knockback (0.15). It fits the 3 m doorways, corridors and
stairs, not `narrow` doorways, 2 m stair shafts or the narrow passages of caves, so it is the
creature that can't follow the player everywhere; with no path it stands facing the player
and tries again (`chase`'s fallback). Nor can it climb the kit's `stair`: one tread up from
the 3 m doorway at its foot, its head is above that doorway's 3 m ceiling, which its 1 m
reach still overlaps. The high quarter's stairs are made for it (see "Blueprints"). Two attacks:

- **Leap** (`special-attack`, which `hunt` asks before anything else; cooldown
  `*leap-cooldown*`, 6 s): with the player 4 to 12 m away across, at most 2.5 m up or 6 m down
  and in sight, `plan-leap` takes the cell under the player its body fits
  (`nav-nearest-fitting`) and an arc to it under `*leap-gravity*`, its top `*leap-apex*` (2 m)
  over the higher end, lowered under the lowest ceiling along the way, and refused under
  `*leap-min-apex*` or faster than `*leap-max-speed*`; then it sweeps its body along the arc
  (`arc-clear-p`), so a leap never passes through a wall or ceiling. Near either end it ignores
  a step's worth over its feet, as a walk does (`arc-lift`, also in `fly-leap`), so a leaper takes off
  from a pit or lands in one: an imp, as wide as the arena's 1 m grooves, couldn't leap out of one
  before. In a 4 m room its feet
  rise 1.2 m; in a 3 m corridor it can't leap. It crouches for `*leap-windup*` (the warning),
  then flies (`fly-leap`, from its `keep-height`, which runs every tick, so a hit can't leave
  it hanging), aimed at where the player stood. A wall or body in its way (the player's)
  cuts it short, and it drops (`drop-ogre`). Landing (`land-leap`) it `quake`s: everything
  with its feet within `*quake-reach-height*` (0.4 m) of that floor and within
  `*quake-radius*` (3.5 m), the player and its own allies alike, takes `*quake-damage*` and is
  thrown away, full against its body and nothing at the rim; the player is thrown up as
  well (`*quake-player-lift*`), since a shove on the ground dies in a tenth of a second.
  Jumping as it lands dodges it all; the shield doesn't (`:unblockable`). It stands
  `*leap-recover*` (1.2 s) after.
- **Slam** up close: the timed blow, and a hit throws the player back and up (blocked, it
  knocks the shield aside for its `guard-break`)
  (`hurt-player`'s `:shove` speed and `:lift`; `shove-player` does it without damage). The
  maul's impact, `*slam-impact*` in front, shoves everything within `*slam-quake-radius*`
  (no damage), so a near miss still shoves the player.

It sees `sight-rise` (6.5 m) up and down, not 3. `*leap-debug*` logs every leap, every refusal
and why, and what each shockwave hits. On the test level it stands in the hall's east, by
the annex doorway (it fits the lower room, not the stair shaft). Generated levels have it
from level 2 on (level 1's pool has none, which keeps out the high quarter too: see `:pool` under
"A run"), from `any`, the `hall`'s choice and the high quarter's own spawns; the `cavern`, `balcony`,
`ice-cavern` and `ice-grotto` spawn `any-ogre`, since one there couldn't reach its own
doorways (`check-kit` with `*spawn-pool*` set to only ogres checks every block for it).
Each block fits it, but the way to the start may not (a `stair`, a cave passage, a `narrow`
doorway, the far bank of a river): one stranded there guards its part of the level, and
`check-reachable` warns. It guards a hoard too (`place-hoards`, loot.lisp): `build-level` passes
`check-reachable`'s stranded ogres (`hoard-guard-p`: elites too, not bosses or the summoned) to
`place-pickups`, which, last of all the pickups so the others keep their places in `*pickups*`, lays
a found item that is never plain (an enchanted sword, spear or maul, or a generated rune;
`make-hoard-loot`) and a pile of `*hoard-gold*` coins on the floor `*hoard-behind*` (1.5 m) behind
its spawn point, by its facing then, `*hoard-spread*` apart (`hoard-points`: nearer or turned toward
its side where a wall is in the way, never in front, on the spawn point at last; floor the player
fits on and can get to). Its 2 m wander keeps it by the hoard. Each hoard logs a line ("OGRE at ...
guards a sword: Shock Edge and 104 gold."). Over run seeds 1 to 8 on the last level, 8 hoards. Over seeds 1 to 30 at each of a run's three depths, 109 of 347 ogres
were stranded, and no other creature.
`*ogre-dust*` names the effect animation puffed round a landing and the slam's impact
(`ogre-dust`, preloaded by `setup-scene`; NIL for none).

`tools/hd '(game (show-nav))'` lays green tiles on the cells within 8 m of the player that
an imp-sized body fits; `(show-nav :radius 1.0 :height 2.5)` shows a bigger one, and
`(hide-nav)` or a reset clears them; `(show-nav :radius 1.0 :height 2.7)` shows the ogre's. `tools/hd status` shows each creature's `brain`
(`idle`, `walking` or `attacking`).

### The rime hag

The `rime-hag` (hag.lisp) is the frost caster, an `ability-user` that hunts from range: 1.7 m, 30
health, pain 30, a slow hobble (`walk-speed` 1.0, `chase-speed` 1.7), `keep-away` 3.5 m. She is
the first caster that punishes a player who closes in. Her `hunt-from-range` takes, in order:

- **Frost nova** (`:frost-nova`, `hag-nova`, cooldown `*hag-nova-cooldown*`, 9 s): her target
  within `*hag-nova-trigger*` (3 m), on a floor and not swimming. The tell is a 1.0 s gather
  (frames `(0.3 0.7 0.25 0.4)`, hit frame 2, the nova strip's hunched frames): `hag-gather` plays,
  a cold lamp swells (`*hag-gather-light*`), frost motes are drawn in toward her chest
  (`update-gather`), and her pain chance is `*hag-gather-pain-bonus*` (20) higher. Then a frost nova
  bursts round her chest, reaching 5 m (the spell's `:nova-radius`): 8 to 12 frost, a 35% slow for
  3 s and knockback 4, striking her allies too, and a rime patch round her feet. A run (7 m/s) from
  3 m is out of reach in the gather; a walk barely. A raised shield takes the damage but not the
  slow. A bash in the gather interrupts it three times in four (`winding-up-p`: her 30, the gather's 20
  and the bash's 50, at most `*max-pain-chance*`), and the earthshake's flinch always does.
  The spear's 3.5 m reaches her from outside the trigger.
- Backing off a target within `keep-away` (`retreat`).
- **Rime shard** (`:shard`, `rime-shard`, `throw-shard`; `shard-spell` names it): a frost projectile,
  10 m/s, 4 to 6 and frost's chill, on the player's frost look, aimed at the shins
  (`*shard-aim-height*`, 0.25 m over the feet), so one that misses a target that moved bursts on the
  floor near where it stood. From level 2 of a run (`(level-ability-p :rime-field)`) every shard lays
  a rime patch where it bursts, on a body round its feet (`spell-impact`, `lay-shard-rime`;
  `lay-frost-patch`, skins.lisp): `*shard-rime-radius*` (2.5 m) for `*shard-rime-time*` (6 s), the
  Winter Crone's `*crone-rime-radius*` (3.5) for `*crone-rime-time*` (8), freezing her foes on it for
  `*rime-freeze*` (1 s) and icing the walls round it; a shard landing by her own patch renews it. Her
  rime field, once a slower ball apart from the shards, is gone (`rime-field` is kept as a name for the
  shard, for saves). Absorb swallows a shard for mana, but its rime spills under the player all the
  same (`note-absorbed`); then she **shuns** the player (`shuns-target-p`).

Before all but the nova, from level 3 of a run (`(level-ability-p :blizzard)`), with her target 3 m
off or more: the **blizzard** (`:blizzard`, cooldown `*blizzard-cooldown*`, 18 s from its cast, from
`*blizzard-first*`; the cast strip's 0.75 s to the raise). A storm round her, `*blizzard-radius*`
(6 m; a boss's 1.25 times it) across and `*blizzard-height*` (3.5 m) up, for `*blizzard-time*` (10 s),
rising over `*blizzard-form*` and dying down over `*blizzard-fade*`, at once when she dies. It is a
**wind** (`*winds*`, spells.lisp: `wind-turn`, `wind-slow`, `add-wind`; the tornado is one too): every
projectile but hers flying through it turns `*blizzard-turn*` (1.2 rad/s) about +Y the way it blows,
times its own `gust` (`*wind-gust*`, 0.6 to 1.4, drawn from `*roll-random*` as it leaves and saved, so
a long shot can't be aimed off for it; `blow-projectile`). So the Fire Bolt at her middle strikes from
3 m every time, from 4 m about four in ten, and from 5 m or the rim never (measured, 10 shots each).
Her foes inside it walk at `*blizzard-slow*` (0.6) of their speed (`slow-factor`, magic.lisp, takes the
winds with the statuses, down to `*slowest*`), and the player hears the tornado's rushing wind,
quieter (`*wind-volume*`). Its wind also pushes everyone in it but rime hags round her the way it
turns (`wind-push`, spells.lisp, summed by `wind-push-on` into the player's `walk` and a creature's
`slide` before their grip): `*blizzard-push*` (1.5 m/s²; the Winter Crone's `*blizzard-boss-push*`,
2.5), which a floor's grip takes whole, but on ice (her rime, a frozen pond) it carries them round her,
toward 1.5 m/s standing (2.6 for the Crone's; a walk against it still wins). While it blows and her nova is ready, a target it holds back draws her in
(`chase`) instead of a shard or a retreat: close in to hit her and she walks in with the nova. A beam
isn't bent, nor a touch or a blow. Each cast turns it clockwise or counterclockwise at random
(`blizzard-sense`, saved), its flakes and the way it bends projectiles alike. All that shows of it is
snow, with no edge drawn: `*blizzard-flakes*` (1200) a second, each `*blizzard-flake-life*`, so up to
about a thousand at once in the open (590 by the debug hall's north wall, where rock takes many) in the spark pool, flake
particles (`blow-snow`; sparks.lisp) that its wind carries round her (`wind-carry`, an exact turn
about her feet at `*blizzard-flake-speed*` times each flake's own, `*blizzard-flake-speeds*`), drawn
as white and pale-blue streaks as long as their speed (the `:snow` ramp). They start thinning out
toward its edge (`*blizzard-flake-spread*`) and out to `*blizzard-flake-reach*` (1.2) times it, so it
fades off rather than ends. Its sound is its own loop, `blizzard`, a roar of driving snow and icy
wind (`*blizzard-volume*`, full within 8 m, `*clip-min-distances*`). Her
`blizzard` (seconds left) is saved; the rest comes back from it (`light-blizzard`). To see one on the debug level: `(setf (blizzard hag) 9.0)`.

**Shunning Absorb.** A lone caster throwing nothing but projectiles was a mana spring for Absorb, as
the acolyte was. So for `*hag-wary-time*` (10 s, her `wary`, saved) after Absorb swallows one of her
shards (`note-absorbed`), or while she sees it held at her (`absorbing-at-p`, acolyte.lisp, renewing
it; not the Winter Crone, who grows wary only of shards swallowed), she throws no shards: one in its wind-up when Absorb comes up is kept (`release-attack`). She
comes in to `*hag-wary-reach*` (2.5 m), inside the nova's trigger, and waits there facing them for
the nova. So a player holding Absorb at her gets one shard's mana (about 4.5), its rime underfoot and
her nova, and one timing Absorb to her shards' flight one shard every 10 s.

Her rime is ice underfoot for the player and every creature but her (`slips-on-rime-p`), so imps
skid on it and are knocked into walls; fire melts it (`strike-skins`: the Fire Bolt's impact, a
fire burst or nova, the firestorm). No rime lies on lava, water or shallows; a swimming target gets
shards only. She takes a quarter of frost and half again of fire (her template's `:resists`), and
killed by a player who doesn't know frost she drops its glyph (`taught-effect`). Her pools: levels 1
and 2 of a run (weight 1.7 and 1.5), and the ice caves name her on any level (`frost-shrine`'s
`acolyte|!rime-hag`, a `spawn !rime-hag south 30` in `ice-cavern` and `ice-grotto`). **No block with
lava spawns her**: the eight that have lava and monsters (`cave`, `forge`, `ice-bridge`, `lava-chasm`,
`lava-lake`, `lava-spring`, `magma-pool`, `river-cavern`) spawn `any-rime-hag`, and her weights make up
for the spawns that costs her. The rule is the block's, so she can still start in a room next door to
a river or stream (a `grotto`'s spawn can be 2 m from one). Kill gold 9. As
an elite, `elite-hag`; as a boss, the Winter Crone (scale 1.7, traits `(:caster)`), her nova
`hag-nova-boss`, 7 m and knockback 6, her signature the **icicles** (`:icicles`, below), her shards `crone-shard` (`shard-spell`), with knockback 5, and
her Shard Volley the same, aimed at the shins too (`volley-aim-height`, boss.lisp). A shard that strikes
lays its rime under its target before the shove has died, so the target slides to the patch's edge:
measured on stone, about 2.5 m for a rime hag's shard (only the 3 m/s shove of any hit) and 3.8 m for
the Crone's, 2.75 m behind a raised shield. Over run seeds 1 to 60 (`tools/levelcheck --runs 1-60`), 1.78 a level on the
first level (51 of 60 had one), 1.8 to 2.2 on the second, 17 on the 60 last levels (the ice caves'),
14 in the 33 settlements at depth 2 (none at depth 3, which takes the last level's pool), elites
counted and bosses not, none in a block with lava, none stranded. A rime patch filling
half the view cost about 0.9 ms of GPU a frame in the test hall (2.5 to 2.9 ms without, vsync off,
world frozen), her nova over it 0.6 more. On the debug level she stands by the north wall between the necromancer and the
wraith (`(setf *debug-level-monsters* (list 'rime-hag))`). To try her:
`(setf (alert hag) 30.0)` with the player 8 m off for shards and their rime, within 3 m for the nova.

**The icicles**, the Winter Crone's signature (`define-boss-power :icicles`, Move, cooldown 11, its
cast strip's `(0.3 1.5 0.25 0.4)`: 1.8 s to the eruption, 2.7 the first time): while she sees her
target within 14 m on a floor and none of hers stands (`crone-icicles`), she sets her `power-point` on
the floor under it and lays her rime there (`*icicle-radius*`, 2 m, for the wind-up and the time they
stand), the grammar's ring round it (`power-mark` `(:point *icicle-radius* :height *icicle-mark-height* :boost *icicle-mark-boost*)`: a
`:point` mark may give its ring a height of its own and a brightness, here 2.6 m and twice as bright,
since the usual 0.6 m curtain was lost over the rime, from inside the ring above all). At the release
(`erupt-icicles`) a cluster (`icicles`, a creature of its own, `define-monster icicles`) bursts up there:
everyone in the ring but her, the player and creatures alike, takes `*icicle-damage*` (14 to 20, no
shield: `:unblockable`) and is thrown out from the middle, `*icicle-shove*` (9 m/s at the middle to 3 at
the rim, `*icicle-lift*` up), with ice chips and glass-blue sparks, `freeze` and `glass-shatter`, a
camera kick. The cluster is summoned (`:summoned T`, out of the gold and pickup budgets) with no
summoner, so a boss's minion shards never come of it; `crone` names her. It is rooted (`rooted-p`, its
momentum zeroed, no wander, no attack), stands `*icicle-time*` (12 s) and shatters, or at once when she
is gone, and is a wall: its body (`*icicle-body-radius*`, 1.3 m to its square's sides, 1.8 to its corners) blocks the player and her foes' bolts
(her own shards and nova pass it, `spares-p`). Touching it (thrown or slid against it) costs
`*icicle-touch-damage*` (6, no shield) and a 3 m/s throw, once each `*icicle-touch-gap*` (0.75 s,
`touch-icicles`), anywhere along its square body (a round reach missed a player stopped at its corners). `*icicle-health*` (32) breaks to a maul's full blow, three of a sword's (10, 14, 16) or
a spear's (12, 13, 10), or two Fire Bolts: fire does it double and frost nothing (`element-resistance`,
magic.lisp, which the forge doesn't list). It is drawn as a mesh, not its sprite (`icicle-mesh`, its
own `render :around` drawing nothing): a field of faceted crystals about 2.6 m tall at the core and
1.5 m across, a core cluster and twelve smaller ones round it, each crystal a six-sided prism
narrowing to an off-centre point (`crystal-triangles`, `crystal-cluster`, `icicle-field`). Its
`*icicle-mesh-count*` (3) shapes are made once (`icicle-meshes`, `*icicle-meshes*`: set it to NIL and
reset to see a change) and staged by `preload-hag`, since a mesh made mid-game is never loaded; each
eruption takes one, turned at random. It wears the ice caves' `ice` texture on whichever plane a face
lies nearest, a texel of the 64-a-metre grid at a time, lit by the lamps like a wall and fogged, with a
faint cold glow of its own (`*icicle-glow*`) and lighter edges where a face turns away, in four steps
(`*icicle-rim*`); it takes the creature's hit flash. Below half its health it cracks: a Voronoi cut
`*icicle-crack-cell*` (0.4 m) across on each face's plane, a texel wide, a lighter shade of the ice
along each crack and a darker one beside it (a pale blue, not white: white stood out too starkly against the dark ice), more of them
and a finer set as it nears breaking (`crack`, 0 at half health to 1), and a little paler
(`*icicle-cracked-tint*`). It grows out of the floor over `*icicle-erupt-time*` (0.3 s) and
lights its surroundings from a metre up its middle (`*icicle-light*`); dead, it shatters into chips
and sparks at three heights and a flash of light (`*icicle-shatter-light*`), and its crystals blast
apart (`shatter-icicle-mesh`): each, the core's too, flies out from the middle and up, tumbling, falls to the floor and shrinks away over
`*icicle-shatter-time*` (1.5 s), in the vertex shader, from its crystal's middle, which the mesh
carries in the normal's place (`crystals-vertex-array`), then the mesh leaves. The creature's tick
makes its mesh and lamp, a load's too. It is saved as a summoned creature (`crone`, `icicle-age`, `touch-gap`).

**Her freeze meter**, phase two's Hoarfrost (`hoarfrost-p`): her cold builds the player's chill
(`add-chill`, player.lisp: it slows them, and full freezes them solid 1.5 s, the frost veil glassing over,
2.5 s of guard after). What builds it: her spells' hits (`*chill-gains*`, through an `apply-effect :after`
on the player's damage: her shard or volley shard 12, her nova 35, through a raised shield 8 and 25), a
shard swallowed by Absorb (`*absorbed-chill*`, 8), her icicles' eruption (`*icicle-chill*`, 30) and a touch
of them (`*icicle-touch-chill*`, 8), her blizzard, `*blizzard-chill*` (4) a second on the player in it,
her squall, `*squall-chill*` (5) a second anywhere in it, eye too, and her copies' shards (as hers).

**The squall** (`:squall`, Move, one of her kind's own moves: an ability only the Crone starts,
`squall-ready-p`), her answer to a player who keeps off: with her target over `*squall-trigger*` (8 m) off,
in sight within 30 m and on a floor, every `*squall-cooldown*` (14 s, from 4 s), a 0.8 s cast with a ring
(`power-mark`, `*squall-radius*` 4.5 m) where they stand, then a whirl of wind and snow there for
`*squall-time*` (8 s) that follows them at `*squall-follow*` (3 m/s: a walk outgoes it, slowly). Its eye
(`*squall-eye*`, 1.5 m) is calm; in its wind the player is pushed round it (`*squall-push*`, her blizzard's,
so on ice it slides them) and every projectile but a rime hag's crossing it is swerved once, the way it
blows: `wind-kick` (spells.lisp), a generic beside `wind-turn` that `blow-projectile` adds whole, here
`*squall-kick*` (0.6 rad) times the projectile's gust, so 21° to 48° wherever in it it was fired from (six
Fire Bolts from its eye at her 10 m off: none struck, five of five without it). It is a wind of its own
(`squall-wind`, its `swerved` list), so it may blow beside her blizzard, which it does: snow in its band only
(`*squall-flakes*` 1000 a second), the `blizzard` loop at its middle. Saved: `squall`, `squall-centre`,
`squall-sense` (the Crone's state is the `crone-mixin`, her boss class's `:supers`).

**Effigies** (`:effigies`, no omen, her phase two): first straight after her turn (`boss-enraged` sets its
cooldown to 0, and `special-attack :around` starts it before her rotation), then every
`*effigies-cooldown*` (30 s) from its cast once none stand. Through its 1.2 s wind-up (1.8 the first time) a
**whiteout** closes in: `*whiteout*` (greybox.lisp, 0 to 1, which `clear-level` resets) mixes the fog
toward `*whiteout-color*` and closes every fog distance in to `*whiteout-fog-end*` (0.4 m;
`fog-color`, `whiteout-fog`, `set-fog-uniforms`), so at its height nothing shows but the unfogged effects
and torches; her blizzard dies down in it. At the release (`raise-effigies`) she steps unseen and unheard to
one of four spots round the player (`effigy-spots`: one a quarter, 7 to 11 m off, nearer or anywhere round
them where the arena has no room, her body fitting on her side of its walls) and `*effigy-count*` (3)
copies stand at the others, and the whiteout clears over `*whiteout-clear*` (1.2 s). A copy is a
`crone-effigy`, a subclass of her boss class, summoned with no summoner (no gold, glyph or minion shard),
`*effigy-health*` (24: one starter Fire Bolt doesn't break it, two do) and nothing else apart: she and
they are washed pale (`own-tint`, `*effigy-tint*`, and `rim-shade`, `*effigy-shade*`, for the boss's warm
cast), with the same glow, flinch, blood and casts. While they stand (`effigies-up-p`): all throw shards,
each on a beat of its own (`*effigy-shard-jitter*`); a copy's shard only chills (`apply-effect :around` on
the player's `:damage` and `:knockback`) and gives Absorb its mana as hers does, and no shard swallowed
makes any of them wary; she casts no nova, blizzard or second power (`special-attack :around` skips her
rotation to the icicles), and when she casts her icicles or squall every copy shows the cast with her, at
her pace (`note-move-start :after`, `mimic-move`, their release doing nothing, `power-mark` NIL on a
copy); her stagger meter stands still (`add-stagger :around`); and her body's harm comes off a pool,
`*effigy-pool*` (60), not her health (`soak-damage`, creature.lisp, a generic `hurt` and `burn` ask for the
part of a blow the health loses; the blood, flash and flinch are the whole blow's). The copies all broken,
it ends; her pool emptied, they shatter and she breaks for `*effigy-break-time*` (1.5 s, `effigy-break`:
a stagger break, shorter, the meter left as it was); her death shatters them too. A dead copy shatters into
chips and is gone (`crone-effigy` tick, `despawn`). Saved: her `effigy-pool` and `whiteout-clear`, a copy's
`crone`.

## Generating art

`tools/gen_image.py` generates images with OpenAI's image models, so prompts don't need
to go through ChatGPT by hand. With `--ref` images (a design reference, a turnaround,
a Blender render) it restyles or extends them; without, it generates from the prompt alone.
Output lands at full resolution where you name it, with a `<stem>.prompt.json` beside it
recording the prompt, references and options:

```bash
tools/gen_image.py art/imp/attack-1.png --prompt-file art/prompts/imp-attack.txt --ref art/imp/walk-front.png --size 1536x1024
```

By default it goes through the Codex CLI (`codex exec`, signed in with the ChatGPT
account), whose built-in image tool counts against the ChatGPT plan instead of being
billed. Codex runs locked down (no shell, plugins or browser) in a temp folder. One image
per run, about 45 s, so run it in the background; `-n 3` makes three runs. Size and
background are requests in the prompt (1536x1024 came back exact), and `--quality` does
nothing there. `--backend api` calls the paid Image API instead (key in `$OPENAI_API_KEY`
or `~/.config/openai/api_key`), which honours size, quality and `--mask` exactly.

**Waiting for a background job: never loop on `pgrep -f PATTERN` (or `pkill -f`, `ps | grep`)
whose PATTERN is in the waiting command's own text.** The waiting shell's command line contains
the pattern, so it matches itself and the loop never ends: `while pgrep -f "gen_image.py art/x"; do
sleep 2; done` hung for an hour after a 93 s generation, and not for the first time. Run the job
itself as the background command and be told when it exits, or wait on its PID (`wait $pid`, or
`while kill -0 $pid`), or wait for its output file; if a pattern is unavoidable, bracket a
character so it can't match itself (`pgrep -f '[g]en_image.py art/x'`).

Neither keeps a conversation the way ChatGPT does: every call carries the full prompt and
every reference it needs, so a follow-up pose attaches the earlier result as a `--ref`.
Keep prompts worth repeating as files under `art/prompts/`, and `--dry-run` a new command
line to see what will be sent.

## Where art lives

`art/` holds the record of how every asset was made: the prompts (`art/prompts/`), each
generated image's `.prompt.json`, frames files, and the source images themselves. The
generators don't give the same picture twice, so the chosen take is the only copy of it.
Images under `art/` are in **Git LFS**
(`.gitattributes`): a commit holds a small pointer, the picture lives in `.git/lfs/objects/`
and, once pushed, in the LFS store of the private repository `gwathlobal/hexmaw-art`, not the
public one (`.lfsconfig`'s `lfs.url`). `.lfsconfig` also has `lfs.fetchexclude = /art/**`, so a
stranger's clone keeps the pointers and downloads nothing: public downloads would count against
the account's 10 GiB a month. The author's checkout overrides it once, `git config
lfs.fetchexclude ""` (worktrees share that config), and then fetches and checks out art as ever.
`data/`, what the game ships, is plain git: the build reads it. git-lfs
must be installed (`apt install git-lfs`, then `git lfs install` once); after that `git add`,
`commit` and `checkout` work as ever, and the files on disk are real PNGs.

Nothing pushed to GitHub's LFS can be deleted short of deleting the repository, so **commit
only the take chosen for an asset**, and whatever its `.prompt.json` lists as `refs` (what the
chosen take was made from). Name it where it is used: the command line in this file, or a
frames file. Commit every `.prompt.json` and prompt. Never commit the other takes, stacked
sheets (`*-sheet.png`, rebuilt by `tools/stack_views.py`) or `make_texture.py`'s `*-tiled.png`
previews (both ignored). `tools/art_refs.py` lists which images something names (KEEP) and
which nothing does (ATTIC, the candidates); `tools/art_refs.py --check` fails on a tracked or
staged candidate, or on a group of takes none of which is named (UNDECIDED: write down which
was chosen). Run it before committing art. Candidates go to
`../hexmaw-art-attic/` beside the main checkout, under the same paths (`MANIFEST.txt` there lists the
first lot), or are deleted. A folder whose files are all untracked is taken as work in
progress and left alone.

## House style

The art comes from many generations and scripts; these rules keep it reading as one set. A viewer
of the first trailer called it "amalgamated": the art pixels of an area burst were five times the
monsters', the hands' wider than tall, the walls soft and low in contrast beside sharply outlined
sprites, each asset on colours of its own. The before and after shots are in
`../hexmaw-art-attic/consistency/`.

- **Density.** World art is 64 art pixels a metre (`*texels-per-metre*`), 48 to 96 at most: a
  strip's `define-fx-animation :size` is its cell height over 64 (a monster's comes from its
  template's `:cell` and `:px`). The torch (135) and the grave
  skull's flight (100) are the accepted exceptions (`tools/art_audit_allow.txt`). An effect that
  grows (an area burst, an aura on a boss) adds copies at its own size rather than scaling one
  (`burst-shells`, filling the burst's ball, and the aura's copies).
- **Screen scale.** First-person art draws at `sword-scale` (3 screen pixels an art pixel at 720
  rows, 5 at 1080), with square pixels; the HUD's art at `hud-pixel-scale` (2 and 3); HUD text is
  Jersey 15 at its own 27 px grid, 1:1 (`tools/make_hud_font.py`). The casting hands draw at
  `sword-scale` too.
- **One palette.** Every sprite and texture is on `art/style/palette.txt`, 128 colours in ramps,
  made by `tools/make_palette.py` from the art itself; splash screens keep every colour. A slicer's
  or recolour's output goes through `tools/restyle.py --house` (below); a texture through
  `make_texture.py --palette art/style/palette.txt`, with the stones at `--contrast 1.6` and the
  off-family ones moved into the wall's warm grey-brown with `--tone 3 8`.
- **Shading.** Lit from the upper left with a few hard tones, no gradients finer than the pixels,
  no part-transparent pixels (the shader cuts at half alpha). Solid things (creatures, townsfolk,
  pickups, the gate, the torch, the hands and weapons) have selective outlines: the black outline
  turned into a dark tone of what it borders (`pixelart.selout`). Effects keep theirs.
- **Script-drawn art** finishes each frame with `pixelart.house_finish` (`relief`: bevel, a
  rounding gradient, grooves round glowing strokes, seeded grain; then sel-out and the palette), as
  `draw_glyphs.py`, `draw_loot.py` and `draw_gold.py` do.
- **Shaders** that draw over the art keep to its grid: the funnel, the aurora and the liquids'
  waves work in whole texels of the 64-a-metre grid, and the aurora steps its light
  (`*aurora-light-steps*`). The hit flash peaks at 0.5 and the rim glow is a lit edge (`*rim-mix*`).
  The light itself stays smooth (`*wall-light-snap*` and the bands at 0): stepped, texel-snapped
  light was tried and not taken.

After slicing or recolouring a strip:

```bash
tools/restyle.py --house data/sprites/imp/walk.png
```

(the house rule by path: the palette for every strip, sel-out for the solid things; run it once on
fresh output.) Every command line in "Monster sprites" and the sections after it that writes into
`data/sprites/` is followed by this. New prompts attach `art/style/anchor.png` (the imp, knight,
wall, floor, flask and sword together, made by `tools/art_sheets.py --anchor art/style/anchor.png`)
as a style reference and include `art/prompts/style-common.txt`; the palette step holds the colours
whatever the generator does.

Checking: `tools/art_audit.py` measures every shipped image (art pixels a metre, colours off the
palette, part-transparent pixels, outline share, lightness range, screen scale) and `--check` fails
on a broken rule not in the allowlist; CI runs it. `tools/art_sheets.py DIR` makes contact sheets
(the world at a distance and screen size, first-person, monsters, textures, drawn art, the
palette), and `tools/art_shots.sh DIR` staged in-game shots (`ROWS=1080`, `SHOTS="burst hands"`).
Run the audit and look at the sheets before committing art.

## Level textures

Level faces are textured in world space: the greybox shader lays a texture flat on each
face (floors and ceilings by x and z, walls by the distance along the wall and y, which on
an X wall is z and on a Z wall x, and on a 45° wall its diagonal; `face_texel`). The wall's
direction is snapped to the nearest 45°: the face normal comes from screen-space derivatives,
and its slight noise times a world position 100 m out scattered a diagonal's texture by texels
from pixel to pixel. A wall at any other angle would need that snap changed. Textures are laid at `*texels-per-metre*` (64, the monsters' density). A texture's
pixel size is the ground it covers (256 px, 4 m), its rows start at y = 0, and walls line up
across boxes and blocks without UVs. A **surface** (`*surfaces*`) is three textures: the
sides, the top and the underside, as floors and ceilings are flats in Doom; `add-box` takes
`:surface :wall` (or `:floor`, `:ceiling`, `:pillar`, `:platform`, `:dais`, `:stair`, `:stone`,
`:beam`, `:sarcophagus`, `:rock`, `:cave-floor`, `:ice`, `:ice-rock`, `:snow`, `:descent-arch`, `:frieze`,
`:marble`, `:coffers`, `:mosaic`, `:ashlar`, `:cult-altar`, `:pedestal-warden`, `:pedestal-ash`, `:pedestal-company`, the reliefs `:relief-skull`, `:relief-mural`, `:relief-door`), tinted by
`:color` (white by default). A box without one is flat colour with the 1 m grid, as before.

**Floors run over their edges** (`*edged-floors*`, greybox.lisp, `edge-along`, blocks.lisp): a block piece whose
blueprint material is one of these (`floor`, `dais`, `platform`, `cave-floor`, `snow`, `ice`, the mosaics, whatever a
theme draws them in) shows its top's texture on down its sides, `*edge-depth*` (0.5 m) of them, a side's point showing
what the floor would have that far past the edge, so a ledge's joints run on down its front; a taller block is its own
side's texture under that, a slab on masonry. A paved ledge of masonry `*kerb-least*` (1.7 m) or more tall (`floor` or `dais`), and an upper floor's slab lying on one,
has a kerb of the theme's `stone` for that half metre instead (`kerbed-p`: the high hall's dais, the vault, the terrace, the stepped gallery):
paving folded over the top of a wall of courses looked laid on it. Laid in world space no joint met another. A flight's step (`step-rise`:
it stands a riser over a solid it touches) is carried down exactly to the step below, and in the maw folds its tread's
course over its edges (`tread-courses`), so each block is a tread and a riser, the course fitted to the step (or kerb)
so it starts and ends at a joint (`fitted-course`, stretched by a tenth at most where a stretch comes that near); its metre-deep treads (the high
quarter's) lie in two courses, `*step-most*`. A flight's sides are courses one riser tall in the treads' texture
(`stair-sides`, the box's own sides left out), each step's end the end of its course, which starts there at a joint
(`*course-joints*`, measured from the texture: a re-made tread needs them again) and runs on back under the steps
above. So do the sides of a landing the flight arrives at, as wide as it and at most `*landing-most*` as long (the tower's, the Wyrm's grand stair's; its floor slab and the wall under it too, `landing-of`; or a platform a rise over its last step, the Chained King's throne's): a long gallery keeps its floor's edge. Not altars, parapets,
trim, or `add-box`'s boxes (the test level's hall). A new floor material goes in the list.

A texture is one `define-asset` image in greybox.lisp (nearest filtering, repeat wrapping)
from `data/textures/<name>.png`. It starts as a generated square:
`art/prompts/texture-common.txt` (seamless, flat-on, flat lighting) plus
`texture-<name>.txt`, the imp's turnaround as the style reference, a few candidates each,
one at a time (parallel runs hit "model at capacity"):

```bash
tools/gen_image.py art/textures/wall-stone.png --prompt "$(cat art/prompts/texture-common.txt art/prompts/texture-wall-stone.txt)" --ref art/imp/turnaround.png --size 1024x1024 -n 2
```

`tools/make_texture.py` crops it square, box-filters it to `--metres` × 64 px, flattens it
(`--colors`, 32 of its own, or with `--palette` the master palette, as every shipped texture
is: see "House style"), raises or moves its tone (`--contrast`, `--tone`, `--chroma`) and writes a 3 × 3 tiled preview beside the source to check
the seams. The generator's 1254 px squares have art pixels about 5 px wide, so 4 m
(256 px) keeps their detail; a small-patterned one (pillar blocks, planks) is 2 m. Asked
for seamless, they mostly tile; `--blend PX` cross-fades the edges when they don't, but
ghosts joints, so a fresh image is often better.

```bash
tools/make_texture.py art/textures/wall-stone-2.png data/textures/wall-stone --metres 4 --contrast 1.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/floor-flags-2.png data/textures/floor-flags --metres 4 --contrast 1.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/ceiling-1.png data/textures/ceiling-stone --metres 4 --contrast 1.6 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/pillar-stone-1.png data/textures/pillar-stone --metres 2 --contrast 1.6 --chroma 0.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/platform-top-1.png data/textures/planks --metres 2 --contrast 1.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/stair-side-2.png data/textures/stair-side --metres 2 --contrast 1.6 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/stair-tread-1.png data/textures/stair-tread --metres 2 --contrast 1.6 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/stone-2.png data/textures/dressed-stone --metres 2 --brightness 0.78 --contrast 1.6 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/ashlar-2.png data/textures/ashlar --metres 2 --contrast 1.4 --palette art/style/palette.txt
tools/make_texture.py art/textures/rock-strata-1.png data/textures/rock-strata --metres 4 --contrast 1.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/beam-2.png data/textures/timber --metres 2 --contrast 1.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/sarcophagus-side-3.png data/textures/sarcophagus-side --metres 2 --strip 0.8 --brightness 0.78 --contrast 1.6 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/sarcophagus-lid-1.png data/textures/sarcophagus-lid --metres 2 --brightness 0.78 --contrast 1.6 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/rock-1.png data/textures/rock --metres 4 --contrast 1.6 --palette art/style/palette.txt
tools/make_texture.py art/textures/cave-floor-2.png data/textures/cave-floor --metres 4 --contrast 1.6 --palette art/style/palette.txt
```

**Stained glass** (src/glass.lisp) is a texture of its own, one picture a design: generated on
magenta from `art/prompts/glass-common.txt` and `glass-<design>.txt` with the style anchor as the
reference (and the title's maw for the rose), and made by `make_texture.py --glass W H`, which
scales it to W × H × 64, takes near-black (every channel) and the magenta inside the panel as
lead, averages each texel's glass over its glass alone, palettes it, and writes alpha 255 for lead
and 128 for glass (allowed in `tools/art_audit_allow.txt`); it prints the glass's commonest
colours, for the glitter's ramps in `*glass-looks*`. It also cuts the pane into its shards' pieces,
into `data/textures/glass/` (`--piece` texels a shard, `--teeth` the most texels of glass the frame
keeps, `--seed` the cracks'), which the art audit doesn't look at. `--frame N` first turns the glass
within N texels of the frame into lead, so a frame that would read as part of the picture reads as
the frame: the rose's round rim, 5 texels thicker:

```bash
P=art/prompts; tools/gen_image.py art/glass/lancet-flame.png --prompt "$(cat $P/glass-common.txt $P/glass-lancet-flame.txt)" --ref art/style/anchor.png --size 1024x1536 -n 2
tools/make_texture.py art/glass/lancet-flame-1.png data/textures/glass-lancet-flame --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/lancet-frost-2.png data/textures/glass-lancet-frost --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/lancet-storm-2.png data/textures/glass-lancet-storm --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/quarry-1.png data/textures/glass-quarry --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/rose-maw-1.png data/textures/glass-rose-maw --metres 2 --glass 2 2 --frame 5 --palette art/style/palette.txt
tools/make_texture.py art/glass/lancet-ash-2.png data/textures/glass-lancet-ash --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/lancet-warden-2.png data/textures/glass-lancet-warden --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/company-1.png data/textures/glass-company --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/watch-ash-1.png data/textures/glass-watch-ash --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/watch-warden-2.png data/textures/glass-watch-warden --metres 1 --glass 1 1.5 --palette art/style/palette.txt
```

The town watch's windows, `watch-ash` and `watch-warden` (`glass-watch-<faction>.txt`), take the
Company's window and the faction's lancet as references beside the anchor, and stand in the barracks
for the Temple and the Wardens as `company` does for the Company (`watch-designs`, banner.lisp).

The factions' banners (`src/banner.lisp`) are one generated picture each (`art/prompts/banner-common.txt`,
`banner-<faction>.txt` and `style-common.txt`, the anchor and the faction's glass as references),
sliced at 64 px a metre from rod to points, the Wardens' with `--cold` for its blues:

```bash
P=art/prompts; tools/gen_image.py art/banner/deepwardens.png --prompt "$(cat $P/banner-common.txt $P/banner-deepwardens.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/lancet-warden-2.png --size 1024x1536 -n 2
B=data/sprites/banner; S=/tmp/banner
python3 tools/slice_frames.py art/banner/ashen-temple-1.png $S --pixel 9.8 --filter box --anchor bottom ashen-temple:1
python3 tools/slice_frames.py art/banner/deepwardens-1.png $S --pixel 9.9 --filter box --cold --anchor bottom deepwardens:1
python3 tools/slice_frames.py art/banner/free-company-1.png $S --pixel 9.85 --filter box --anchor bottom free-company:1
cp $S/* $B/ && tools/restyle.py --house $B/ashen-temple.png $B/deepwardens.png $B/free-company.png
```

The augury shrines' 18 designs (`src/augury.lisp`, a lancet per boss kind and a small window per
second power) add `art/prompts/glass-augury-common.txt` (an evil cult's glass: crimson and bruised
violet grounds, a border of fangs, one bold subject that reads at 64 px) and `glass-augury-<name>.txt`,
with the house's lancet as a second reference for the lead and the monster's turnaround, or the
power's effect, as the third. `art/glass/gen-augury.sh` makes them all (or those named), two takes
each, about two minutes an image; the chosen takes:

```bash
art/glass/gen-augury.sh
tools/make_texture.py art/glass/augury-imp-1.png data/textures/glass-augury-imp --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-acolyte-2.png data/textures/glass-augury-acolyte --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-knight-1.png data/textures/glass-augury-knight --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-harpy-1.png data/textures/glass-augury-harpy --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-necromancer-2.png data/textures/glass-augury-necromancer --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-ogre-1.png data/textures/glass-augury-ogre --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-gale-wraith-1.png data/textures/glass-augury-gale-wraith --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-riftwalker-1.png data/textures/glass-augury-riftwalker --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-rime-hag-1.png data/textures/glass-augury-rime-hag --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-arc-votary-1.png data/textures/glass-augury-arc-votary --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-bloodroot-1.png data/textures/glass-augury-bloodroot --metres 1 --glass 1 2.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-fire-volley-1.png data/textures/glass-augury-fire-volley --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-skull-barrage-1.png data/textures/glass-augury-skull-barrage --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-ground-circle-1.png data/textures/glass-augury-grave-circle --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-shockwave-1.png data/textures/glass-augury-shockwave --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-tornado-1.png data/textures/glass-augury-tornado --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-summon-1.png data/textures/glass-augury-summon --metres 1 --glass 1 1.5 --palette art/style/palette.txt
tools/make_texture.py art/glass/augury-blink-2.png data/textures/glass-augury-blink --metres 1 --glass 1 1.5 --palette art/style/palette.txt
```

The ground circle's window (the `:grave-circle` power, a ground circle in each boss's look) is a neutral
ring of runes with light bursting from it, since a window in one kind's look would give the true boss away;
its take is `augury-ground-circle-1.png`, made with `gen_image.py` and the script's prompts and references.

The storm lancet, a forked bolt out of a storm cloud (`glass-lancet-storm.txt`), took the flame and
frost lancets as references beside the anchor, so the three match:

```bash
P=art/prompts; tools/gen_image.py art/glass/lancet-storm.png --prompt "$(cat $P/glass-common.txt $P/glass-lancet-storm.txt)" --ref art/style/anchor.png --ref art/glass/lancet-flame-1.png --ref art/glass/lancet-frost-2.png --size 1024x1536 -n 3
```

A room's windows mix the designs of their size, no more than two of one in a room: the chapel's
facade flame, ash, warden and frost (the chapel and the treasury each have two looks, `storm-flame`
and `storm-frost`, so a third of them show the storm lancet in the flame's place and a third in the
frost's: a look's pair may name a glass design, `look-design`, blocks.lisp); the temple's front ash, flame, frost and warden, and warden and
ash onto the recess; the barracks and the outpost two quarry and two company windows each.

The `ice` surface (`data/textures/ice.png`, dark clear ice with white crack planes; its sides
too, stone under it) is the common prompt plus `art/prompts/texture-ice.txt` (ice only, nothing
showing through) plus a look: `texture-ice-dark.txt`, the one used, `-frosted` or `-glacier`.
`ice-1` and `ice-2` are an earlier ice-over-flagstones version, dropped.
`tools/make_texture.py art/textures/ice-dark-2.png data/textures/ice --metres 4 --palette art/style/palette.txt`.
The ice caves' walls are `ice-rock` (faceted glacier ice with dark rock locked in it,
`texture-ice-rock.txt`) and their floor `snow` (trodden snow and hoarfrost with rock showing
through, `texture-snow.txt`, snow on its sides too); both took the floor ice, `ice-dark-2.png`,
as a second reference for the palette:

```bash
tools/make_texture.py art/textures/ice-rock-3.png data/textures/ice-rock --metres 4 --palette art/style/palette.txt
tools/make_texture.py art/textures/snow-1.png data/textures/snow --metres 4 --palette art/style/palette.txt
```

The caves' `rock` is fractured bedrock with no courses, for their walls and ceilings;
`cave-floor` is bedrock, pebbles and packed earth, under rock sides.

The stair's treads (`stair-tread`) are a straight 4 × 4 grid of slabs on 2 m, so their joints
fall on the 0.5 m treads the stair pieces have; its risers and flanks are `stair-side`, small
courses that don't need to meet the risers. `stone` is one plain dressed face, no courses,
`--brightness 0.78` so the pale stone doesn't glare in the dark: right for plinths, altars and
benches, but a whole wall of it reads as grey render, so a wall built inside the dungeon (the
outpost's guardhouse, the chapel's facade) is `ashlar` instead, squared blocks in half-metre courses
in running bond (`texture-ashlar.txt`, the wall stone as a second reference), its top and underside
dressed stone.

A face made for one size of box is a **strip**: `sarcophagus` (the crypt's, 0.8 m tall) has
a side that is plinth, four carved panels and the lid's edge, generated alone as a 2.5:1
band on magenta (`texture-sarcophagus-side.txt`, not `texture-common.txt`, with
`art/textures/stone-2.png` as a second reference for the stone). `--strip 0.8` crops the
band and stands it on the bottom of a 1 m texture (PNG rows run top down, from y = 1 m to
y = 0). The 1 m repeat divides the 5 m storeys, so it fits a box standing on any storey's
floor, and the 0.5 m panels meet a box's ends, which always lie on the 0.5 m grid. The lid
is 4 × 4 coffers on 2 m, so 0.5 m too.

A face can also be a **panel**, one picture on a wall: `descent-arch`, the way on at the bottom of
the `descent` block (a blueprint's `wall descent-arch`), a stone arch with its stair falling away
into black, as in the loading splash. It is generated alone on magenta
(`art/prompts/descent-door.txt`, the splash and `wall-stone-1` as references), and `--panel` scales
it to 2.8 m wide in a texture 4 × 5 m, see-through round the picture. There the greybox shader draws
the wall the panel is set in, its surface's third texture (`*panel-surfaces*`, greybox.lisp), laid as any
wall is; `panel-textures` (blocks.lisp) makes that the block's own wall, by its look and theme
(`dressed-material`), so one panel does for every theme and its wall runs on from the wall beside it on
every storey. (Stone baked in behind the picture didn't: walls repeat every 4 m and a panel every 5, so
they met on one storey in four, and only in one theme. A block whose blueprint remaps `wall` itself would
still get plain wall round a panel; none does.) `--on` is only the wall behind it while `--contrast` is
worked out. It fits a wall one storey tall, standing on a floor, across a whole cell (it is centred where the cell's middle
falls, x or z of 2 mod 4): 5 m is the storey, so it stays put on any storey, and the cell keeps it centred
whichever way the block is turned. It is a picture: there is nothing behind it.

```bash
tools/gen_image.py art/descent/door.png --prompt-file art/prompts/descent-door.txt --ref art/splash/loading-2.png --ref art/textures/wall-stone-1.png --size 1024x1024 -n 3
tools/make_texture.py art/descent/door-1.png data/textures/descent-arch --metres 4 --panel 2.8 --on data/textures/wall-stone.png --period 5 --contrast 1.2 --palette art/style/palette.txt
```

(The arch shipped is an earlier make of it, keyed: made again it comes out a shade off, 1.5 of 255 on average.)

The **reliefs** are panels too: a horned skull over a shelf (`relief-skull`), a faded mural of a
procession to the Maw (`relief-mural`), the Wyrm's eye in its coils (`relief-eye`), all standing 0.4 m up on a room's plinth (`--lift`) and under
3.4 m, so under a 4 m room's cornice, and a false door, sealed stone carved as a door under a fanged
tympanum (`relief-door`), on the floor. A blueprint draws one with a wall character of that material
across a cell's wall (`D wall relief-door`, the shrine's south-west cell), or of the material `relief`,
which each placement rolls from where the wall stands (`piece-material`, blocks.lisp, on `point-roll`,
the hash props' skips use): a skull, a mural or the eye (`*reliefs*`) `*relief-chance*` (45) percent of the time
on a generated level and plain wall otherwise, always a relief elsewhere. The chamber's two north cells
flanking its doorway are `relief` walls, and the treasury's behind its altar. No relief is painted: the eye came with
an amber iris, given the stone's hue and saturation before the texture is made (the Wyrm's altar front likewise).
Generated from
`art/prompts/relief-common.txt` and `relief-<name>.txt` with the style anchor and the wall stone as
references:

```bash
P=art/prompts; tools/gen_image.py art/relief/skull.png --prompt "$(cat $P/relief-common.txt $P/relief-skull.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/wall-stone-2.png --size 1024x1024 -n 1
tools/make_texture.py art/relief/skull-1.png data/textures/relief-skull --metres 4 --panel 2.4 --lift 0.4 --on data/textures/wall-stone.png --period 5 --palette art/style/palette.txt
tools/make_texture.py art/relief/mural-1.png data/textures/relief-mural --metres 4 --panel 2.4 --lift 0.4 --on data/textures/wall-stone.png --period 5 --palette art/style/palette.txt
tools/make_texture.py art/relief/door-1.png data/textures/relief-door --metres 4 --panel 2.2 --on data/textures/wall-stone.png --period 5 --palette art/style/palette.txt
python3 -c "from PIL import Image; import numpy as np; im=Image.open('art/relief/eye-1.png').convert('RGB'); a=np.array(im); hsv=np.array(im.convert('HSV')).astype(float); h,s,v=hsv[...,0],hsv[...,1],hsv[...,2]; mag=(a[...,0]>200)&(a[...,2]>200)&(a[...,1]<80); amber=(h>8)&(h<32)&(s>90)&(v>60)&~mag; stone=~amber&~mag&(v>40); h[amber]=np.median(h[stone]); s[amber]=np.median(s[stone]); v[amber]*=0.8; Image.fromarray(np.dstack([h,s,v]).clip(0,255).astype('uint8'),'HSV').convert('RGB').save('/tmp/eye-bare.png')"
tools/make_texture.py /tmp/eye-bare.png data/textures/relief-eye --metres 4 --panel 2.4 --lift 0.4 --on data/textures/wall-stone.png --period 5 --palette art/style/palette.txt
```

`beam` (`timber`) has its grain running along x: a beam turned to run along z shows the
grain across its underside.

The finer materials a room is dressed in (see `dress` under "Blueprints"): `frieze`, a carved band
for cornices, a strip 0.5 m tall repeating every 0.5 m up (`--period 0.5`), so it fits any box whose
foot is on the half metre (3.5 m under a 4 m ceiling); `marble`, deep teal-green slabs a metre
square, generated green and moved onto the palette's teal (`--tone -14 -4`: plain, the palette made
it brown camouflage); `coffers`, a timber coffered ceiling (`remap ceiling coffers`); and `mosaic`,
small inlaid tiles, terracotta with a pale diamond, 0.5 m square, so a band of it cut on the plan's
grid shows whole tiles either way. It is for outlining (the frame round the chamber's middle, the
rim of the hall's sunken nave), never a whole floor: an earlier mosaic of metre tiles with a star
each, tried as the hall's and chamber's floors, was too busy and too repetitive. The coffers and
mosaic came with a full joint on every edge, doubled when tiled, and the mosaic six tiles across, so
their source is cropped from one joint's middle to the one two (four) tiles on first:

```bash
P=art/prompts; tools/gen_image.py art/textures/frieze.png --prompt "$(cat $P/texture-frieze.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/stone-2.png --size 1536x1024 -n 2
tools/make_texture.py art/textures/frieze-1.png data/textures/frieze --metres 2 --strip 0.5 --period 0.5 --contrast 1.3 --tone 3 8 --palette art/style/palette.txt
tools/make_texture.py art/textures/marble-1.png data/textures/marble --metres 4 --tone -14 -4 --chroma 1.3 --palette art/style/palette.txt
tools/make_texture.py data/textures/marble.png data/textures/marble-white --metres 4 --brightness 1.6 --tone 1 4 --chroma 0.3 --palette art/style/palette.txt
tools/make_texture.py data/textures/marble.png data/textures/marble-black --metres 4 --brightness 0.55 --tone 0 0 --chroma 0.3 --palette art/style/palette.txt
python3 -c "from PIL import Image; Image.open('art/textures/cult-altar-1.png').crop((10,0,2109,743)).save('/tmp/cult-altar.png')"
tools/make_texture.py /tmp/cult-altar.png data/textures/cult-altar --metres 2 --strip 0.7 --lift 0.4 --period 1.25 --brightness 1.4 --contrast 1.5 --palette art/style/palette.txt
python3 -c "from PIL import Image, ImageChops; p='data/textures/cult-altar.png'; ImageChops.offset(Image.open(p), 64, 0).save(p)"
python3 -c "from PIL import Image; Image.open('art/textures/pedestal-warden-2.png').crop((37,0,1826,846)).save('/tmp/pedestal-warden.png')"
tools/make_texture.py /tmp/pedestal-warden.png data/textures/pedestal-warden --metres 2 --strip 0.9 --palette art/style/palette.txt
python3 -c "from PIL import Image; Image.open('art/textures/pedestal-ash-1.png').crop((42,0,1818,846)).save('/tmp/pedestal-ash.png')"
tools/make_texture.py /tmp/pedestal-ash.png data/textures/pedestal-ash --metres 2 --strip 0.9 --palette art/style/palette.txt
python3 -c "from PIL import Image; Image.open('art/textures/pedestal-company-carved-1.png').crop((43,0,1793,846)).save('/tmp/pedestal-company.png')"
tools/make_texture.py /tmp/pedestal-company.png data/textures/pedestal-company --metres 2 --strip 0.9 --palette art/style/palette.txt
python3 -c "from PIL import Image; Image.open('art/textures/coffers-1.png').crop((342,362,969,989)).save('/tmp/coffers.png')"
tools/make_texture.py /tmp/coffers.png data/textures/coffers --metres 2 --contrast 1.3 --palette art/style/palette.txt
python3 -c "from PIL import Image; Image.open('art/textures/mosaic-band-1.png').crop((205,206,1042,1043)).save('/tmp/mosaic.png')"
tools/make_texture.py /tmp/mosaic.png data/textures/mosaic --metres 2 --contrast 1.3 --palette art/style/palette.txt
```

The themes' textures (see "Themes" under "Generated levels"). The ossuary's: walls and pillars hewn
out of tufa (`rockcut`), grave earth (`ossuary-floor`) and a cornice of stacked bones (`bone-band`, a 0.5
m strip as the frieze), from `texture-rockcut.txt`, `texture-ossuary-floor.txt` and
`texture-ossuary-band.txt` with `texture-common.txt`, the anchor and the stone each recolours as
references; its niches are decals (`art/prompts/ossuary-niches.txt`, the rock and its wall as
references; sliced with the other decals, below "Monster sprites"):

```bash
tools/make_texture.py art/textures/rockcut-2.png data/textures/rockcut --metres 4 --brightness 0.85 --contrast 1.8 --tone 1 3 --chroma 0.4 --palette art/style/palette.txt
tools/make_texture.py art/textures/ossuary-floor-1.png data/textures/ossuary-floor --metres 4 --contrast 1.3 --palette art/style/palette.txt
tools/make_texture.py art/textures/ossuary-band-2.png data/textures/bone-band --metres 2 --strip 0.5 --period 0.5 --palette art/style/palette.txt
```

The wyrm's, the god of descent's plum slate (`texture-wyrm-wall.txt`, `-floor`, `-band`, each with
`texture-common.txt`, the imp's turnaround and the Wyrm's altar as references; the theme's look was set
by `art/themes/wyrm-concept-c-2.png`, `theme-wyrm-concept-3.txt`): its walls, its pillars (the same,
smaller and darker, or they read flat beside the walls), its floor, a darker floor for its ceilings and
raised stone, its trim, tiles inlaid with spirals, and its relief walls the Wyrm's eye in its coils
recoloured into the slate, the eye's amber glowing (`*ember-textures*`, greybox.lisp):

```bash
P="--palette art/style/palette.txt"
tools/make_texture.py art/textures/wyrm-wall-1.png data/textures/wyrm-wall --metres 4 --contrast 1.3 $P
tools/make_texture.py art/textures/wyrm-wall-1.png data/textures/wyrm-pillar --metres 2 --brightness 0.8 --contrast 1.3 $P
tools/make_texture.py art/textures/wyrm-floor-1.png data/textures/wyrm-floor --metres 4 --contrast 1.3 $P
tools/make_texture.py art/textures/wyrm-floor-1.png data/textures/wyrm-floor-dark --metres 4 --brightness 0.7 --contrast 1.3 $P
tools/make_texture.py art/textures/wyrm-band-1.png data/textures/wyrm-band --metres 2 --contrast 1.2 $P
python3 -c "
from PIL import Image; import numpy as np
w=np.array(Image.open('data/textures/wyrm-wall.png').convert('RGB').convert('HSV')).astype(float); H,Sat=np.median(w[...,0]),np.median(w[...,1])
im=Image.open('art/relief/eye-1.png').convert('RGB'); a=np.array(im); hsv=np.array(im.convert('HSV')).astype(float); h,s,v=hsv[...,0],hsv[...,1],hsv[...,2]
mag=(a[...,0]>200)&(a[...,2]>200)&(a[...,1]<80); amber=(h>8)&(h<32)&(s>90)&(v>60)&~mag; stone=~amber&~mag
h[stone]=H; s[stone]=np.clip(s[stone]*0.4+Sat*0.6,0,255); v[stone]*=0.85
Image.fromarray(np.dstack([h,s,v]).clip(0,255).astype('uint8'),'HSV').convert('RGB').save('/tmp/eye-wyrm.png')"
tools/make_texture.py /tmp/eye-wyrm.png data/textures/relief-eye-wyrm --metres 4 --panel 2.4 --lift 0.4 --on data/textures/wyrm-wall.png --period 5 --colors 0 $P
```

Its floor spiral (`floor-wyrm-spiral.txt`, the anchor, its band and floor as references), a spiral stair
seen from above, 3 m across in a 4 m tile of its floor (the medallion's way; no more, or it overran the
chamber's 5 m middle), and the same moved 2 m both ways for an even block's middle:

```bash
python3 - <<'EOF'
import sys; sys.path.insert(0,'tools')
import numpy as np
from PIL import Image, ImageChops
from pixelart import quantize_to_palette, read_palette
a=np.array(Image.open('art/textures/wyrm-spiral-1.png').convert('RGBA')).astype(int); r,g,b=a[...,0],a[...,1],a[...,2]
a[(r>150)&(b>120)&(g<r-60)&(g<b-40),3]=0
im=Image.fromarray(a.astype('uint8'),'RGBA'); im=im.crop(im.getbbox()).convert('RGBa').resize((190,190),Image.BOX).convert('RGBA')
c=np.array(im).astype(float); c[...,3]=np.where(c[...,3]>=160,255,0)
c[(c[...,0]>120)&(c[...,2]>90)&(c[...,1]<c[...,0]-50)&(c[...,1]<c[...,2]-25),3]=0
f=Image.open('data/textures/wyrm-floor.png').convert('RGBA'); f.alpha_composite(Image.fromarray(c.clip(0,255).astype('uint8'),'RGBA'),(33,33))
out=quantize_to_palette(f.convert('RGB'), read_palette('art/style/palette.txt')).convert('RGB')
out.save('data/textures/wyrm-spiral.png')
EOF
tools/shift_medallion.py data/textures/wyrm-spiral.png data/textures/wyrm-floor.png data/textures/wyrm-spiral-corner.png
```

Its frieze (`wyrm-frieze`) is the Wyrm's body coiling along the cornice, a stair cut into its back and
pilgrims walking down it, its eye: a 2 m strip 1 m tall that loops, laid to run on round a room's inside
corners (`*looped-textures*`, see "Themes"). Asked for a strip that loops, the generator drew a coil that
kinked where the strip met itself, and a seam cut or a cross-fade only moved the kink. So it painted over
a flat template that loops by construction, a sine wave across the whole strip with the treads, pilgrims
and eye blocked in (`tools/draw_frieze_template.py`), each take the reference of the next as the prompt was
put right (`texture-wyrm-frieze-template-4.txt`: pilgrims the template's size, facing down the stair):

```bash
tools/draw_frieze_template.py art/textures/wyrm-frieze-template/template-4.png
P=art/prompts; tools/gen_image.py art/textures/wyrm-frieze-wave4.png --prompt "$(cat $P/texture-wyrm-frieze-template-4.txt $P/style-common.txt)" --ref art/textures/wyrm-frieze-template/template-4.png --ref art/textures/wyrm-frieze-wave3-2.png --ref art/style/anchor.png --size 1536x768 -n 2
python3 -c "
import sys; sys.path.insert(0,'tools')
from PIL import Image
from pixelart import adjust_tone, quantize_to_palette, read_palette
im=Image.open('art/textures/wyrm-frieze-wave4-2.png').convert('RGB').resize((128,64),Image.BOX).point(lambda v: min(255, round(v*1.35)))
quantize_to_palette(adjust_tone(im,1.2,None,1.0), read_palette('art/style/palette.txt')).convert('RGB').save('data/textures/wyrm-frieze.png')"
```

The maw's (`texture-maw-wall.txt`, `-floor`, `-gutter`, each with `texture-common.txt` and the imp's turnaround;
the frieze `texture-maw-frieze-2.txt`, with the anchor, `art/themes/maw-concept-d-1.png`, the Crown's altar, the
wall and the first frieze, `art/textures/maw-frieze-1.png`, as references). The wall's blood is boosted before the palette
(`red`, below), or the warm light lost it; the floor's isn't (it read as fresh gore). The gutter is made from the
take's four inner slabs, which have no joint on their outer edges (the take's edges doubled the line where the
texture repeats), in a 4 × 4 grid. The stairs' treads are the wall take's six courses, unboosted and darker, each
a band half a metre tall (`tools/make_maw_tread.py`, which knows the take's joint rows). The frieze's gold is
boosted:

```bash
S=/tmp; P="--palette art/style/palette.txt"
red () { python3 -c "
import sys; from PIL import Image; import numpy as np
im=Image.open(sys.argv[1]).convert('RGB'); hsv=np.array(im.convert('HSV')).astype(float); h,s,v=hsv[...,0],hsv[...,1],hsv[...,2]
m=((h<14)|(h>240))&(s>70); s[m]=np.clip(s[m]*1.7,0,255); v[m]=np.clip(v[m]*1.25,0,255)
Image.fromarray(np.dstack([h,s,v]).astype('uint8'),'HSV').convert('RGB').save(sys.argv[2])" "$1" "$2"; }
red art/textures/maw-wall-2.png $S/maw-wall-red.png
tools/make_texture.py $S/maw-wall-red.png data/textures/maw-wall --metres 4 --contrast 1.6 $P
tools/make_texture.py $S/maw-wall-red.png data/textures/maw-pillar --metres 2 --brightness 0.8 --contrast 1.6 $P
tools/make_texture.py art/textures/maw-floor-1.png data/textures/maw-floor --metres 4 --contrast 1.6 $P
tools/make_texture.py art/textures/maw-floor-1.png data/textures/maw-floor-dark --metres 4 --brightness 0.65 --contrast 1.6 $P
python3 -c "
from PIL import Image
src=Image.open('art/textures/maw-gutter-2.png').convert('RGB'); J=[313,627,940]
cells=[src.crop((J[c],J[r],J[c+1],J[r+1])).resize((314,314),Image.BOX) for r in range(2) for c in range(2)]
order=[[0,1,2,3],[2,3,1,0],[1,0,3,2],[3,2,0,1]]; out=Image.new('RGB',(1256,1256))
for r in range(4):
  for c in range(4): out.paste(cells[order[r][c]],(c*314,r*314))
out.save('$S/maw-gutter-src.png')"
red $S/maw-gutter-src.png $S/maw-gutter-src.png
tools/make_texture.py $S/maw-gutter-src.png data/textures/maw-gutter --metres 2 --contrast 1.3 $P
tools/make_maw_tread.py
tools/make_maw_carvings.py
python3 -c "
import sys; sys.path.insert(0,'tools'); import numpy as np; from PIL import Image
from pixelart import adjust_tone, quantize_to_palette, read_palette
src=Image.open('art/textures/maw-frieze-big-1.png').convert('RGB'); hsv=np.array(src.convert('HSV')).astype(float); h,s,v=hsv[...,0],hsv[...,1],hsv[...,2]
g=(h>14)&(h<34)&(s>90)&(v>90); v[g]=np.clip(v[g]*1.25,0,255); s[g]=np.clip(s[g]*1.1,0,255)
im=Image.fromarray(np.dstack([h,s,v]).astype('uint8'),'HSV').convert('RGB').resize((128,64),Image.BOX)
quantize_to_palette(adjust_tone(im,1.2,None,1.0), read_palette('art/style/palette.txt')).convert('RGB').save('data/textures/maw-frieze.png')"
```

The augury shrines' altar is `cult-altar` (`art/prompts/texture-cult-altar.txt`, the style anchor, the
augury imp's lancet and `stone-2` as references): a 0.7 m strip of four fanged horned skulls a 2 m width
under a bloodied black slab, its margins cropped, lifted 0.4 m (`--lift`, the strip's bottom row
repeated under it) on a 1.25 m texture, so it fits a box from a 0.4 m dais to 1.1 m on any storey, and
turned a metre so its ends fall on odd metres, where the shrines' 2 m altars end. Its top is black marble.
A free-standing pillar's base and capital (`dress columns MATERIAL [BASE CAP OUT DROP]`, `dress-columns`: every pillar no wall touches gets a solid base on its floor, BASE tall and OUT wider every way, of `<MATERIAL>-base`, and a capital CAP tall DROP under the roof, under the cornice, drawn only, of `<MATERIAL>-cap`, over plain steps of MATERIAL back to the shaft (`*column-cap-steps*`: 0.15 and 0.06 m out, 0.12 m each), so from the floor it has an outline rather than one flat underside; the vault and the high hall have them) are plain dressed stone, and the blocks' looks (`look skull-demon column-base column-base-skull column-cap column-cap-demon` and the other three pairs) carve them, so a block has one of four carved pairs or a fifth of the time plain ones. Each carving is a strip of four 0.5 m panels a 2 m texture (`art/prompts/texture-column-common.txt` and `texture-column-<name>.txt`, the anchor, `stone-2` and `frieze-1` as references), turned a quarter metre so a panel's middle lies on the half metre, as a pillar's edges do, and its faces, 1.5 m, show three whole panels; the base's stands on a 1 m texture from the floor, the capital's 0.15 m up a 2.5 m one, which puts it under a roof 9 m over a storey floor less the cornice. The kit gallery places blocks off the half-metre grid, so its panels don't line up; generated levels do:

```bash
for p in base-skull-2 base-bones-1; do tools/make_texture.py art/textures/column-$p.png data/textures/column-${p%-*} --metres 2 --strip 0.75 --period 1 --palette art/style/palette.txt; done
for p in cap-demon-1 cap-gargoyle-1; do tools/make_texture.py art/textures/column-$p.png data/textures/column-${p%-*} --metres 2 --strip 0.75 --lift 0.15 --period 2.5 --palette art/style/palette.txt; done
python3 -c "from PIL import Image, ImageChops; [ImageChops.offset(Image.open(p), 16, 0).save(p) for p in ['data/textures/column-%s.png' % n for n in ('base-skull', 'base-bones', 'cap-demon', 'cap-gargoyle')]]"
```

The factions' cache pedestals are `pedestal-warden`, `pedestal-ash` and `pedestal-company`
(`art/prompts/texture-pedestal-common.txt` and `texture-pedestal-<faction>.txt`, the style anchor, the
faction's window and its material as references): four 0.5 m panels of the faction's emblem a 2 m strip
0.9 m tall, cropped to the panel row (the cap and base overhang it, magenta beside them), so a 0.9 m box on
a floor shows whole panels on any 0.5 m edge. Each stands on a 0.3 m step: a box a plain floor cell looks
onto gets the room's dressed plinth over its foot. Their tops are the stair's grey slabs (the Wardens'), red-brown
block (the Temple's) and planks (the Company's), never `dressed-stone`, which beside carving reads as plaster.

The hall's medallion (`floor-medallion`, surface `medallion`) is an old worn mosaic of the maw, 2.9 m across, in the middle of a 4 m tile of the flagstones: a floor on a 4 m cell's middle shows it whole whichever way the block is turned, as the hall's nave does (the nave's middle three rows, 4 m wide, `M pit, floor medallion`). The Rift Lord's arena (the plain `arena`) has it always, in its plaza's middle: an even-sized block's middle is a corner of the grid, so there it is `floor-medallion-corner` (surface `medallion-corner`), the same picture moved 2 m both ways, the flags under it left where they lie (`tools/shift_medallion.py`: moved with it, they were cut where the picture's cells meet the plain floor). It is in half the halls, apart from their marble (the hall's looks `marble`, `marble-bare` and `bare`, the last two remapping `medallion` to `floor`). Generated on magenta (`art/prompts/floor-medallion.txt`, the anchor, the mosaic, `floor-flags-2` and the title splash as references), keyed, scaled to 186 px, darkened a little and laid over the flagstones:

```bash
python3 -c "from PIL import Image; import numpy as np; a=np.array(Image.open('art/textures/medallion-2.png').convert('RGBA')).astype(int); r,g,b=a[...,0],a[...,1],a[...,2]; a[(r>150)&(b>120)&(g<r-60)&(g<b-40),3]=0; im=Image.fromarray(a.astype('uint8'),'RGBA'); im=im.crop(im.getbbox()).convert('RGBa').resize((186,186),Image.BOX).convert('RGBA'); c=np.array(im).astype(float); c[...,3]=np.where(c[...,3]>=160,255,0); c[(c[...,0]>120)&(c[...,2]>90)&(c[...,1]<c[...,0]-50)&(c[...,1]<c[...,2]-25),3]=0; c[...,:3]*=0.88; f=Image.open('data/textures/floor-flags.png').convert('RGBA'); f.alpha_composite(Image.fromarray(c.clip(0,255).astype('uint8'),'RGBA'),(35,35)); f.convert('RGB').save('/tmp/medallion.png')"
tools/make_texture.py /tmp/medallion.png data/textures/floor-medallion --metres 4 --palette art/style/palette.txt
tools/shift_medallion.py data/textures/floor-medallion.png data/textures/floor-flags.png data/textures/floor-medallion-corner.png
```

(`marble`, `coffers` and `mosaic` were generated with `texture-common.txt` and their own prompt, the
style anchor as the reference, and `beam-2` or `floor-flags-2` as a second for the coffers; the mosaic's prompt is
`texture-mosaic-band.txt`, with the earlier star mosaic (`mosaic-1.png`, `texture-mosaic.txt`) as the second.)

A re-made PNG is picked up by reloading greybox.lisp (`tools/hd reload src/greybox.lisp`),
not by `tools/hd reset`.

## Sound and music

Sounds and music are generated with ElevenLabs (a paid plan: the free one refuses music), the
key in `~/.config/elevenlabs/api_key`. `tools/gen_sfx.py` makes sound effects (0.5 to 30 s,
about 10 credits a second) and `tools/gen_music.py` instrumental tracks (10 to 300 s, about 12 a
second), each writing a `.prompt.json` beside its output like `gen_image.py`. Both save `.wav`
(the API's PCM is stereo) or `.mp3`. Sources and prompts live under `audio/` (`audio/prompts/`,
`audio/sfx/`, `audio/music/`), as `art/` holds the pictures; what the game plays goes in `data/`.

`audio/sfx.md` lists every sound effect the game needs: the moment, the code where it starts,
its clip (prompt `audio/prompts/sfx-<clip>.txt`, ending in a shared style line), duration, takes,
whether it loops and whether it is positional (a mono file on the `:effect` space mixer) or
first-person. Work from it and keep it current.

Sound effects: each clip's takes are `audio/sfx/<clip>-<n>.wav` (`tools/gen_sfx.py`, with the
duration, takes and `--loop` from `audio/sfx.md`), gitignored like the music's. The chosen take
of each goes in `audio/sfx-picks.txt` (`imp-pain 2`; several takes are variants played in
turn, `gain=-3` evens one out, `even` flattens a loop that swells and fades within itself,
`lowcut=120` rolls off the sub-bass of a heavy thud before leveling, which otherwise counts it and
leaves the part speakers play tiny, `start=0.42` starts a take that far in, for one whose burst
comes after a swell, late on what the game shows; `end=0.45` cuts a take there, for one with a second sound after the one
wanted (`game-saved`'s bell); take 1 without a line), and `tools/make_sfx.py [CLIP...]` trims,
levels (the loudest 100 ms at -14 dBFS RMS, peaks under -1 through make_loop.py's limiter),
downmixes positional clips to mono (the `:effect` space mixer takes only mono) and encodes them
to `data/sfx/<clip>.ogg` (`<clip>-1.ogg` ... for variants), listing them in
`data/sfx/index.lisp`. Then `tools/hd '(reload-sounds)'` and `tools/hd reset`. Generated takes
often clip: pick one that doesn't. To try a clip again, rewrite its prompt and `gen_sfx.py ... --add`,
which numbers the new takes on from the last (`<clip>-4.wav`, recorded in `<clip>-4.prompt.json`)
and keeps the old ones; `--influence 0.5` keeps closer to the prompt than the default 0.3. A take
borrowed from another clip is a copy under the next number with a `.prompt.json` saying where it
came from (`cinder-flight-3.wav` is `bolt-flight-2.wav`). A clip taken out of `audio/sfx.md`
leaves the index and `data/sfx/` at the next `make_sfx.py`.

The picker does all that from a page, with the game running: `tools/sfx_picker.py` (or the
`sfx-picker` config in `.claude/launch.json`) serves http://127.0.0.1:8765/, every clip of
`audio/sfx.md` with its takes to hear in the browser (marked when they clip or are quiet).
**Use** on a take, **+**/**−** for variants or the gain buttons rewrite that clip's line in
`audio/sfx-picks.txt`, run `make_sfx.py` on it and have the game swap it in at once
(`reload-sound`, which frees the clip's old voices in the mixing thread and makes new ones,
no reset) and play it 3 m in front of the player (`audition-sound`; a loop for 2 s, even with the
game paused). **▶ In game** converts and loads a clip the game doesn't have yet. Switch as
often as you like. It talks to the game `tools/hd` would (`.eval-port`). Its Ogg files differ
byte for byte each run (Vorbis stream serials), the sound not.

Each track is `audio/music/<name>.wav`, generated from `audio/prompts/music-<name>.txt`: three
minutes for exploration, two for combat. A prompt ends asking for one even texture with no intro
or ending (`music-explore-1` is `music-explore-loop.txt`), which keeps the loop easy to find, and
all share the 1990s General MIDI wavetable style line. `tools/make_loop.py` cuts the loop (its
docstring says how it finds the join): the two ends match in harmony and sound, the first 4 s
crossfaded from what follows the end, so the loop's end runs on into its start. It writes
`<name>-loop.wav` beside the source and, through GStreamer (no ffmpeg or sox here), Ogg Vorbis
into `data/music/`, about a tenth of the size, checking that the Ogg says it holds the same sample
count (`ogg_length`, its last page's granule position, which the game's decoder trims to). Decoding
it back through GStreamer is no check: its timestamps are nanoseconds, and at some lengths it
comes out a sample or two long. Loops come out at whole bars (72.0, 88.6, 60.0, 64.0 s), between 1 and
2 minutes:

```bash
tools/gen_music.py audio/music/combat-8.wav -f audio/prompts/music-combat-8.txt -l 120
tools/make_loop.py audio/music/combat-8.wav data/music/combat-8.ogg --min-loop 50 --loudness -11 --preview /tmp/join.wav
```

then a `define-asset` for it in music.lisp and its name in `*music-moods*`. A re-made track's file is heard only
after a restart of `./run.sh`: each track's voice is made once and kept across rebuilds and reloads
(`*connected-voices*`), and plays the file it was made from. `--preview` writes the
join, 8 s either side, to listen to; `--pick 2` takes the next-best join, and `--start` keeps the
loop to a later part of a track.

`--loudness` evens out what the generator made: its takes came 5 dB apart (a drum section as
loud as combat). Exploration loops are -14 LUFS, combat -11, so a fight comes in a little louder;
a gain that would clip goes through a look-ahead limiter. They were cut with: explore-1
`--min-loop 100`, explore-3 `--min-loop 90`, combat `--min-loop 50`.

What exploration wants, from listening: an instrument always playing a melody over a moving
part (explore-1's strings, harp and bell). Drones and pads with little over them (the first
explore-2 and -3, kept as `*-drone.wav`) were off-putting, and flute, lute and harp arpeggios
(`music-explore-2-pastoral.txt`) came out pastoral, a meadow rather than a crypt. Asked for
"unobtrusive", the generator gave drones; "something is always moving: no drones, no long held
notes on their own" fixed that. explore-3 is take 2 of `music-explore-3.txt` (dulcimer and
marimba ostinato, horn and clarinet, frame drum; rather jolly, kept for its curious undertone).

Two later tries were turned down (`music-explore-waltz.txt`, `music-combat-macabre.txt`, takes
in `audio/music/explore-waltz-*.wav` and `combat-macabre-*.wav`): a music-box waltz on celesta,
violin and bassoon was too peaceful ("there should be some tension, we are in a dungeon"), and a
danse macabre in 6/8 on xylophone and solo violin wasn't combat music at all. Combat should be in
the trailer's vein (`music-trailer-plan.json`: driving drums, low brass stabs, a tense high string
figure, a dark theme). Their replacements, `music-explore-tense-plan.json` and
`music-combat-battle-plan.json` (`music_v2_5` plans, three and two 60 s sections of one texture),
were never sent: the account's credits ran out (2026-11-16). Each line of a plan's text must be at
most 200 characters. Composed, they became explore-5 and combat-7 (below).

**The boss's themes** (`*boss-themes*`, music.lisp) are whole pieces, not loops cut out of one: each
half of a theme is a generated piece of about two minutes with a beginning, a middle and an end, its
last chord dying away into silence, and the game loops it whole, so its only join is that silence
running into its first note. There are three themes: the three takes of `audio/prompts/music-boss-plan-9.json`
(126 s: twelve sections of 4 and 6 s, each a moment of a fight with a rhythm, lead and register of its
own, a four-note horn motif coming back now and then; a development of eight in G minor and back; a
climax of three; a last D minor chord) and takes 1, 2 and the second of two extra takes of `music-boss-plan-9-rage.json` (take 3 went silent for 7 s; 124 s, opening on the roar,
its development in A flat minor, a last E flat minor chord). Both came out at 120 BPM. A few non-western
instruments come in some sections only (koto, shanai, taiko, darbuka, shamisen). Every section keeps the
whole orchestra under its featured instruments, sustained strings, brass, horns and organ, with brass
and strings in front of the drums: plan 8, the same pieces with thinner sections (koto and pizzicato
alone, drums alone to open), was nice to listen to but in a fight only its drums came through the
effects. Plan 9 has 45 to 69% of its sound between 250 Hz and 4 kHz, its thinnest tenth 35 to 61%; plan
8 had 10% there. It plays at `*boss-music-gain*` (1.4) of the other tracks' volume, since levelled
alike it sounded quieter. `tools/whole_loop.py` makes each one a loop: from its first sound to the
file's end, the last 0.2 s faded, levelled to -11 LUFS:

```bash
tools/gen_music.py audio/music/boss-plan9.wav --plan audio/prompts/music-boss-plan-9.json -n 3
tools/gen_music.py audio/music/boss-plan9-rage-more.wav --plan audio/prompts/music-boss-plan-9-rage.json -n 2
for t in 1 2 3; do tools/whole_loop.py audio/music/boss-plan9-$t.wav data/music/boss-$t.ogg --loudness -11; done
tools/whole_loop.py audio/music/boss-plan9-rage-1.wav data/music/boss-1-rage.ogg --loudness -11
tools/whole_loop.py audio/music/boss-plan9-rage-2.wav data/music/boss-2-rage.ogg --loudness -11
tools/whole_loop.py audio/music/boss-plan9-rage-more-2.wav data/music/boss-3-rage.ogg --loudness -11
```

What went before, all of it heard and turned down: the composed theme (`compose_boss.py`) and one long
text prompt (`music-boss-1.txt`, `-2.txt`) read as "pseudo-epic"; the shorts' music (two sections of 4
to 6 s, `../hexmaw-marketing/trailer/music/*-short-plan.json`) worked, so plans 3 and 4 strung many
short sections together; asking for "screaming" or "shrieking" gave vocals. Then looping. The
generator doesn't keep a plan's section lengths (a 4 s taiko section came out 20 s long), and it
sometimes fades a section to silence mid-piece and goes on after it, most often after a drums-only
section. Every loop cut out of a piece left a join that could be heard: matching two moments
(`make_loop.py`), on whole bars, splicing out the silences, cutting a bar before a fade into a fresh
start, keeping its fades with a breath of silence after each (too obvious every 30 s), bookending the
piece with a steady bed (plans 6a, 6c) or drums alone (plan 7a) and joining inside it, and asking the
generator to close a half on its own opening (plan 5, whose repeats it moved). So a piece that ends.

**Composed music.** Music can also be written out as notes: `tools/compose_*.py` are pieces,
each a function returning its notes plus its General MIDI instruments, and `tools/midi_music.py` (the shared part) writes them as MIDI, renders that through
GStreamer's FluidSynth element and the FluidR3_GM soundfont, `/usr/share/sounds/sf2/FluidR3_GM.sf2`
(`apt install fluid-soundfont-gm`, MIT), and finishes the loop with
make_loop.py's loudness and encoding. It renders the piece twice and keeps the second pass, which
opens with the first's reverb tails, so the join needs no crossfade; the beat is chosen so the
loop is a whole number of samples and of FluidSynth's 64-sample blocks, and the two passes then
correlate at 1.0000 (the title at 0.9959: its tails differ a little from pass to pass). The tracks were
first rendered with TimGM6mb, a smaller set with the sound of a 1990s wavetable card, and moved to
FluidR3_GM on 2026-11-05 because TimGM6mb is GPL-2 and whether a rendering is bound by that is
unsettled; GeneralUser GS was tried too. A dense piece clips inside FluidSynth before the limiter can act, so a piece
passes its own synth `gain` (combat 0.4, exploration 0.8) and the run warns of any clipped samples.
No credits, 17 s a render. `compose_title.py` is the main menu's: C minor at 75 BPM, 102 s, a
horn theme, a choir, the theme on brass over an organ, a solo cello, all over a harp's arpeggio.
The current explore-2 is `compose_explore.py`: D minor at 80 BPM, horn
and low clarinet over dulcimer, bass, frame drum, timpani and bell, with no C or F major (a first
version with them, and an octave higher, was right but too bright for a dungeon):

```bash
tools/compose_explore.py audio/music/explore-2 data/music/explore-2.ogg --preview /tmp/join.wav
tools/compose_combat.py audio/music/combat-5 data/music/combat-5.ogg --preview /tmp/join.wav
tools/compose_title.py audio/music/title data/music/title.ogg --preview /tmp/join.wav
tools/compose_explore_4.py audio/music/explore-4 data/music/explore-4.ogg --preview /tmp/join.wav
tools/compose_explore_5.py audio/music/explore-5 data/music/explore-5.ogg --preview /tmp/join.wav
tools/compose_combat_6.py audio/music/combat-6 data/music/combat-6.ogg --preview /tmp/join.wav
tools/compose_combat_7.py audio/music/combat-7 data/music/combat-7.ogg --preview /tmp/join.wav
```

The boss's first theme, `compose_boss.py`, of which nothing ships now (its halves gave way to the
generated themes above; `tools/compose_boss.py 1 audio/music/boss-1 /tmp/boss-1.ogg` still renders one), is F minor, a key no other track uses, at 125 BPM, 76.8 s a half:
the first half (`1`) a funeral weight, the theme low on horns over a church organ's pedal, a string
ostinato and a tolling bell, trombones under a choir, a counter-melody in D flat and G flat, the theme
again with strings, and brass stabs and timpani back into the start; the second (`2`), from the boss's
turn, the same theme and chords scored fuller and driven twice as hard (violins in sixteenths, the
organ's chords, trumpets over the horns, a bass drum on every beat, a snare on the backbeat). Its
sting, struck as the gate dropped, was taken out of the game.

`compose_combat.py` is combat-5, a battle piece after combat-3: E minor at 160 BPM, 64 bars, a
96 s loop, cellos grinding over contrabasses, drums, taiko and timpani on every beat, brass stabs,
a tremolo string figure, a horn theme, choir and orchestra hits, the Phrygian F major for menace;
its four sections come twice, scored anew the second time. At 120 BPM it lacked energy: combat-3,
asked for 110, plays at about 160 (a tempo estimate from onset autocorrelation finds half of it,
0.75 s), and once at 160, 32 bars (48 s) was too short.

The four after it were made to sound unlike every track before them, in keys none of those use:

- explore-4, `compose_explore_4.py`: a lament in 12/8 in F# minor, a dotted quarter at 0.9 s, 115 s;
  a harpsichord breaking the chords in eighths over a plucked bass falling F#, E, D, C#, the theme
  on English horn, a bassoon's answer, a solo viola over a celesta.
- explore-5, `compose_explore_5.py`: tense, B minor at 83 BPM, 92 s; contrabasses pulsing in eighths
  a half step off the root like footsteps, a heartbeat bass drum, a solo cello's theme full of half
  steps, a low flute and a muted trumpet. Each section keeps to one colour beside the pulse: with
  every layer playing from the second section on it was a din, and a pizzicato cluster struck every
  eight bars stood out as a noise.
- combat-6, `compose_combat_6.py`: a war dance in 7/8 (2 + 2 + 3) in C# Phrygian dominant, an eighth
  at 0.18 s, 81 s; a modal riff on bassoon, basses and pizzicato on every eighth, tuba and trombones
  on the accents, hand drums, the theme on oboe and shanai, a choir chanting. `run`'s `beats` is the
  beats a bar (7 eighths here; the beat is whatever note the piece counts in).
- combat-7, `compose_combat_7.py`: G minor at 150 BPM, 102 s, in the trailer's vein; a violin figure
  in sixteenths circling each chord's fifth by half steps, cellos and basses hammering eighths, bass
  drum, taiko and timpani on every beat, bare fifths stabbed by trombones and tuba, a creeping low
  horn theme, a chanting choir. Only G minor, C minor, A flat and D: its first version, the theme on
  trumpets climbing over full brass chords in B flat, E flat and F, was too triumphant.

Harmony picks a decoder by the file's extension, and quickloads its system when it isn't loaded;
the binary has no Quicklisp, so each format the game plays is a dependency in the .asd
(`cl-mixed-vorbis` for `.ogg`; a `.wav` would need `cl-mixed-wav`, not there yet). A changed `main` class or new
dependency needs a restart of `./run.sh`. In this version, `trial:seek` on a voice fails
(`mixed:seek` takes no `:by`); seek its source by frames instead. A vorbis source's
`frame-count` reads twice the real length, though it ends and loops where it should.

## Splash screens

The main menu, the loading screen, the death screen and the victory screen draw a picture over the whole window
(`splash-backdrop` in menu.lisp), cropped to cover it, with nearest filtering and a dark
veil (`*splash-dim*`, 0.6) so it stays in the background. Each is a generated 1536 × 1024 picture: `art/prompts/splash-common.txt`
(16:9 crop, no text, a calm dark centre for the menu) plus `splash-title.txt`,
`splash-loading.txt` or `splash-death.txt`. The title references the four monsters' turnarounds, the loading
screen the imp's turnaround, the stone wall and the torch, and the death screen those three
and the shield and sword (`art/sword-shield/ref-shield-a2.png`, `ref-sword-idle.png`).
The title is the maw: the hall's far end is a mouth hewn in the rock, fangs above and
below, its black throat the calm centre the menu sits in (`art/splash/maw-1.png`; the
`title-*.png` before it had a ritual dagger in an altar):

```bash
P=art/prompts; tools/gen_image.py art/splash/maw.png --prompt "$(cat $P/splash-common.txt $P/splash-title.txt)" --ref art/imp/turnaround.png --ref art/acolyte/turnaround-2.png --ref art/knight/runic-turnaround-3.png --ref art/harpy/turnaround-2.png --size 1536x1024 -n 2
```

`tools/make_splash.py` crops it to 16:9 (`--shift` -1 keeps the top, 1 the bottom) and
box-filters it to 640 × 360, 2 screen pixels per splash pixel at 1280 × 720. It keeps every
colour by default: a 64-colour palette turned the knight's blue runes yellow.

```bash
tools/make_splash.py art/splash/maw-1.png data/splash/title --shift -0.3
tools/make_splash.py art/splash/loading-1.png data/splash/loading
tools/make_splash.py art/splash/death-1.png data/splash/death
tools/make_splash.py art/splash/victory-2.png data/splash/victory --shift 0.3
```

The menu pass caches the picture by path and outlives scenes, so a re-made one shows after a
restart of `./run.sh`.

## Monster sprites

A monster starts as a 5-view turnaround sheet (front, front-quarter, side,
back-quarter, back; magenta background, cyan separators). `tools/slice_turnaround.py`
keys and slices it into `data/sprites/<monster>/turnaround.png` plus a `.lisp` index:

```bash
python3 tools/slice_turnaround.py art/imp/turnaround.png data/sprites/imp/turnaround --height 96 --mirror back-quarter
```

The acolyte's sheet is `art/acolyte/turnaround-2.png`, generated by `tools/gen_image.py` from
`art/prompts/acolyte-turnaround.txt` with the imp's sheet as the style reference. It is
sliced at `--height 115` (and `--mirror back-quarter`) so that, at `*acolyte-height*` 1.8 m,
its art pixels match the imp's.

The harpy's sheet is `art/harpy/turnaround-2.png` (`art/prompts/harpy-turnaround.txt`, the imp's,
acolyte's and knight's sheets as style references), drawn hovering with its wings raised.
Sliced at `--height 116` for its 1.8 m, wingtips to talons, with `--filter box`: averaging
keeps the yellow eyes and rust claws that nearest-neighbour speckles away (`--colors` merges
them into the browns, so leave it off). No views needed mirroring.

```bash
python3 tools/slice_turnaround.py art/harpy/turnaround-2.png data/sprites/harpy/turnaround --height 116 --filter box
```

Its dive (wind-up, then the dive) is made like the knight's animations: one sheet per view
opening with a copy of the hovering pose, `harpy-dive-common.txt` plus `harpy-view-<view>.txt`,
the turnaround and `art/harpy/stand-<view>.png` (its cells, cut from the turnaround) as
references, the side and back views adding `harpy-follow.txt` with the front,
`dive-front-2.png`, as the third; the front-quarter takes `harpy-view-front-quarter-strict.txt`
and no front instead. Its wingbeat can't be a row: at full spread the wings cross into the
next cell however small the reference draws the harpy. So `harpy-flap-common.txt` asks for a
2 x 2 grid of the four frames (top, downstroke, bottom, upstroke) with no hovering copy, the
top frame being the hovering pose, and `--grid` makes `slice_views.py` read each sheet as one
row; the other views follow `flap-front-c-1.png` with `harpy-flap-follow.txt`. The grid's two
rows are drawn apart, so each frame stands on its own lowest pixel: the bottom of the stroke,
whose wingtips hang below the talons, lifts the body a little.

```bash
python3 tools/slice_views.py data/sprites/harpy dive:10 art/harpy/dive-front-2.png art/harpy/dive-{front-quarter,side,back-quarter,back}.png --height 928 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box
python3 tools/slice_views.py data/sprites/harpy flap:20 art/harpy/flap-front-c-1.png art/harpy/flap-{front-quarter,side,back-quarter,back}.png --height 928 --frame 1 --grid --pixel 8 --anchor bottom --filter box
```

Its flinch (`harpy-hurt-common.txt`, jolt then stagger) is made like the dive, the side and back
views following `hurt-front-1.png`:

```bash
python3 tools/slice_views.py data/sprites/harpy hurt:10 art/harpy/hurt-front-1.png art/harpy/hurt-{front-quarter,side,back-quarter,back}.png --height 928 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box
```

Knocked down (`harpy-downed.txt`, front only, `downed-2.png`) is a 2 x 4 grid whose first cell is
a copy of the hovering pose, to set the scale: it is 494 px tall, so `--pixel 4.26` makes it
116 px. It is sliced as an animation of its own and deleted:

```bash
python3 tools/slice_frames.py art/harpy/downed-2.png data/sprites/harpy --pixel 4.26 --anchor bottom --filter box scale:1 downed:6 && rm data/sprites/harpy/scale.*
```

The game assumes the three turned views face image-left and mirrors them for the
other side. Generated sheets aren't always consistent (the imp's back-quarter faced
right), so look at each view and pass the odd ones to `--mirror`. To check angle
selection in game, orbit the camera around the sprite and screenshot each 45°.

Effect animations (projectiles, impacts) start as a grid of frames, same magenta and
cyan convention; rows and cell sizes may be uneven, and empty cells are skipped.
`tools/slice_frames.py` writes one strip per animation, `<name>.png` plus `.lisp`, and
also removes the pink glow generators paint into the background. `--pixel` is the size
of one art pixel in the source:

```bash
python3 tools/slice_frames.py art/spells/bolt.webp data/sprites/bolt --pixel 5 flight:5 burst:7
```

The casting hands are made the spear's way (below): one generated picture per pose, the whole
1536 × 1024 screen, both gauntlets with their backs to the camera and the fire behind the fingers
(`art/prompts/hands-common.txt`, which says so for every pose, plus `hands-<pose>.txt`; the sword's
idle frame and the spear's rest pose as references, the other poses adding `hands-follow.txt` and
the chosen rest pose, `art/hands/idle-2.png`; the rest pose took the old bare-handed sheet,
`art/hands/fire-hands.png`, as a third reference for how the hands are held). The common file
also says the thumbs are on the inner edges, toward each other, as they must be with the backs to
the camera: asked only for the backs, the generator drew a pose's hands swapped now and then,
thumbs on the outside (the release and the hands flung open were drawn again for it, their
`-thumbs` takes). A pose that turns the palms up to the camera, as healing's rise does, has them
on the outside. The idle flicker
is the rest pose's hands over two other takes' fire (`tools/swap_fire.py`, each frame the other
take's fire alone), since a take asked for only other flames moved the hands too. The motifs
(Absorb, healing, ward; `*hand-motifs*`) have no fire: `hands-common-magic.txt` in place of the common
file (no fire, the magic as the pose says) and `hands-follow-magic.txt`, plus `hands-absorb-idle`,
`-absorb-void`, `-heal-idle`, `-heal-rise`, `-heal-wrap`, `-heal-fade`, `-ward-idle`, `-ward-push`,
`-ward-pane` and `-ward-fade` (`art/hands/gen-motifs.sh` makes them all). Each idle's frames are made
from one picture by `tools/animate_idle.py` (its docstring has the command lines), changing only the
magic's pixels so the hands stay still: the void's specks orbit and its ring pulses, the specks that
would sit still taken out (`spin`), and both voids' rims are redrawn over the spun and turned frames
(`rim`: a navy outer ring, a deep blue one and an ice inner edge lit from the upper left with a glint,
pale dashes round it turning half their spacing a frame, and on the held void the streaks shaded navy
to ice as they reach it); those spun and turned frames are made afresh by the commands in the frames
file, not kept; only a band of light running up the healing ribbons is drawn, over
the ward's rest pose's gauntlets with its hexagon taken out (`flow --hands`: the generator drew no steel
under the ribbons, and the rest poses' gauntlets lie within a few pixels of each other); the ward's hexagon and rune give way to three
hexagons drawn in code, one above two, each frame one of them bold (`hexes`). The Absorb void's loop is one
picture turned a quarter at a time by `tools/turn_spiral.py --all`, the void drawn clear of the hands:
asked for it turned, the generator moved the hands too. Their lines in the frames file end in
`magic`, so `make_shield.py` keys only magenta (the void's blue would go with the old keying) and,
with `--glow`, keeps every bright colour light, not only fire's, and keeps its own colours instead of
sharing the strip's `--colors` (squeezed in with the fire, the void's few blues went grey and yellow).
What `animate_idle.py` draws in art pixels it lays on exactly the boxes `make_shield.py` averages, the
picture mirrored for `--corner right` (`ArtGrid`): drawn on a plain 5-pixel grid, a one-pixel ring
straddled two boxes and blended into mud.
`art/hands/hands-frames.txt` places them, 3 idle frames and the 8 of the cast, then each motif's (4
idle (the ward's 3), Absorb's 4 of its stance, healing's and ward's 6 of their cast), at 0.2 art pixels a source pixel (the spear's 0.254 drew them so big
they hid the middle of the view), and `--glow` keeps the fire out of the darkening
(darkened, white fire went grey and the palette made it pale blue):

```bash
tools/gen_image.py art/hands/gather.png --prompt "$(cat art/prompts/hands-{common,gather,follow}.txt)" --ref art/sword-shield/ref-sword-idle.png --ref art/spear/idle-2.png --ref art/hands/idle-2.png --size 1536x1024 -n 2
tools/swap_fire.py art/hands/idle-2.png art/hands/flicker-1.png art/hands/flicker-1-fire.png
tools/swap_fire.py art/hands/idle-2.png art/hands/flicker-2.png art/hands/flicker-2-fire.png
tools/turn_spiral.py art/hands/absorb-void-1.png art/hands/absorb-void-turn --centre 767,593 --radius 182 --all
tools/make_shield.py --corner right --glow art/hands/hands-frames.txt data/sprites/hands/hands
tools/restyle.py --house data/sprites/hands/hands.png
```

The sword is one 12-frame strip (4 idle, then an 8-frame slash), each cell about 326 × 250
art pixels (the height `*sword-height*` expects), drawn with square pixels
(`*sword-stretch*` 1.0, unlike the hands). It starts as a 3D
model posed in Blender: `art/sword/sword.blend`, rigged and rendered by `tools/blender_sword.py`
(its docstring covers build, update, reframe and render; `tools/blender` runs the flatpak on
the NVIDIA GPU). Close the Blender window, or File → Revert, after a script changes the
.blend, or the window's next save undoes it. The render at art scale is a 4 × 3 sheet,
which an image generator restyles; `art/sword/restyle.png` is that
restyle. Save the generator's download into the project: an image pasted into chat arrives
shrunk and recompressed.

```bash
tools/blender -b --python tools/blender_sword.py -- render art/sword/sword.blend art/sword-pixel --height 250
python3 tools/slice_frames.py art/sword/restyle.png data/sprites/sword --pixel 1.25 --margin 2 --filter box --colors 48 sword:12
```

`--pixel` scales the restyled cells back to the render's size. Generated sheets are noisy
below their pixel grid: `--filter box` averages instead of picking one source pixel, and
`--colors 48` flattens the speckle onto one palette for all frames. To use the raw render instead,
slice `art/sword-pixel/sheet.png` with `--exact --margin 0`; `--exact` keys only pure magenta
and keeps the render's outlines and bluish steel.

The shield started as generated pictures of both hands from behind
(`art/prompts/sword-shield-common.txt` plus `sword-shield-idle-<a..d>.txt`, the sword's idle
frame as the reference, `art/sword-shield/idle-*.png`). Only the a-1 grip on the straps was
right; `sword-shield-merge-rim.txt` put that hand and its straps (`ref-hand-a1.png`, cut from
it) on a-2's steel-rimmed shield (`ref-shield-a2.png`) drawn bigger, `merge-1.png` giving the
size, into `art/sword-shield/merge-rim-1.png`. Every frame is that one picture moved and
scaled, so the grip is the same in all of them: `tools/extend_arm.py` lengthens its forearm
past the picture's edges along the rays from the arm's vanishing point (so a raised shield
shows no cut-off arm), and `tools/make_shield.py` places, darkens and palettes the frames
listed in `art/sword-shield/shield-frames.txt` (scale and where the fist goes on screen,
counted from the bottom-left corner) into the strip:

```bash
tools/extend_arm.py art/sword-shield/merge-rim-1.png art/sword-shield/merge-rim-1-arm.png --vanish 234,720 --edge 0,866 --edge 200,1010 --pad 600,500
tools/make_shield.py art/sword-shield/shield-frames.txt data/sprites/sword/shield
```

The picture's bottom edge cuts the shield, so no frame may lift it on screen (the frames file
says how far is safe), and the shield can't turn: the bash is a push straight out.

The spear (`art/spear/`) is one generated picture per pose, the whole 1536 × 1024 canvas
being the screen, both gauntlets on the shaft, their forearms running off the bottom edge so
the one sprite can stand against the bottom-right corner: `art/prompts/spear-common.txt` plus
`spear-<pose>.txt` (idle, drawback, thrust, extend, recover; jolt, sweep, sweep-windup-long,
sweep-follow-long for the counter and the sweep; the jolt, the set pose driven back, adds
`art/spear/set-2.png`, from `spear-set.txt`, as a third reference, and the sweep's wind-up and
follow-through add `spear-sweep-length.txt` and `art/spear/sweep-2.png`, so the spear stays its
length: asked without it, they drew it half as long), with the sword's idle frame
(`art/sword-shield/ref-sword-idle.png`) as the reference, the other poses adding
`spear-follow.txt` and the chosen idle picture as the second. `tools/make_shield.py
--corner right` places them against the bottom-right corner, as the sword sits, from
`art/spear/spear-frames.txt` (4 idle entries, the 8 of the thrust, the jolt and the sweep's 4). The strip is placed by its aim, so its side edges show on screen: nothing may reach a
picture's left or right edge (the sweep's wind-up, whose spearhead did, is moved left):

```bash
tools/gen_image.py art/spear/extend.png --prompt "$(cat art/prompts/spear-{common,extend,follow}.txt)" --ref art/sword-shield/ref-sword-idle.png --ref art/spear/idle-2.png --size 1536x1024 -n 2
tools/make_shield.py --corner right --side-margin 80 art/spear/spear-frames.txt data/sprites/spear/spear
```

A pose whose shaft came out short is lengthened by `tools/extend_shaft.py`, which lays a plain
stretch of the shaft again along its line past the end and puts the end's cap back on: the sweep's
wind-up and follow-through (its docstring has the command; the frames file says how far each went).
The follow-through is moved right so its butt end stays near the view's middle, which puts its
spearhead past the strip's corner: `--side-margin 80` keeps 80 art pixels past the corner
instead of the bottom's 6, the index says so (`:overhang`), and `layout-sword` sits the strip that
far past, so the screen's edge cuts the spearhead, never the strip's.

The maul (`art/maul/`) is a 3D model built by script, its renders redrawn as pixel art: image
generators couldn't draw its head the right way round (it lies in the plane of the blow, so on
screen it stands up and down, broad side to the player, and strikes end first; asked for that,
they drew it broadside, end-on, or carried on along the haft like a mace; the tries are in the art
attic). `tools/render_maul.py` is the model (an ash haft, grip and bands, a 38 cm forged-steel
head, the sword's gauntlet in both hands, the left mirrored) and its eight poses in camera space
(`POSES`: idle, raise, charged, strike, impact, recover, shake-lift, shake-swing, shake-slam), each the head's
place and the haft's way, the head's axis `cross(+X, haft)`, and each hand's grip and elbow, the
way the back of the hand faces (`right_back`, `left_back`: outward, the right hand's to the right
and the left's to the left, the fingers round the inside of the haft and under it), a roll of hand
and forearm together about the haft (`right_roll`), and `right_open` for an open hand, the haft
resting on the palm and the fingers closed only to `OPEN_CURL`, about its middle as the player sees
it (the rest pose's far hand: a fist there wrapped the whole haft, and turning only the hand bent
the wrist into a hook). The wrist never bends: hand and forearm are one line. A forearm running back
toward its elbow turns its hand however that runs, and where the haft points away from low hands
that put the hand under the haft, palm up; a hand whose back then faces more than 60° from its
BACK (`BACK_TURN`) is turned to it, its forearm running back nearly along the haft instead. The
left hand grips higher there (`CLOSE_GRIP`), or only its cuff showed at the screen's edge. The
gauntlets are render_sword's with a thumb of their own (`thumb_parts`) hugging the thicker grip, as far
as `THUMB_REACH` round it, about the haft's middle as the player sees it (further, it crossed it).
It previews them in seconds with render_sword's rasterizer. A head stands upright only with the haft
running nearly level, forward from low hands (perspective makes it rise on screen); tipped up, the
head tips back with it. A head driven into the floor at the player's feet is below the screen, so
the slam shows the hands and haft only, and the dust shows the impact. Coming down in front, the
haft points at the camera and shows only its end cap, so the frame between the lift and the slam
(shake-swing) swings the head down and out to the right, the haft's length showing. `tools/blender_maul.py`
builds `art/maul/maul.blend` from it (a `Maul` empty and a grip per hand, keyed per pose and constant
between, each hand with both fists and which shows keyed too: pose them by hand there) and renders it toon-shaded with blender_sword's materials into
`art/maul/renders/frame_01.png` .. `09`, the whole 1536 × 1024 screen each. The image generator
then redraws each in the spear's and sword's style (`art/prompts/maul-restyle.txt`, the render as
the first reference, the spear's idle and the sword's as the style), into `art/maul/restyle/<pose>-N.png`:
traced over a render, it keeps the composition to a pixel or two. Handed a whole restyled frame as a
fourth reference it copied that frame's pose instead, so the gauntlets' look comes from a close-up cut
from the recover frame (`restyle/recover-detail.png`, with `maul-restyle-detail.txt`), which it can't
copy as a pose, and on the slam it drew the butt end's cap as a
second head until told the head is out of sight (`maul-restyle-butt.txt`). `art/maul/maul-frames.txt`
places the chosen takes as the spear's pictures are, at its scale, 14 art pixels low so what runs off a
picture's top is cut above the screen's (the idle 50, so at rest the hands and head hide less of the view); its template's `:aim` is measured from the impact frame's head.

```bash
tools/render_maul.py /tmp/maul-preview --pixel 4
tools/blender -b --python tools/blender_maul.py -- build art/maul/maul.blend --force
tools/blender -b --python tools/blender_maul.py -- render art/maul/maul.blend art/maul/renders
tools/gen_image.py art/maul/restyle/strike.png --prompt-file art/prompts/maul-restyle.txt --ref art/maul/renders/frame_04.png --ref art/spear/idle-2.png --ref art/sword-shield/ref-sword-idle.png --size 1536x1024 -n 2
tools/make_shield.py --corner right art/maul/maul-frames.txt data/sprites/maul/maul
```

Generators can't keep a motion sequence across a grid of first-person poses, and they draw
a depth move (pulling a weapon back toward the viewer) badly. Ask for one pose per image,
attach the first as the design reference, and describe each pose in screen positions.

A re-sliced PNG isn't picked up by `tools/hd reset` (loaded assets stay);
`tools/hd reload src/<file that defines it>.lisp` reloads it and rebuilds the scene.

A monster's walk is one strip of 4 frames per view, in the turnaround's view order. It
comes as one generated sheet per view (`art/imp/walk-<view>.png`), each
drawing the imp at its own size. `tools/slice_views.py` scales every sheet to one sprite
height, mirrors the views that face right frame by frame (here the back-quarter), stacks
them and slices the stack; `--pixel` = height / 96 makes the imp as tall as a turnaround
cell. It is `tools/stack_views.py` and `tools/slice_frames.py` in one step: the stacked sheet
(10 MB or so) stays in memory, since it rebuilds exactly from the per-view sheets, and
`.gitignore` keeps any written one (`*-sheet.png`) out of git. To look at it, run
`stack_views.py` with the same stacking options:

```bash
python3 tools/slice_views.py data/sprites/imp walk:20 art/imp/walk-{front,front-quarter,side,back-quarter,back}.png --height 768 --mirror 4 --pixel 8 --anchor bottom --filter box
```

The creature's `walk-animation` names it. The billboard picks the view as for standing,
and the frame follows the distance walked (`stride` metres per frame), so the feet keep
pace with `walk-speed`.

The attack (a claw swipe: wind-up, lunge, strike, recover) is built the same way from
`art/imp/attack-<view>.png`. The front two were made by hand; the other three, which keep
their takes' names (`attack-side-1`, `attack-back-quarter-1`, `attack-back-b-2`), came from `tools/gen_image.py` with `art/prompts/imp-attack-common.txt`
plus the view's file, referencing the turnaround, that view's walk sheet and the two
finished attack sheets. `slice_views.py` scales by the tallest frame, here the raised
claw, which stands about 1.15 times the imp's height, so the stack is taller than the
walk's to keep the standing imp at 96 px (cells come out 110 px tall):

```bash
python3 tools/slice_views.py data/sprites/imp attack:20 art/imp/attack-front.png art/imp/attack-front-quarter.png art/imp/attack-side-1.png art/imp/attack-back-quarter-1.png art/imp/attack-back-b-2.png --height 880 --mirror 4 --pixel 8 --anchor bottom --filter box
```

The flinch on a hit is 2 frames per view (jolt, then stagger), played over
`*stagger-time*` instead of the old squash: `art/imp/hurt-<view>-N.png`, generated per view
with `art/prompts/imp-hurt-common.txt`, `imp-hurt-layout.txt` and `imp-hurt-<view>.txt`
(the other views add `imp-hurt-follow.txt` and reference the finished front,
`hurt-front-3.png`). The generator draws every sheet about the same height whatever
the reference's scale, so a sheet's scale can't be taken from its walk sheet; the
buckled jolt frame is about 0.83 of standing height, hence `--height 640`:

```bash
python3 tools/slice_views.py data/sprites/imp hurt:10 art/imp/hurt-front-3.png art/imp/hurt-front-quarter-2.png art/imp/hurt-side-2.png art/imp/hurt-back-quarter-2.png art/imp/hurt-back-2.png --height 640 --mirror 4 --pixel 8 --anchor bottom --filter box
```

To look at a flinch frame, `(setf *hit-stop* 1000.0)` and `(setf (stagger imp) 0.3)` (jolt)
or `0.1` (stagger).

The acolyte's cast (wind-up, raised hand with the fireball, release, recover) has no walk
sheets to follow, so each view's reference is its standing cell cut from the turnaround
(`art/acolyte/stand-<view>.png`). The front came first, from
`art/prompts/acolyte-cast-common.txt` plus `acolyte-cast-front.txt`; the other views add
`acolyte-cast-follow.txt` and their own file, and reference the chosen front,
`cast-front-3.png`. The fire rises above the cowl in some views and not others, so
`--frame 4` scales each view by its standing recover frame instead of the tallest, and
`--pixel 8` slices that to the turnaround's 115 px (cells come out 125 px tall):

```bash
python3 tools/slice_views.py data/sprites/acolyte cast:20 art/acolyte/cast-front-3.png art/acolyte/cast-front-quarter-1.png art/acolyte/cast-side-2.png art/acolyte/cast-back-quarter-1.png art/acolyte/cast-back-1.png --height 920 --frame 4 --mirror 4 --pixel 8 --anchor bottom --filter box
```

Its flinch is made the same way (`acolyte-hurt-common.txt`, `-follow.txt`, `-<view>.txt`,
the other views referencing `hurt-front-2.png`), but a pain pose has no frame that is the
same in every view to scale by. So each sheet opens with a copy of the standing pose:
`--frame 1` scales by it and `--blank 1` drops it before slicing:

```bash
python3 tools/slice_views.py data/sprites/acolyte hurt:10 art/acolyte/hurt-{front,front-quarter,side,back-quarter,back}-2.png --height 920 --frame 1 --blank 1 --mirror 4 --pixel 8 --anchor bottom --filter box
```

Its death (`art/prompts/acolyte-death.txt`, front only, 2 × 4 like the imp's) burns the
acolyte away and leaves its empty robe as the corpse. Frame 1, the jolted acolyte, is
407 px tall in `death-1.png`, so `--pixel 3.54` makes it 115 px:

```bash
python3 tools/slice_frames.py art/acolyte/death-1.png data/sprites/acolyte --pixel 3.54 --anchor bottom --filter box death:8
```

The knight (horned helm, blackened plate, a steel tower shield carved with glowing runes) is
`art/knight/runic-turnaround-3.png` (`art/prompts/knight-turnaround.txt`, the imp's and
acolyte's sheets as style references), sliced at `--height 125` for its 1.95 m, horns
included. The `art/knight/` files without `runic-` are an earlier crusader design, dropped.
Its views needed no mirroring. Its block (impact, then brace) exists only for the front and
front-quarter, the views its shield covers, made like the acolyte's flinch: the prompt is
`knight-block-common.txt` plus `knight-block-<view>.txt` (the quarter adds
`knight-block-follow.txt` and references `runic-block-front-2.png`), passed as
`--prompt "$(cat ...)"`, with the turnaround and `art/knight/runic-stand-<view>.png` (its
standing cells) as references. The generator turns the quarter view only a little.

```bash
python3 tools/slice_views.py data/sprites/knight block:4 art/knight/runic-block-front-2.png art/knight/runic-block-front-quarter-2.png --height 1000 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box
```

Its walk, attack (the mace over the shield, which stays up) and flinch are made the same way,
one sheet per view opening with a copy of the standing pose: `knight-<anim>-common.txt` plus
`knight-view-<view>.txt`, and for the side and back views `knight-follow.txt` with the front
sheet (`runic-<anim>-front-1.png`) as the third reference. The front-quarter can't take the
front sheet as a reference: the generator copies it and draws a front view. It is
`knight-view-front-quarter.txt` plus `knight-view-front-quarter-strict.txt` with only the
turnaround and its standing cell (`runic-<anim>-front-quarter-b-1.png`). The death
(`knight-death.txt`, front only, `runic-death-b-2.png`) kneels, topples onto its hands and
crashes down; frame 1 is 409 px tall, so `--pixel 3.27` makes it 125 px. The stacked
sheets are big: `--filter box` takes a minute or two each.

```bash
K=art/knight; for a in walk:20 attack:20 hurt:10; do n=${a%:*}; python3 tools/slice_views.py data/sprites/knight $a $K/runic-$n-front-1.png $K/runic-$n-front-quarter-b-1.png $K/runic-$n-side.png $K/runic-$n-back-quarter.png $K/runic-$n-back.png --height 1000 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box; done
python3 tools/slice_frames.py art/knight/runic-death-b-2.png data/sprites/knight --pixel 3.27 --anchor bottom --filter box death:8
```

Its shield charge (knight.lisp) is a strip of its own, `knight-charge`: the crouch, two running
frames and the crash, the knight crouched and the shield's bottom edge on the ground line in every
frame but the crash, which the prompt says before anything else (`knight-charge-common.txt`). Each
view adds its `knight-view-<view>.txt` and `knight-charge-views.txt`; the front-quarter adds
`knight-view-front-quarter-strict.txt` with only the turnaround and its standing cell; the side,
back-quarter and back add `knight-follow.txt` with `runic-charge-front-2.png` as the third
reference, and the back-quarter `knight-charge-back-quarter-strict.txt` too, since without it the
knight looked back over its shoulder at the viewer. Its cells are 117 px tall:

```bash
K=art/knight; python3 tools/slice_views.py data/sprites/knight charge:20 $K/runic-charge-front-2.png $K/runic-charge-front-quarter-1.png $K/runic-charge-side.png $K/runic-charge-back-quarter-1.png $K/runic-charge-back.png --height 1000 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box
tools/restyle.py --house data/sprites/knight/charge.png
```

The Black Knight's phase two (`:cast-shield`, knight.lisp) has a look of its own: the same knight
with no shield and the mace on a longer haft in both hands, `art/knight-bare/turnaround-2.png`
(`art/prompts/knight-bare-turnaround.txt`, the knight's turnaround as the design and the anchor as the
style), and every strip drawn again from it with `tools/gen_monster_views.sh knight-bare <anim> ...`
(`knight-bare-*` prompts; the charge a bull rush, horns first). Its back-quarter sheets turned the head
to look back at the viewer until `knight-bare-view-back-quarter-strict.txt` was added (the walk's,
attack's and flinch's were made by hand with it, as the charge's with `knight-bare-charge-back-quarter-strict.txt`).
The death (`knight-bare-death.txt`, `death-1.png`) and the shield thrown down, seen from above
(`knight-shield-fallen.txt`, `shield-fallen-1.png`, laid flat on the floor by `drop-shield`), are one
picture each. `apply-knight-look` swaps the turnaround, atlas and strips (`*knight-looks*`,
`sync-boss-look` every tick, so a load or reset puts the right one on; `preload-bare-knight`):

```bash
D=data/sprites/knight-bare; K=art/knight-bare; V="front front-quarter side back-quarter back"
python3 tools/slice_turnaround.py $K/turnaround-2.png $D/turnaround --height 125 --filter box
for a in walk:20 attack:20 hurt:10 charge:20; do python3 tools/slice_views.py $D $a $(for v in $V; do echo $K/${a%:*}-$v.png; done) --height 1000 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box; done
python3 tools/slice_frames.py $K/death-1.png $D --pixel 3.41 --anchor bottom --filter box death:8
python3 tools/slice_frames.py $K/shield-fallen-1.png $D --pixel 11 --filter box shield:1
for s in turnaround walk attack hurt charge death shield; do tools/restyle.py --house $D/$s.png; done
```

The necromancer (gaunt, bald, a long white beard, ragged robes in black and moss green, a
staff topped with a horned skull, green-glowing eyes) is `art/necromancer/turnaround-3.png`
(`art/prompts/necromancer-turnaround.txt`, the imp's, acolyte's, knight's and harpy's sheets
as style references), sliced at `--height 128` for its 2 m, staff included. The skeleton it
raises (yellowed bone, a leather kilt and bracer, a notched rusty sword) is
`art/skeleton/turnaround-1.png` (`skeleton-turnaround.txt`), at `--height 115` for its 1.8 m.
Both slice with `--filter box`, and neither needed mirroring. Their animations are made the
knight's way, and `tools/gen_monster_views.sh` makes one animation's views in a row (run it in
the background, front and front-quarter first, then the rest with the chosen front sheet after
`--`): `<who>-<anim>-common.txt` plus `<who>-view-<view>.txt`, `<who>-follow.txt` and
`<who>-view-front-quarter-strict.txt`, with `art/<who>/stand-<view>.png` cut from the
turnaround. The necromancer has a walk, a cast (staff raised, the free hand flaring green: the
raise and the grave circle), a thrust (the staff's skull swung forward: the grave skull) and a
flinch; the skeleton a walk, an attack (an overhead chop) and a flinch. The deaths are front
only, 2 × 4: the necromancer falls face down beside its staff, the skeleton collapses into the
pile of bones that is its corpse (and, played backwards, its rising).

```bash
tools/gen_monster_views.sh necromancer walk art/necromancer/turnaround-3.png front front-quarter
tools/gen_monster_views.sh necromancer walk art/necromancer/turnaround-3.png side back-quarter back -- art/necromancer/walk-front.png
V="front front-quarter side back-quarter back"
for a in walk:20 cast:20 thrust:20 hurt:10; do python3 tools/slice_views.py data/sprites/necromancer $a $(for v in $V; do echo art/necromancer/${a%:*}-$v.png; done) --height 1024 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box; done
for a in walk:20 attack:20 hurt:10; do python3 tools/slice_views.py data/sprites/skeleton $a $(for v in $V; do echo art/skeleton/${a%:*}-$v.png; done) --height 920 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box; done
python3 tools/slice_frames.py art/necromancer/death.png data/sprites/necromancer --pixel 3.72 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/skeleton/death.png data/sprites/skeleton --pixel 3.94 --anchor bottom --filter box death:8
```

The ogre (hunched, grey-green hide, tusks, iron bands and hide wrappings, a two-handed stone
maul) is `art/ogre/turnaround-2.png` (`art/prompts/ogre-turnaround.txt`, the imp's, acolyte's,
knight's and harpy's sheets as style references), sliced at `--height 173` for its 2.7 m.
Its walk, slam (wind-up overhead, swing, the maul in the floor, recover), leap (crouch, in the
air with the maul raised, landed with it driven down) and flinch are made the necromancer's
way with `tools/gen_monster_views.sh ogre <anim> ...`; the walk front, `walk-front.png`, is
`walk-front-c-1.png` with `walk-front-c-2.png`'s third cell. The death (`ogre-death.txt`)
falls face down beside the maul, and the dust (`ogre-dust.txt`) is a burst of grit standing
on the floor.

Generated frames don't keep to their cells: its maul crossed the cyan lines in many sheets,
cut off in its own frame and showing as a stray piece in the next. `tools/respace_cells.py`
fixes that, rewriting a sheet with wider cells and every piece back in its frame, each frame
keeping its centre, so run it on a new sheet before slicing, and compare the frames with what
was drawn. The ogre's walk, slam, leap and flinch sheets have been through it. Two pieces were
drawn by hand on top: the flinch's front and side jolt frames had the maul's head cut flat
against the line by the generator, with nothing across it to bring back, so its left end is
rebuilt from its own right end; and the leap's side and back got the crouch's maul back from a
half-size copy, its full-size pieces having been painted out in an earlier fix. The leap's
back-quarter, whose landing had its toes to the viewer, was drawn again with
`ogre-leap-back-quarter-feet.txt` added to the prompt (the other try is in the art attic,
see "Where art lives"). In the back view the slam's impact and the leap's landing were front poses
with a back: hands, haft and toes on the viewer's side. Each was drawn again with
`ogre-view-back-strict.txt` added to the prompt (the arms reach forward out of sight, the stone
head shows between the heels), and only that frame of `slam-back-fix-1.png` and
`leap-back-fix-1.png` was spliced into `slam-back.png` and `leap-back.png`, scaled by the standing
copies and stood on the old frame's ground line, so the other frames stayed as they were.

```bash
python3 tools/slice_turnaround.py art/ogre/turnaround-2.png data/sprites/ogre/turnaround --height 173 --filter box
V="front front-quarter side back-quarter back"
for a in walk:20 slam:20 leap:15 hurt:10; do python3 tools/slice_views.py data/sprites/ogre $a $(for v in $V; do echo art/ogre/${a%:*}-$v.png; done) --height 1384 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box; done
python3 tools/slice_frames.py art/ogre/death.png data/sprites/ogre --pixel 2.6 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/ogre/dust.png data/sprites/ogre --pixel 4.3 --anchor bottom --filter box dust:6
```

Its template's `:cell`s are the strips' cell heights, over the turnaround's `:px`, 173.

The Ogre Warlord's boulders (warlord.lisp) are one generated sheet, `art/boulder/sheet-2.png`
(`art/prompts/boulder.txt` and `style-common.txt`; the anchor and the ogre's dust as references): a
slab tumbling, then smashing in a cloud of dust, sliced twice since only the burst stands on the floor:

```bash
P=art/prompts; tools/gen_image.py art/boulder/sheet.png --prompt "$(cat $P/boulder.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/ogre/dust.png --size 1536x1024 -n 2
D=data/sprites/boulder; python3 tools/slice_frames.py art/boulder/sheet-2.png $D --pixel 5 --filter box flight:4 skip:4 && rm $D/skip.*
python3 tools/slice_frames.py art/boulder/sheet-2.png $D --pixel 5 --filter box --anchor bottom skip:4 burst:4 && rm $D/skip.*
tools/restyle.py --house $D/flight.png $D/burst.png
```

The gale wraith (a hood with no face, two pale violet eyes, long wind-swept strips of storm grey,
slate and dusty violet rag with nothing behind them, bandaged arms, no legs) is
`art/wraith/turnaround-1.png` (`art/prompts/wraith-turnaround.txt`, the imp's, acolyte's, knight's
and necromancer's sheets as style references), sliced at `--height 115` for its 1.8 m, rag tips
included. Its back-quarter faces right, so the turnaround takes `--mirror back-quarter`, and
`art/wraith/stand-back-quarter.png`, cut from it, is mirrored so that view's sheets need none.
It has a cast (gather, both arms raised with lightning on the hands, the frame the tornado's cast
holds, release, recover) and a flinch, made with `tools/gen_monster_views.sh wraith <anim> ...`,
and a front-only death (`wraith-death.txt`) that settles into an empty heap of rags. It has no walk.
The sign under its tornado's cast is drawn: `tools/draw_gale_sign.py data/sprites/gale`. So is the
boss's summoning sigil (embers: a double ring, an inverted triangle, flame tongues):
`tools/draw_summon_sigil.py data/sprites/summon`, and with `--look grave` the Archnecromancer's green one
(`summon-look`, which gives a boss its sigil, its lamp and its flame).

```bash
python3 tools/slice_turnaround.py art/wraith/turnaround-1.png data/sprites/wraith/turnaround --height 115 --filter box --mirror back-quarter
V="front front-quarter side back-quarter back"
for a in cast:20 hurt:10; do python3 tools/slice_views.py data/sprites/wraith $a $(for v in $V; do echo art/wraith/${a%:*}-$v.png; done) --height 920 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box --violet; done
python3 tools/slice_frames.py art/wraith/death.png data/sprites/wraith --pixel 3.82 --anchor bottom --filter box --violet death:8
```

Its strips need `--violet`: without it the slicer takes blue above green for a blend with the
magenta background, so it keys out the violet rags, eyes and lightning and greys what's left.

The riftwalker (a lean knife fighter in a low crouch, a close charcoal hood over a featureless
mask of polished brass, wrappings of charcoal and deep indigo cracked with pale silver-blue light,
a curved dagger in the right hand, a shard of light over the left palm) is
`art/riftwalker/turnaround-2.png` (`art/prompts/riftwalker-turnaround.txt`, the imp's, acolyte's,
knight's, necromancer's and wraith's sheets as style references), sliced at `--height 115` for its
1.8 m. No view needed mirroring. Its walk, stab (wind-up, lunge, strike, recover), cast (the rift
gathered in the left hand, held up as a jagged diamond, flung, recover: every rift and the call)
and flinch are made with `tools/gen_monster_views.sh riftwalker <anim> ...`, and its front-only
death (`riftwalker-death.txt`) cracks the mask and folds it face down beside the dagger. Its
strips take `--violet` too, which keeps the indigo and the blue cracks the plain keying greys.

```bash
python3 tools/slice_turnaround.py art/riftwalker/turnaround-2.png data/sprites/riftwalker/turnaround --height 115 --filter box
V="front front-quarter side back-quarter back"
for a in walk:20 stab:20 cast:20 hurt:10; do python3 tools/slice_views.py data/sprites/riftwalker $a $(for v in $V; do echo art/riftwalker/${a%:*}-$v.png; done) --height 920 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box --violet; done
python3 tools/slice_frames.py art/riftwalker/death.png data/sprites/riftwalker --pixel 3.54 --anchor bottom --filter box --violet death:8
```

Its rifts are one generated sheet, `art/spells/rift-orb.png` (`art/prompts/rift-orb.txt`, the bolt
sheet as reference: a void diamond rimmed in cold light, then its burst into shards), whose blue
flight is recoloured into the three rifts; the flash where something steps through is
`art/spells/rift-flash.png` (`rift-flash.txt`, a crack as tall as a body tearing open and
snapping shut). Both take `--cold`, which keeps the blues the usual keying takes for magenta
spill. The orb sheet's bottom cyan line runs under its last row, where no separator bounds the
cells, so the burst's last two frames keep a strip of it: the last command clears it.

```bash
python3 tools/slice_frames.py art/spells/rift-orb.png data/sprites/rift --pixel 10 --cold flight:5 burst:7
for r in pull:285 swap:45 push:188; do tools/recolor_hue.py data/sprites/rift/flight data/sprites/rift/${r%:*} --from 230 --reach 50 --hue ${r#*:}; done; rm data/sprites/rift/flight.*
python3 tools/slice_frames.py art/spells/rift-flash.png data/sprites/rift --pixel 6 --cold flash:6
python3 -c "from PIL import Image; p='data/sprites/rift/burst.png'; im=Image.open(p).convert('RGBA'); im.putdata([(0,0,0,0) if a and r<90 and g>170 and b>170 and abs(g-b)<50 else (r,g,b,a) for r,g,b,a in im.getdata()]); im.save(p)"
```

The rime hag (a stooped crone in shaggy grey fur stiff with hoarfrost, a mantle of icicles, blue-white
skin, a staff of black ice with a frozen lantern in her left hand) is `art/hag/turnaround-1.png`
(`art/prompts/hag-turnaround.txt`, the imp's, acolyte's, necromancer's and wraith's sheets and
`art/style/anchor.png` as style references), sliced at `--height 109` for her 1.7 m, staff included.
No view needed mirroring. Her walk (a hobble on the staff), cast (the staff swung forward, a shard at
its lantern: the shard), nova (the gather, hunched with rime crawling up her: what
the tell holds, deeper, the burst, recover) and flinch are made with `EXTRA_REFS=art/style/anchor.png
tools/gen_monster_views.sh hag <anim> ...` (`EXTRA_REFS` attaches images after the others), from her
standing cells (`tools/cut_stands.py art/hag/turnaround-1.png art/hag`); the death (`hag-death.txt`,
front only) cracks the icicle mantle and sinks her into a heap of frosted fur, the staff across the
floor: the corpse. Every strip takes `--cold`, which keeps her icicles and skin blue: the usual
keying's despill turned them grey. A few back-quarter frames have the staff in the other hand.

```bash
python3 tools/slice_turnaround.py art/hag/turnaround-1.png data/sprites/hag/turnaround --height 109 --filter box
V="front front-quarter side back-quarter back"
for a in walk:20 cast:20 nova:20 hurt:10; do python3 tools/slice_views.py data/sprites/hag $a $(for v in $V; do echo art/hag/${a%:*}-$v.png; done) --height 872 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box --cold; done
python3 tools/slice_frames.py art/hag/death.png data/sprites/hag --pixel 4.32 --anchor bottom --filter box --cold death:8
for s in turnaround walk cast nova hurt death; do tools/restyle.py --house data/sprites/hag/$s.png; done
```

The Winter Crone's icicles are a mesh made in code (see "The rime hag"); their sprite, never drawn, is
only the atlas a creature needs: the whole cluster from one generated 2 × 2 sheet
(`art/prompts/icicles.txt` and `style-common.txt`, the hag's turnaround and the anchor as references),
sliced so it is 116 px tall:

```bash
P=art/prompts; tools/gen_image.py art/icicles/sheet.png --prompt "$(cat $P/style-common.txt $P/icicles.txt)" --ref art/hag/turnaround-1.png --ref art/style/anchor.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/icicles/sheet-2.png data/sprites/icicles --pixel 2.96 --anchor bottom --filter box --cold erupt:2 turnaround:1 cracked:1 && rm data/sprites/icicles/{erupt,cracked}.*
tools/restyle.py --house data/sprites/icicles/turnaround.png
```

The Archnecromancer's bone bar (its bone prison, necromancer.lisp) is one generated 2 × 4 sheet
(`art/prompts/bone-bar.txt` and `style-common.txt`; the anchor, the skeleton's turnaround and the bone spikes
as references): the whole bar, then its crumbling to a heap. The first cell is its turnaround and the whole
row its death, which played backwards (`rising`) assembles it out of the floor:

```bash
P=art/prompts; tools/gen_image.py art/bone-bar/sheet.png --prompt "$(cat $P/style-common.txt $P/bone-bar.txt)" --ref art/style/anchor.png --ref art/skeleton/turnaround-1.png --ref art/spells/bone-spikes-1.png --size 1536x1024 -n 2
D=data/sprites/bone-bar; python3 tools/slice_frames.py art/bone-bar/sheet-1.png $D --pixel 3.12 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/bone-bar/sheet-1.png $D --pixel 3.12 --anchor bottom --filter box turnaround:1 rest:7 && rm $D/rest.*
tools/restyle.py --house $D/turnaround.png $D/death.png
```

The arc votary (a gaunt storm-priest in a ragged robe of deep storm teal over black, copper wire
stitched down it in zig-zags, a riveted brass collar plate with a lightning sigil, eyes sewn shut and
blazing yellow-white, a crown of five iron lightning rods with arcs between their tips, a knot of
lightning between its clawed hands) is `art/votary/turnaround-teal-1.png`
(`art/prompts/votary-turnaround-teal.txt`: `art/style/anchor.png` and the acolyte's, riftwalker's,
necromancer's and imp's sheets as references, the acolyte's rendering asked for most closely), sliced
at `--height 128` for its 2 m, crown included; no view needed mirroring. Its first design, a beige
linen habit (`../hexmaw-art-attic/art/votary/linen/`), was the dungeon walls' own colour with no hard
outline, and read as a pilgrim: the prompts now say no brown cloth, a near-black outline round the
whole figure as the acolyte has, one saturated colour no other monster uses, and light only from the
lightning. Its walk (slow and measured), cast (four frames: the hands wide with an arc between them;
brought together on a blazing knot, the charge's held frame; thrust forward, the hold's frame, only a
stub of the beam drawn, since the game draws the beam; recover) and flinch are made with
`tools/gen_monster_views.sh votary <anim> ...` after `tools/cut_stands.py
art/votary/turnaround-teal-1.png art/votary`, and its front-only death (`votary-death.txt`) burns along
the wire, knocks off the crown and lays it face down beside it. Yellow lightning on magenta comes out
of the slicers salmon and the palette snaps that to pink, so every strip goes through
`tools/yellow_sparks.py` (bright, red-led pixels with too much blue for yellow made yellow; white
cores kept) before `restyle.py`:

```bash
python3 tools/slice_turnaround.py art/votary/turnaround-teal-1.png data/sprites/votary/turnaround --height 128 --filter box
V="front front-quarter side back-quarter back"
for a in walk:20 cast:20 hurt:10; do python3 tools/slice_views.py data/sprites/votary $a $(for v in $V; do echo art/votary/${a%:*}-$v.png; done) --height 1024 --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box --violet; done
python3 tools/slice_frames.py art/votary/death.png data/sprites/votary --pixel 4.1 --anchor bottom --filter box --violet death:8
for s in turnaround walk cast hurt death; do tools/yellow_sparks.py data/sprites/votary/$s.png; tools/restyle.py --house data/sprites/votary/$s.png; done
```

The bloodroot (a heart-bulb of knotted root and wet flesh, split by a thorn-ringed maw, ember-red
veins, roots splaying into the floor) is one view: near-symmetric, so its atlas has `:views
(:front)` (its template's `:sprites`) and it looks the same from every side. Its design is
`art/bloodroot/design-2.png` (`art/prompts/bloodroot-design.txt`, the anchor, the imp's and the
necromancer's turnarounds as references), and every sheet is drawn from it
(`art/bloodroot/gen-strips.sh`: `bloodroot-<sheet>.txt` plus `bloodroot-common.txt` and
`style-common.txt`, the design and the anchor as references). The idle sheet opens with a copy of
the bulb at rest, which is its turnaround frame; the attacks sheet opens with one too, sliced as a
throwaway `scale` animation. `--pixel` is that frame's height in the sheet over 90 (1.4 m at 64 px a
metre). The tufts standing on its roots (`art/prompts/bloodroot-tendrils.txt`, the snare sheet as a
third reference) are sliced at `--pixel 13`, the tallest about half a metre. The snare's roots take their own scale:

```bash
D=data/sprites/bloodroot
python3 tools/slice_frames.py art/bloodroot/idle-1.png $D --pixel 4.87 --anchor bottom --filter box turnaround:1 idle:4 hurt:2
python3 tools/slice_frames.py art/bloodroot/attacks-2.png $D --pixel 3.6 --anchor bottom --filter box scale:1 spit:4 bloom:4 && rm $D/scale.*
python3 tools/slice_frames.py art/bloodroot/death-1.png $D --pixel 5.07 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/bloodroot/snare-1.png $D --pixel 5.1 --anchor bottom --filter box snare:6
python3 tools/slice_frames.py art/bloodroot/snare-grip-2.png $D --pixel 5.9 --anchor bottom --filter box snare-grip:4
python3 tools/slice_frames.py art/bloodroot/tendrils-1.png $D --pixel 13 --anchor bottom --filter box tendrils:8
tools/restyle.py --house $D/{turnaround,idle,hurt,spit,bloom,death,snare,snare-grip,tendrils}.png
```

Its roots are a texture with see-through gaps, `data/textures/bloodroot.png` (`art/prompts/texture-bloodroot.txt`:
roots on magenta), which `make_texture.py --key` keys to alpha, the magenta under a root's edge filled
with a dark tone of it:

```bash
tools/make_texture.py art/textures/bloodroot-1.png data/textures/bloodroot --metres 2 --palette art/style/palette.txt --key
```

The status auras (magic.lisp) are 8-frame loops in `data/sprites/status/`, each a generated 2 × 4
sheet on magenta of small separate pieces over a body-sized area, the middle left open. Shock came
first (`art/prompts/status-shock.txt`, the bolt sheet and the torch's flame sheet as references);
it set the look, so fire (`status-burn.txt`, wisps of flame) and frost (`status-snow.txt`,
snowflakes) take its sheet as their first reference, with the bolt sheet for fire's colours and the
first frost try (`art/status/frost-1.png`, `-2`, rime round the body's outline, dropped) for
frost's. Ice and lightning are keyed with `--cold` to keep their blues:

```bash
tools/gen_image.py art/status/burn.png --prompt-file art/prompts/status-burn.txt --ref art/status/shock-2.png --ref art/spells/bolt.webp --size 1536x1024 -n 2
tools/gen_image.py art/status/regen.png --prompt-file art/prompts/status-regen.txt --ref art/status/shock-2.png --ref art/status/snow-2.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/status/regen-1.png data/sprites/status --pixel 5 --filter box regen:8
python3 tools/slice_frames.py art/status/burn-1.png data/sprites/status --pixel 5 --filter box burn:8
python3 tools/slice_frames.py art/status/snow-2.png data/sprites/status --pixel 5 --filter box --cold frost:8
python3 tools/slice_frames.py art/status/shock-2.png data/sprites/status --pixel 5 --filter box --cold shock:8
```

The bosses' ground circles (`boss-circle`, boss.lisp): the Rune Circle's and the Upheaval's signs are
drawn (`tools/draw_boss_circles.py`, 2.5 m at 64 px a metre), and the Rune Circle's iron blades are a
generated 2 × 4 sheet like the bone spikes (`art/prompts/iron-blades.txt` and `style-common.txt`; the
anchor, the knight's turnaround and the bone spikes as references), sliced without `--colors`, which
greyed the runes' cyan; the Upheaval's roots are the snare's strip played once, its dust the ogre's:

```bash
tools/draw_boss_circles.py data/sprites/circles
P=art/prompts; tools/gen_image.py art/circles/iron-blades.png --prompt "$(cat $P/style-common.txt $P/iron-blades.txt)" --ref art/style/anchor.png --ref art/knight/runic-turnaround-3.png --ref art/spells/bone-spikes-1.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/circles/iron-blades-1.png data/sprites/circles --pixel 3.5 --filter box --anchor bottom --cold blades:8
tools/restyle.py --house data/sprites/circles/rune.png data/sprites/circles/upheaval.png data/sprites/circles/blades.png
```

A boss's **roar** (its turn at half health, `src/turn.lisp`) is a front-only strip of three frames:
gathering, roaring, and a second roaring frame to shake between. Each is one generated row of four
cells, the first a copy of the standing front view to set the scale (`art/prompts/roar-common.txt`,
`roar-<who>.txt` and `style-common.txt`; the turnaround, `art/<who>/stand-front.png` and the anchor as
references; the Black Knight's from its bare look, the Mother Root's design standing for both). The
slicer scales each sheet so that cell is the turnaround's height (`--pixel` = its height ÷ that), drops
it, and keys as the monster's other strips are; the Hierophant's then goes through `yellow_sparks.py`. A
strip's `:cell` in its template (`(NIL "roar" :cell N)`) is the sliced cell height:

```bash
P=art/prompts; tools/gen_image.py art/ogre/roar.png --prompt "$(cat $P/roar-common.txt $P/roar-ogre.txt $P/style-common.txt)" --ref art/ogre/turnaround-2.png --ref art/ogre/stand-front.png --ref art/style/anchor.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/imp/roar-1.png data/sprites/imp --pixel 6.417 --anchor bottom --filter box scale:1 roar:3
python3 tools/slice_frames.py art/ogre/roar-2.png data/sprites/ogre --pixel 3.139 --anchor bottom --filter box scale:1 roar:3
python3 tools/slice_frames.py art/knight-bare/roar-1.png data/sprites/knight-bare --pixel 4.248 --anchor bottom --filter box scale:1 roar:3
python3 tools/slice_frames.py art/harpy/roar-2.png data/sprites/harpy --pixel 6.026 --anchor bottom --filter box scale:1 roar:3
python3 tools/slice_frames.py art/acolyte/roar-1.png data/sprites/acolyte --pixel 5.087 --anchor bottom --filter box scale:1 roar:3
python3 tools/slice_frames.py art/necromancer/roar-2.png data/sprites/necromancer --pixel 5.844 --anchor bottom --filter box scale:1 roar:3
python3 tools/slice_frames.py art/wraith/roar-1.png data/sprites/wraith --pixel 6.217 --anchor bottom --filter box --violet scale:1 roar:3
python3 tools/slice_frames.py art/riftwalker/roar-1.png data/sprites/riftwalker --pixel 4.591 --anchor bottom --filter box --violet scale:1 roar:3
python3 tools/slice_frames.py art/hag/roar-2.png data/sprites/hag --pixel 5.266 --anchor bottom --filter box --cold scale:1 roar:3
python3 tools/slice_frames.py art/votary/roar-1.png data/sprites/votary --pixel 6.148 --anchor bottom --filter box --violet scale:1 roar:3
python3 tools/slice_frames.py art/bloodroot/roar-1.png data/sprites/bloodroot --pixel 5.144 --anchor bottom --filter box scale:1 roar:3
rm data/sprites/*/scale.*; tools/yellow_sparks.py data/sprites/votary/roar.png
for k in imp ogre knight-bare harpy acolyte necromancer wraith riftwalker hag votary bloodroot; do tools/restyle.py --house data/sprites/$k/roar.png; done
```

The imp's two roaring frames drew its tail standing straight up behind its head, which read as an antenna
over the Imp Overlord; after slicing, this clears it and gives the head's top its outline back:

```bash
python3 -c "
from PIL import Image
p='data/sprites/imp/roar.png'; im=Image.open(p).convert('RGBA'); a=im.load(); lum=lambda c: c[0]*0.3+c[1]*0.59+c[2]*0.11
for c,boxes,band in ((1,((0,10,29,38),(10,27,29,35)),(29,35)),(2,((0,10,26,36),(10,26,26,35)),(26,35))):
  for y0,y1,x0,x1 in boxes:
    for y in range(y0,y1):
      for x in range(x0,x1): a[c*63+x,y]=(0,0,0,0)
  tops=[(x,next(y for y in range(115) if a[c*63+x,y][3]>127)) for x in range(*band)]
  edge=min((a[c*63+x,y] for x,y in tops),key=lum)
  for x,y in tops:
    if lum(a[c*63+x,y])>lum(edge)+20: a[c*63+x,y]=edge
im.save(p)"
```

A monster's death is one 8-frame strip, front view only, cut from a 2 × 4 generated sheet
whose last frame is the corpse. `--pixel` is chosen so the standing imp in frame 1 is as
tall as a turnaround cell (96 px), so the strip shares the walking sprite's scale. The
corpse's blood pool reaches below the ground line, so `--ground-like 8:7` puts frame 8 on
frame 7's ground instead of the pool's edge:

```bash
python3 tools/slice_frames.py art/imp/death.webp data/sprites/imp --pixel 3.64 --anchor bottom --ground-like 8:7 death:8
```

Hook a monster's strip up in its template's `:sprites` (monster.lisp) and an effect's with
`define-fx-animation` (fps, loop, height in metres), naming it in
a spell's `:projectile-animation` / `:impact-animation`.

The shard and health potion come from one generated sheet, `art/pickups/sheet-2.png`
(`art/prompts/pickups.txt`, the imp's turnaround as the reference), a row per kind and a 4-frame
glint across, at the monsters' 64 px per metre; its vial and crystal rows are out of use. The usual
keying takes blue for magenta spill and eats the crystals, so `--cold` keys only magenta and its
blends. The mana potion is the health potion's flask with its liquid recoloured, so the two share a
silhouette. The herbs are their own sheet, and the inventory's icons are drawn by a script:

```bash
tools/gen_image.py art/pickups/sheet.png --prompt-file art/prompts/pickups.txt --ref art/imp/turnaround.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/pickups/sheet-2.png data/sprites/pickups --pixel 6.5 --filter box --colors 32 --anchor bottom --cold vial:4 flask:4 shard:4 crystal:4 && rm data/sprites/pickups/{vial,crystal}.*
tools/recolor_hue.py data/sprites/pickups/flask data/sprites/pickups/mana-potion --hue 222 --below 13 --reach 60
tools/gen_image.py art/pickups/herbs.png --prompt-file art/prompts/healing-herbs.txt --ref art/imp/turnaround.png --ref art/pickups/sheet-2.png --size 1536x1024 -n 3
python3 tools/slice_frames.py art/pickups/herbs-3.png data/sprites/pickups --pixel 12 --filter box --colors 32 --anchor bottom herbs:4
tools/draw_item_icons.py data/sprites/icons/items
tools/gen_image.py art/pickups/dust.png --prompt-file art/prompts/pickup-dust.txt --ref art/imp/turnaround.png --ref art/pickups/sheet-2.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/pickups/dust-2.png data/sprites/pickups --pixel 14 --filter box --anchor bottom --violet dust:4
```

The wildfire flask (`src/flask.lisp`) is one generated sheet, `art/wildfire/flask-2.png`
(`art/prompts/wildfire-flask.txt` with `style-common.txt`; the potions' sheet and the style anchor as
references): a squat clay flask, its cracks and wick burning green, standing (its pickup, the wick
flickering) in the first row and tumbling (its flight) in the second, sliced twice since only the
pickup stands on its feet. Its burst is `art/wildfire/burst-2.png` (`wildfire-burst.txt`, the bolt
sheet and the anchor), the burning ground's pitch `art/textures/wildfire-2.png`
(`texture-wildfire.txt`, on magenta, keyed), and its flames are the torch's flame turned green (the
spell-secondary branch's `data/sprites/fire/flame`, `git show ab8f5b3:data/sprites/fire/flame.png`).
The splash where water puts a flask out is `art/wildfire/splash-2.png` (`wildfire-splash.txt`, the
bolt sheet, the water texture and the anchor): the generator drew a band of water along every cell's
foot, which the second command cuts away at the waterline (row 437 of each cell), so the real water
shows under the splash; its eighth frame, ripples only, is left empty by that. The Scroll of Tornado's pickup is drawn by `tools/draw_loot.py` (`loot-scroll`), and both items'
icons by `tools/draw_item_icons.py` (frames 5 and 6):

```bash
P=art/prompts; tools/gen_image.py art/wildfire/flask.png --prompt "$(cat $P/wildfire-flask.txt $P/style-common.txt)" --ref art/pickups/sheet-2.png --ref art/style/anchor.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/wildfire/flask-2.png data/sprites/pickups --pixel 11 --filter box --anchor bottom wildfire-flask:4 wf-skip:4 && rm data/sprites/pickups/wf-skip.*
python3 tools/slice_frames.py art/wildfire/flask-2.png /tmp/wf --pixel 11 --filter box wf-skip:4 flight:4 && mv /tmp/wf/flight.* data/sprites/wildfire/
P=art/prompts; tools/gen_image.py art/wildfire/burst.png --prompt "$(cat $P/wildfire-burst.txt $P/style-common.txt)" --ref art/spells/bolt.webp --ref art/style/anchor.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/wildfire/burst-2.png data/sprites/wildfire --pixel 6 --filter box burst:8
tools/gen_image.py art/textures/wildfire.png --prompt-file art/prompts/texture-wildfire.txt --ref art/style/anchor.png --size 1024x1024 -n 2
tools/make_texture.py art/textures/wildfire-2.png data/textures/wildfire --metres 2 --palette art/style/palette.txt --key
tools/recolor_hue.py <torch flame strip> data/sprites/wildfire/tongue --from 30 --reach 60 --hue 105 --spread 0.5
P=art/prompts; tools/gen_image.py art/wildfire/splash.png --prompt "$(cat $P/wildfire-splash.txt $P/style-common.txt)" --ref art/spells/bolt.webp --ref art/textures/water-1.png --ref art/style/anchor.png --size 1536x1024 -n 2
python3 -c "from PIL import Image; import numpy as np; a=np.array(Image.open('art/wildfire/splash-2.png').convert('RGB')); [a.__setitem__((slice(y+437,y+505),slice(x,x+376)),(255,0,255)) for y in (4,516) for x in (5,388,772,1156)]; Image.fromarray(a).save('/tmp/splash-cut.png')"
python3 tools/slice_frames.py /tmp/splash-cut.png data/sprites/wildfire --pixel 5 --filter box splash:7
tools/restyle.py --house data/sprites/wildfire/splash.png
tools/restyle.py --house data/sprites/pickups/wildfire-flask.png data/sprites/wildfire/flight.png data/sprites/wildfire/burst.png data/sprites/wildfire/tongue.png
```

The props (src/props.lisp) are two generated sheets: the dungeon's, `art/props/sheet-1.png` (`art/prompts/props.txt`
and `style-common.txt`; the anchor and the imp's turnaround as references), twelve props in a 4 × 3
grid, sliced at full size and assembled by `tools/assemble_props.py` into one strip: each prop
cropped and scaled to its height at 64 px a metre (NAME=HEIGHT, as `*prop-kinds*` has it), the
brazier given the torch's flame (`art/torch/strips/flame`, scaled to the same density) as eight
frames, the clay pots muted (the generator's terracotta glowed), all in cells of one size standing
on their bottom, with an index naming each prop's frames; and the caves', `art/props/cave-1.png`
(`art/prompts/cave-props.txt`, the cave rock as a third reference: stalagmites, a boulder, stones,
mushrooms, glowing mushrooms and crystals, roots), sliced with `--violet` for the crystals and
assembled after the first (the strip's old frames stay as they were); and what hangs from a cave's
roof, `art/props/cave-hanging-1.png` (`art/prompts/cave-hanging.txt`: stalactites, a drip of rock,
trailing roots, drawn root up and stored upside down, `--flip`); and the ice caves' two, `art/props/ice-1.png`
(`art/prompts/ice-props.txt`, the cave props and the ice-rock as references: shards, chunks, a frozen skull and
ribs, glowing ice crystals big and small, frosted stones, a lost helmet and shield) and `art/props/ice-hanging-1.png`
(`art/prompts/ice-hanging.txt`: an icicle, a cluster, a frozen drip, a fringe), both `--cold`; and the cressets' bowls, `art/props/cressets-1.png`
(`art/prompts/cressets.txt`, the anchor and the props' sheet as references: spiked, pierced and twisted-bar bowls
seen from a little below, coals and no flame), sliced once and recoloured for the green and blue fires (the coals only,
`--min-saturation` leaving the iron's rust), each given the torch's flame in its colour, 1.45 times the brazier's
(`--flame-on NAME:STRIP*SCALE`), laid behind the bowl (`--flame-behind`, sunk half as deep) so it rises from inside
its rim rather than over it:

```bash
P=art/prompts; tools/gen_image.py art/props/sheet.png --prompt "$(cat $P/props.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/imp/turnaround.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/props/sheet-1.png /tmp/props --pixel 1 --filter box --anchor bottom all:12
python3 tools/slice_frames.py art/props/cave-1.png /tmp/props --pixel 1 --filter box --violet --anchor bottom cave:8
python3 tools/slice_frames.py art/props/cave-hanging-1.png /tmp/props --pixel 1 --filter box --anchor bottom hang:4
python3 tools/slice_frames.py art/props/ice-1.png /tmp/props --pixel 1 --filter box --cold --anchor bottom ice:8
python3 tools/slice_frames.py art/props/ice-hanging-1.png /tmp/props --pixel 1 --filter box --cold --anchor bottom icehang:4
python3 tools/slice_frames.py art/props/cressets-1.png /tmp/props --pixel 1 --filter box --anchor bottom cres:3
for c in green:105 blue:205; do tools/recolor_hue.py /tmp/props/cres /tmp/props/cres-${c%:*} --from 15 --reach 45 --hue ${c#*:} --spread 0.5 --min-saturation 0.55; tools/recolor_hue.py art/torch/strips/flame /tmp/props/flame-${c%:*} --from 30 --reach 60 --hue ${c#*:} --spread 0.5; done
F=; for c in fire green blue; do for d in 1 2 3; do F="$F --flame-on cresset-$d-$c$([ $c = fire ] || echo :/tmp/props/flame-$c)*1.45 --flame-behind cresset-$d-$c"; done; done
tools/assemble_props.py /tmp/props/all,/tmp/props/cave,/tmp/props/hang,/tmp/props/ice,/tmp/props/icehang,/tmp/props/cres,/tmp/props/cres-green,/tmp/props/cres-blue data/sprites/props/props urn=0.75 amphora=1.15 crate=0.85 barrel=0.95 bones=0.35 skulls=0.6 candles=0.5 brazier=0.85 rubble=0.5 stump=1.15 sacks=0.65 tree=1.9 stalagmite=1.6 stalagmites=0.9 boulder=0.8 stones=0.45 mushrooms=0.5 glowcaps=0.6 crystals=0.9 roots=0.8 stalactite=1.4 stalactites=0.9 drip=0.5 hanging-roots=0.8 ice-shards=0.3 ice-chunks=0.55 frozen-skull=0.45 frozen-ribs=0.5 ice-crystals=1.0 frost-crystals=0.5 frosted-stones=0.45 frozen-helm=0.5 icicle=1.2 icicles=0.8 ice-drip=0.45 icicle-fringe=0.6 cresset-1-fire=1.0 cresset-2-fire=1.0 cresset-3-fire=1.0 cresset-1-green=1.0 cresset-2-green=1.0 cresset-3-green=1.0 cresset-1-blue=1.0 cresset-2-blue=1.0 cresset-3-blue=1.0 --flip stalactite --flip stalactites --flip drip --flip hanging-roots --flip icicle --flip icicles --flip ice-drip --flip icicle-fringe --flame art/torch/strips/flame --flame-scale 2.3 --flame-on brazier $F --mute urn=0.6,0.75 --mute amphora=0.6,0.75
tools/restyle.py --house data/sprites/props/props.png
```

**Adding to a strip** (`tools/append_strip.py`): making the props' strip again from its sheets shifts old frames by a
pixel, so new props and decals are assembled on their own, restyled once and appended, the old frames untouched. The
props' strip is laid out in rows of 64 cells (the index's `:columns` and `:rows`, which the prop pool's shader reads):
in one row it was 16328 px of the 16384 a graphics card takes. `assemble_props.py` and `animate_fire.py` write one row,
so run `append_strip.py ... --columns 64` after them.

**The bosses' lairs' dressing** (`art/lair/`) says whose room it is: things on the floor that are never solid, so never in
a fight's way, pieces on the walls and a hanging, one lair at a time. The Rift Lord's (`arena`): those his rifts put down
inside the stone (`knight-in-wall`, `arm-in-wall`, `face-in-wall`, `knight-in-floor`, `arm-in-floor`, `boots`), his brass
masks (`brass-masks`, `mask-heap`), and over the far end the old cult's emblem, which every lair is to have: the crown of fangs in the
black sun (`relief-black-sun`, below), its wall lit by torches on the backs of the far pillars, square on to it. One sheet
(`art/prompts/lair-rift.txt`; the anchor, his turnaround and the wall stone as references), four pieces for walls and
four for floors; `tools/tint_chips.py` gives the broken stone round the wall pieces the colour of the stone they are set
in (the knight and the face on the pillars, the arm on the walls), so put them on those:

```bash
P=art/prompts; L=/tmp/lair; mkdir -p $L/props $L/decals; tools/gen_image.py art/lair/rift.png --prompt "$(cat $P/lair-rift.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/riftwalker/turnaround-2.png --ref art/textures/wall-stone-2.png --size 1536x1024 -n 2
tools/tint_chips.py art/lair/rift-2.png $L/rift-tinted.png
python3 tools/slice_frames.py $L/rift-tinted.png $L --pixel 1 --filter box --anchor bottom rift:8
tools/assemble_props.py $L/rift $L/decals/new knight-in-wall=1.35 arm-in-wall=1.0 face-in-wall=0.8 brass-masks=1.05 - - - -
tools/assemble_props.py $L/rift $L/props/new - - - - knight-in-floor=0.85 arm-in-floor=0.65 mask-heap=0.5 boots=0.65
tools/restyle.py --house $L/props/new.png $L/decals/new.png
tools/append_strip.py data/sprites/props/props $L/props/new && tools/append_strip.py data/sprites/decals/decals $L/decals/new
tools/gen_image.py art/tapestry/tall-rift.png --prompt "$(cat $P/tapestry-tall-common.txt $P/tapestry-tall-rift.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/banner/deepwardens-1.png --ref art/riftwalker/turnaround-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/tapestry/tall-rift-2.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom --violet tapestry-tall-rift:1
tools/fade_cloth.py --saturation 110 --value 82 --blue 0.5 --mud 0.4 --bright 105 data/sprites/banner/tapestry-tall-rift.png && tools/restyle.py --house data/sprites/banner/tapestry-tall-rift.png
```

The pit's (`arena-pit`, the Ogre Warlord's and Imp Overlord's den): what they ate, smashed and clawed, never the
brutes themselves. On the walls `carcass`, `trophies`, `crater` (tinted for the walls) and `claw-marks` (for the pillars), on
the floor `gnawed-bones`, `crushed-armour`, `skull-pole` and `hide-bed`, muted, since floor props are lit whatever the
light's angle and pale straw by a torch glowed orange. The same way, with `art/lair/rift-2.png` as the third reference:

```bash
P=art/prompts; L=/tmp/pit; mkdir -p $L/props $L/decals; tools/gen_image.py art/lair/pit.png --prompt "$(cat $P/lair-pit.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/wall-stone-2.png --ref art/lair/rift-2.png --size 1536x1024 -n 2
tools/tint_chips.py art/lair/pit-1.png $L/pit-tinted.png
python3 tools/slice_frames.py $L/pit-tinted.png $L --pixel 1 --filter box --anchor bottom pit:8
tools/assemble_props.py $L/pit $L/decals/new carcass=1.48 trophies=1.35 crater=1.35 claw-marks=1.3 - - - -
tools/assemble_props.py $L/pit $L/props/new - - - - gnawed-bones=0.75 crushed-armour=0.5 skull-pole=1.75 hide-bed=0.75 --mute gnawed-bones=0.7,0.78 --mute skull-pole=0.75,0.75 --mute hide-bed=0.6,0.65
```

The Black Knight's (`arena-lists`, the Deepwardens' last guard post, whose champion turned to serve what he was set to
contain, as their chained king refused to): on the walls `watch-tally` (neat fives that turn into crowns of fangs) and
`broken-crown` (the chained king's, tinted for the pillars), `hung-keys`, `broken-chain`, `beaten-shield` and `hung-helms`;
on the floor `grave-marker`s, `broken-lantern`, `open-lock`, `folded-cloak` (his old helm and cloak) and one vigil `lantern`
still burning, which goes out as he casts off his shield (`set-prop-lit`, props.lisp, from `apply-knight-look`, so a load puts
it out too; its picture put out, `lantern-out`, is `tools/put_out.py`'s). A slashed banner was too obvious, and Wardens dead on their
knees looked strange (nothing would hold them up for years): both dropped. The shields, helms and graves come from an earlier
sheet, a tournament ground's, the rest from `lair-post.txt` (the anchor, a Warden, their lantern, their altar and the pillar
stone as references). `tint_chips.py` also lifts the tally's scratches off the tablet they were drawn on (`MARKS`):

```bash
P=art/prompts; L=/tmp/post; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/lists.png --prompt "$(cat $P/lair-lists.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/pillar-stone-1.png --ref art/lair/pit-1.png --size 1536x1024 -n 2
tools/gen_image.py art/lair/post.png --prompt "$(cat $P/lair-post.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/guard/deepwardens-ref.png --ref art/pantheon/idol-chained-king-1.png --ref art/pantheon/altar-chained-king-2.png --ref art/textures/pillar-stone-1.png --size 1536x1024 -n 2
tools/tint_chips.py art/lair/post-2.png $L/post-tinted.png
python3 tools/slice_frames.py art/lair/lists-2.png $L --pixel 1 --filter box --anchor bottom lists:8
python3 tools/slice_frames.py $L/post-tinted.png $L --pixel 1 --filter box --anchor bottom --cold post:8
tools/assemble_props.py $L/lists,$L/post $L/decals/new beaten-shield=1.15 - hung-helms=0.95 - - - - - watch-tally=1.15 hung-keys=0.7 broken-crown=1.35 broken-chain=1.0 - - - - --mute beaten-shield=0.65,0.75 --mute hung-helms=0.8,0.85
tools/assemble_props.py $L/lists,$L/post $L/props/new - - - - - grave-marker=1.25 - - - - - - - broken-lantern=0.7 open-lock=0.6 folded-cloak=1.0 --mute grave-marker=0.75,0.8 --mute broken-lantern=0.8,0.9 --mute folded-cloak=0.5,0.75
tools/put_out.py data/sprites/props/props lantern $L/props/out   # already on the palette: append it as it is
```

The High Acolyte's (`arena-pyre`, the red robes' burning hall: they stayed with the black sun when the penitents left with
their chains, `tall-schism`): on the walls `burnt-shadow` and `burnt-shadow-kneeling`, people burnt into the stone, on the
pillars `cold-censer` and `shackles`, on the floor `burnt-stake`, `ash-heap`, `grey-robes` (the penitents they caught) and
`firewood`, none in a groove or near the sun wheel. `tint_chips.py` makes the shadows one flat soot (`SOOT`): as generated they were brown with a
red fringe and hardly showed. The standing one is 2.2 m, so the decals' cells grew (`append_strip.py` grows them upward):

```bash
P=art/prompts; L=/tmp/pyre; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/pyre.png --prompt "$(cat $P/lair-pyre.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/acolyte/turnaround-2.png --ref art/textures/pillar-stone-1.png --ref art/lair/post-2.png --size 1536x1024 -n 2
tools/tint_chips.py art/lair/pyre-1.png $L/pyre-tinted.png
python3 tools/slice_frames.py $L/pyre-tinted.png $L --pixel 1 --filter box --anchor bottom pyre:8
tools/assemble_props.py $L/pyre $L/decals/new burnt-shadow=2.2 burnt-shadow-kneeling=1.45 cold-censer=1.5 shackles=0.95 - - - - --mute cold-censer=0.8,0.8
tools/assemble_props.py $L/pyre $L/props/new - - - - burnt-stake=1.95 ash-heap=0.5 grey-robes=0.6 firewood=0.8 --mute burnt-stake=0.5,0.62 --mute firewood=0.7,0.75 --mute ash-heap=0.6,0.8 --mute grey-robes=0.6,0.8
```

The Archnecromancer's (`arena-crypt`, whose keeper he was: he keeps it tidy and lets none of its dead rest): two rows of
graves down each side wall, `sealed-niche` and `shroud-niche` on the west, `broken-niche` (burst from inside) on the east, `name-plates` scraped bare,
on the floor `dead-shoes`, `open-coffin`, `grave-tools`, and by each bier `corpse-candles`, a lamp each (`:light`), which his turn's
gutter leaves burning, so they show the biers in the dark. No bones among it: a bone heap there is a corpse he can raise
or burst. A burst's green light still reads by a candle's: it is much brighter, with motes streaming in and a crimson ring. A
cell lays one decal, so the upper row of graves stands on the floor cells before the wall. The niches' stone is tinted to the
wall's, not what lies in them:

```bash
P=art/prompts; L=/tmp/crypt; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/crypt.png --prompt "$(cat $P/lair-crypt.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/wall-stone-2.png --ref art/decals/niches-2.png --ref art/props/sheet-1.png --ref art/lair/pyre-1.png --size 1536x1024 -n 2
tools/tint_chips.py art/lair/crypt-1.png $L/crypt-tinted.png
python3 tools/slice_frames.py $L/crypt-tinted.png $L --pixel 1 --filter box --anchor bottom crypt:8
tools/assemble_props.py $L/crypt $L/decals/new sealed-niche=0.76 shroud-niche=0.76 broken-niche=1.05 name-plates=0.95 - - - - --mute name-plates=0.7,0.75
tools/assemble_props.py $L/crypt $L/props/new - - - - corpse-candles=0.95 dead-shoes=0.35 open-coffin=1.95 grave-tools=1.25 --mute open-coffin=0.75,0.8 --mute grave-tools=0.7,0.8 --mute dead-shoes=0.7,0.85
```

The Harpy Queen's (`arena-nest`: `arena-aerie`'s plan over again, the Storm Wraith's, so change both floors together; the two
have nothing in common to dress one room for): on the galleries `nest-eggs`, `nest-hatched`, her `hoard` and
`feather-drift`s (a prop in a gallery cell stands on its box), below them `dropped-armour`, on the walls `perch`es and
`droppings` (`-narrow`), kept bright or they read as cobwebs. With no pillar to hang torches on before the black sun, it is lit from below by
torches low on the north blocks' backs (`torch 1.25`):

```bash
P=art/prompts; L=/tmp/nest; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/nest.png --prompt "$(cat $P/lair-nest.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/harpy/turnaround-2.png --ref art/textures/wall-stone-2.png --ref art/lair/pit-1.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/lair/nest-2.png $L --pixel 1 --filter box --anchor bottom nest:8
tools/assemble_props.py $L/nest $L/decals/new droppings=2.2 droppings-narrow=2.2 perch=1.1 - - - - - --mute droppings=0.55,0.9 --mute droppings-narrow=0.55,0.9 --mute perch=0.85,1.0
tools/assemble_props.py $L/nest $L/props/new - - - feather-drift=0.4 nest-eggs=1.5 nest-hatched=1.15 hoard=0.8 dropped-armour=0.7 --mute nest-eggs=0.75,0.8 --mute nest-hatched=0.75,0.75 --mute hoard=0.65,0.75 --mute dropped-armour=0.8,0.85 --mute feather-drift=0.8,0.8
```

The Storm Wraith's (`arena-aerie`, a shrine of the Bolt, one of the town's tame gods, whose priests called a storm down on the
black sun and were torn apart by it; the wraith is what is left of one): on the walls `prayer-strips` and `-torn`, still
streaming toward the emblem (the east wall has their `-left` copies, `assemble_props.py --mirror`: a decal is drawn as seen from the room, so
the same picture on two facing walls blows two ways) and one `lightning-burst`; on the galleries
`lightning-rods`, on the floor `storm-bell`, `empty-wrappings`, `empty-robe`. The burst is soot with a rim of pale stone
(`tint_chips.py`'s `ASHEN`), since thin black branches vanished among the wall's joints. The sheet's tree of a burn was dropped, and
the bolt on its bell is painted out (`PAINTED_OUT`): both said lightning too plainly:

```bash
P=art/prompts; L=/tmp/storm; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/storm.png --prompt "$(cat $P/lair-storm.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/wraith/turnaround-1.png --ref art/pantheon/banner-bolt-1.png --ref art/textures/wall-stone-2.png --ref art/lair/nest-2.png --size 1536x1024 -n 2
tools/tint_chips.py art/lair/storm-2.png $L/storm-tinted.png
python3 tools/slice_frames.py $L/storm-tinted.png $L --pixel 1 --filter box --violet --anchor bottom storm:8
tools/assemble_props.py $L/storm $L/decals/new prayer-strips=1.55 prayer-strips-torn=1.6 - lightning-burst=1.7 - - - - --mirror prayer-strips=prayer-strips-left --mirror prayer-strips-torn=prayer-strips-torn-left --mute prayer-strips=0.6,1.25 --mute prayer-strips-torn=0.6,1.25
tools/assemble_props.py $L/storm $L/props/new - - - - storm-bell=1.5 lightning-rods=1.95 empty-wrappings=0.95 empty-robe=0.5 --mute storm-bell=0.8,0.8 --mute lightning-rods=0.8,0.85 --mute empty-wrappings=0.6,0.85 --mute empty-robe=0.6,0.85
```

The Arc Hierophant's (`arena-shallows`, the hall of a blind order that gave the storm to the black sun, and sewed shut the
eyes of whoever joined): on the pillars `copper-wire`, down to the pools as his beam runs, on the walls `sewn-face` and
`sewn-face-old` (larger than life, one between each pair of torches) and the old damp `seep`s, on the floor `storm-jar`s that still hold
a little lightning (a lamp each, `:light`), `dead-jars`, `old-crowns` and `needle-stand`. No lightning bolts or burns, and the
sheet's stone chair was dropped:

```bash
P=art/prompts; L=/tmp/arc; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/arc.png --prompt "$(cat $P/lair-arc.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/votary/turnaround-teal-1.png --ref art/textures/pillar-stone-1.png --ref art/textures/wall-stone-2.png --ref art/lair/crypt-1.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/lair/arc-2.png $L --pixel 1 --filter box --anchor bottom arc:8
tools/assemble_props.py $L/arc $L/decals/new copper-wire=2.2 sewn-face=1.7 sewn-face-old=1.7 - - - - - --mute sewn-face=0.75,0.72 --mute sewn-face-old=0.75,0.72
tools/assemble_props.py $L/arc $L/props/new - - - storm-jar=1.1 dead-jars=1.15 old-crowns=0.85 needle-stand=1.15 - --mute dead-jars=0.8,0.85 --mute old-crowns=0.8,0.9 --mute needle-stand=0.75,0.85
```

The Winter Crone's (`arena-ice`, her home: she can't bear to be alone, and no traveller her lantern drew in ever left): in the
ice of the square walls (no decal lies on a 45° one) `guest-in-ice`, `-2` and `-3`, dim and upright, `frozen-coats` on pegs
over `boots-in-a-row` (a kind with `:row` and `:gap`: five pairs, each a prop of its own, stood side by side along the nearest wall
by `add-prop`; as one picture the row swung round as the player passed); on the floor `supper-table`, `frozen-packs`, `dead-lanterns`. Nothing person-shaped stands on the floor,
since at half health she hides among copies of herself. The black sun is `relief-black-sun-ice`, the same carving under the
cave's ice (`tools/ice_over.py`), lit from the floor by two `sun-crystals`: the strip's `ice-crystals` frame again under a name of
its own (cut out with a one-frame index and appended), whose `:glow` has a radius and a lift (`add-prop`), or its light never
reached the relief:

```bash
P=art/prompts; L=/tmp/ice; B=data/sprites/banner; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/ice.png --prompt "$(cat $P/lair-ice.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/hag/turnaround-1.png --ref art/textures/ice-rock-3.png --ref art/decals/ice-1.png --ref art/lair/arc-2.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/lair/ice-2.png $L --pixel 1 --filter box --cold --anchor bottom ice:8
tools/assemble_props.py $L/ice $L/decals/new guest-in-ice=2.2 guest-in-ice-2=2.2 guest-in-ice-3=2.2 frozen-coats=1.35 - - - - --mute guest-in-ice=0.45,0.8 --mute guest-in-ice-2=0.45,0.8 --mute guest-in-ice-3=0.45,0.8 --mute frozen-coats=0.6,0.85
tools/assemble_props.py $L/ice $L/props/new - - - - supper-table=1.2 boots-in-a-row=0.5 frozen-packs=1.0 dead-lanterns=0.75 --split boots-in-a-row=boots-1,boots-2,boots-3,boots-4,boots-5 --mute supper-table=0.6,0.85 --mute boots-in-a-row=0.6,0.85 --mute frozen-packs=0.6,0.85
tools/ice_over.py $B/relief-black-sun.png data/textures/ice-rock.png $B/relief-black-sun-ice.png && tools/restyle.py --house $B/relief-black-sun-ice.png
```

The Mother Root's (`arena-hearth`, the yard of the cult that grew her: a seed under the black sun, watered with blood and fenced
in with fire pits, till she outgrew them and broke the sun): on the walls `dead-roots`, `-2`, and what they carried up there,
`taken-armour`, `taken-wheel`, `taken-door`; on the floor `blood-buckets`, `garden-tools`, `cut-roots` and `seed-pots` (a `:row`). Everything
dead is grey, never red: red roots drain. The black sun is `relief-black-sun-split`, a picture of its own (`tools/grey_roots.py` takes
the red off its roots), lit by two `seed-pods` hung from the roof (`:hangs` and `:glow`, its lift below 0), since torches stay away from lava:

```bash
P=art/prompts; L=/tmp/hearth; B=data/sprites/banner; mkdir -p $L/props $L/decals
tools/gen_image.py art/lair/hearth.png --prompt "$(cat $P/lair-hearth.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/bloodroot/design-2.png --ref art/textures/rock-1.png --ref art/props/cave-hanging-1.png --ref art/lair/ice-2.png --size 1536x1024 -n 2
tools/gen_image.py art/relief/black-sun-split.png --prompt "$(cat $P/relief-black-sun-split.txt $P/style-common.txt)" --ref art/relief/black-sun-1.png --ref art/style/anchor.png --size 1024x1024 -n 2
tools/grey_roots.py art/relief/black-sun-split-1.png $L/sun-grey.png
python3 tools/slice_frames.py $L/sun-grey.png $B --pixel 3.63 --filter box --anchor bottom relief-black-sun-split:1 && tools/restyle.py --house $B/relief-black-sun-split.png
python3 tools/slice_frames.py art/lair/hearth-1.png $L --pixel 1 --filter box --anchor bottom hearth:10
tools/assemble_props.py $L/hearth $L/decals/new dead-roots=2.2 dead-roots-2=2.2 taken-armour=2.0 taken-wheel=2.1 taken-door=2.2 - - - - - --mute taken-armour=0.8,0.9 --mute taken-wheel=0.7,0.9 --mute taken-door=0.7,0.9
tools/assemble_props.py $L/hearth $L/props/new - - - - - blood-buckets=0.95 garden-tools=1.7 cut-roots=0.9 seed-pots=0.42 seed-pods=1.9 --flip seed-pods --split seed-pots=seed-pot-1,seed-pot-2,seed-pot-3,seed-pot-4,seed-pot-5 --mute blood-buckets=0.7,1.0 --mute garden-tools=0.75,1.0 --mute cut-roots=0.75,0.9 --mute seed-pots=0.65,1.0
```

**The town's market** (`town.txt`, the Free Company's stall): its counter's goods are props on it (`cloth-bolts`, `bottles`, `scales`,
`food`, `blades`, `strongbox`; the job's ledger keeps its place between them), `price-board` on its front and `jar-shelf` on the wall
behind, lit by two of the Halved Coin's `lamp-stand`s. The awning over it is a tent roof of
canvas (a blueprint's `awning`, below), its edges hanging to 2.4 m, so everyone walks under it, in the surface `awning`: striped canvas
(`texture-awning.txt`), its hanging edge `awning-edge`, the same with a hem and fringe at 2.4 m (`tools/make_valance.py`: a new height
needs it made again), its tie beams on `awning-post`s, billboards standing on the counter. As a painted slab it looked like a solid roof:

```bash
P=art/prompts; L=/tmp/market; mkdir -p $L/props $L/decals
tools/gen_image.py art/town/market.png --prompt "$(cat $P/town-market.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/townsfolk/lineup-1.png --ref art/banner/free-company-1.png --ref art/props/sheet-1.png --size 1536x1024 -n 2
tools/gen_image.py art/textures/awning.png --prompt "$(cat $P/texture-awning.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/banner/free-company-1.png --size 1024x1024 -n 1
tools/make_texture.py art/textures/awning-1.png data/textures/awning --metres 4 --palette art/style/palette.txt
tools/make_valance.py data/textures/awning.png data/textures/awning-edge.png 2.4 && tools/restyle.py --palette art/style/palette.txt data/textures/awning-edge.png
python3 tools/slice_frames.py art/town/market-1.png $L --pixel 1 --filter box --anchor bottom market:10
tools/assemble_props.py $L/market $L/decals/new price-board=0.8 jar-shelf=1.4 - - - - - - - - --mute jar-shelf=0.7,0.9
tools/assemble_props.py $L/market $L/props/new - - awning-post=1.76 scales=0.65 cloth-bolts=0.45 bottles=0.42 food=0.36 blades=0.5 strongbox=0.42 veg-basket=0.5 --mute cloth-bolts=0.75,0.9 --mute bottles=0.75,0.9 --mute food=0.8,0.9 --mute veg-basket=0.8,0.9
```

**The town's training yard** (the Deepwardens'): two `training-dummy`s, a `hacked-dummy` and a `pell`, solid and of `beam`, so a blow
on one throws splinters, `practice-rack`, `water-stool`, `training-bench` and `straw-bales`; on the walls `target`, `target-torn`, `practice-arms`;
two of the Wardens' `lantern`s, apart (side by side at the fence they bleached whoever stood between). The trainer stands in the ring they spar
in, the surface `worn-ring`: `floor-flags` with a chalk ring and the worn, sandy band inside it (`tools/make_worn_ring.py`), a 4 m tile, so its
cells go round a grid cell's middle, as the medallion's do:

```bash
P=art/prompts; L=/tmp/yard; mkdir -p $L/props $L/decals
tools/gen_image.py art/town/yard.png --prompt "$(cat $P/town-yard.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/guard/deepwardens-ref.png --ref art/trainer/design.png --ref art/town/market-1.png --size 1536x1024 -n 2
python3 tools/slice_frames.py art/town/yard-2.png $L --pixel 1 --filter box --cold --anchor bottom yard:10
tools/assemble_props.py $L/yard $L/decals/new - - - - - target=1.15 target-torn=1.15 practice-arms=1.0 - - --mute target=0.85,0.95 --mute target-torn=0.85,0.9 --mute practice-arms=0.8,0.95
tools/assemble_props.py $L/yard $L/props/new training-dummy=1.85 hacked-dummy=1.75 practice-rack=1.55 pell=1.8 water-stool=0.95 - - - training-bench=0.8 straw-bales=0.9 --mute training-dummy=0.8,0.95 --mute hacked-dummy=0.8,0.95 --mute practice-rack=0.8,0.95 --mute straw-bales=0.75,0.85
tools/make_worn_ring.py data/textures/floor-flags.png data/textures/floor-ring.png && tools/restyle.py --palette art/style/palette.txt data/textures/floor-ring.png
```

**The town's barracks** (the watch's, whoever holds the town, so nothing in it bears a sign): beds and a bunk (boxes of the surfaces
`bedding` and `bunk` on a blueprint's `legs`), each with a blanket of its own by where it stands, so only where
`tools/make_barracks.py` says, `nudge`d 0.1875 m off the walls; a table on `legs` with `candles`, `supper` and a `dice-game`, `stool`s, `foot-chest`s, a `log-pile`, and on the walls
`spear-rack`, `cloaks`, `watch-horn`. The `stove` (its coals animated, a lamp by `:light`) has no pipe: a real one up to the roof
looked wrong behind a picture that turns. `tools/make_barracks.py` paints the steam and the pipe's collar out of the stove's picture and makes
the bedding's textures. The town's cornice runs under its buildings' own roofs too (no `roof` in its `dress cornice`):

```bash
P=art/prompts; L=/tmp/barracks; mkdir -p $L/props $L/decals
tools/gen_image.py art/town/barracks.png --prompt "$(cat $P/town-barracks.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/guard/turnaround-2.png --ref art/town/yard-2.png --size 1536x1024 -n 2
tools/gen_image.py art/textures/bedding.png --prompt "$(cat $P/texture-bedding.txt)" --ref art/style/anchor.png --size 1536x768 -n 2
tools/make_barracks.py stove art/town/barracks-1.png $L/barracks.png
tools/make_barracks.py bedding art/textures/bedding-1.png data/textures/bedding.png data/textures/bedding-side.png data/textures/bunk.png
tools/restyle.py --palette art/style/palette.txt data/textures/{bedding,bedding-side,bunk}.png
python3 tools/slice_frames.py $L/barracks.png $L --pixel 1 --filter box --anchor bottom barracks:10
tools/assemble_props.py $L/barracks $L/decals/new - - - - - - - spear-rack=1.95 cloaks=1.55 watch-horn=0.6 --mute spear-rack=0.8,0.85 --mute watch-horn=0.7,0.8
tools/assemble_props.py $L/barracks $L/props/new stove=1.2 stool=0.48 foot-chest=0.55 foot-chest-open=0.72 log-pile=0.6 dice-game=0.28 supper=0.42 - - - --mute stool=0.8,0.85 --mute foot-chest=0.8,0.85 --mute foot-chest-open=0.8,0.85 --mute log-pile=0.75,0.8 --mute supper=0.8,0.85
tools/animate_fire.py $L/props/new stove=fire:30 --frames 6
```

**The town's temple** (the Ashen Temple's, where people pray in ash): it is narrow, so nothing stands on its floor but low things by the walls
(`offering-bread`, `offering-shoe`, `offering-helm`, `candle-stubs`) and kneeling mats 4 cm thick (surface `mat`, a metre square, laid on each box its own way, `*own-textured*`);
more `candle-stubs` stand on the vault's rail, and with those by the wall are the nave's only light. On the walls `ash-hands` outside by the
door, `ash-hands-few` inside, and `name-tags`. The sheet's candle stand, ash bowl on a pillar and ash bucket were tried and taken out, in the
way. `tools/make_ash_prints.py` thickens the handprints, whose fingers broke into specks at 64 pixels a metre:

```bash
P=art/prompts; L=/tmp/temple; mkdir -p $L/props $L/decals
tools/gen_image.py art/town/temple.png --prompt "$(cat $P/town-temple.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/townsfolk/lineup-1.png --ref art/town/barracks-1.png --size 1536x1024 -n 2
tools/gen_image.py art/textures/mat.png --prompt "$(cat $P/texture-mat.txt)" --ref art/style/anchor.png --size 1024x1024 -n 1   # kept as mat-1.png
tools/make_texture.py art/textures/mat-1.png data/textures/mat --metres 1 --brightness 0.7 --contrast 1.2 --chroma 0.8 --palette art/style/palette.txt
python3 tools/slice_frames.py art/town/temple-1.png $L --pixel 1 --filter box --cold --anchor bottom temple:10
tools/assemble_props.py $L/temple $L/props/new candle-stubs=0.32 - offering-bread=0.42 offering-shoe=0.36 - offering-helm=0.5 - - - - --mute offering-bread=0.8,0.85 --mute offering-shoe=0.8,0.85 --mute offering-helm=0.8,0.85
tools/animate_fire.py $L/props/new candle-stubs=fire --frames 6
tools/make_ash_prints.py art/town/temple-1.png $L/ash.png 616 518 918 1018 924 518 1224 1018
python3 tools/slice_frames.py $L/ash.png $L --pixel 1 --filter box --anchor bottom ash:10
tools/assemble_props.py $L/ash $L/decals/new - - - - - - - ash-hands=1.35 ash-hands-few=0.85 name-tags=1.15 --mute name-tags=0.7,0.7
tools/make_ash_prints.py --flat $L/decals/new.png 112
```

**The factions' camps** (`camp-stockade`, a dead end; `camp-post`, a passage held as a checkpoint, a solid `barricade` either side of each doorway and
the way between them clear): a campfire in a pit of burning `coals` (a liquid kind that burns as lava
does, its death "a campfire"), the logs, flame, light and crackle the prop `campfire`, whose `:ring` stands its `fire-stone-<n>`s round it; two canvas
`lean-to`s, solid by a `barrier`, over bedrolls (surface `bedroll`, laid on each box its own way, `*own-textured*`, blocks.lisp, since the generator
turns the room); `camp-pot`, `drying-boots`, `pack`s, `camp-gear`; and for the captive a `water-bowl` just out of reach and `day-marks`. Whose camp it
is shows: `banner holder`, and the props `holder-light` and `holder-thing`, `:by-holder` in `*prop-kinds*`, take the faction `camp-holder`
(encounters.lisp) foretells as the room is placed, by the draws `place-faction-encounters` makes after. To look at one, `(setf
*camp-holder-override* :deepwardens)` and `(show-block "camp-stockade" nil t)`; with its people, run seeds 45, 56 and 21 with the town at depth 3
and `*camp-blocks*` cut to it (the Company's, the Temple's, the Wardens'):

```bash
P=art/prompts; L=/tmp/camp; mkdir -p $L/props $L/decals; PAL="--palette art/style/palette.txt"
tools/gen_image.py art/camp/camp.png --prompt "$(cat $P/camp.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/guard/turnaround-2.png --ref art/town/barracks-1.png --size 1536x1024 -n 2
for t in canvas coals; do tools/gen_image.py art/textures/$t.png --prompt-file $P/texture-$t.txt --ref art/style/anchor.png --size 1024x1024 -n 1; done   # kept as canvas-1.png, coals-1.png
tools/make_texture.py art/textures/canvas-1.png data/textures/canvas --metres 3 --brightness 0.8 --contrast 1.2 $PAL
tools/make_texture.py art/textures/coals-1.png data/textures/coals --metres 2 --brightness 0.9 $PAL
tools/make_barracks.py bedroll art/textures/bedding-1.png data/textures/bedroll.png && tools/restyle.py $PAL data/textures/bedroll.png
python3 tools/slice_frames.py art/camp/camp-1.png $L --pixel 1 --filter box --anchor bottom camp:10
tools/assemble_props.py $L/camp $L/props/new campfire=0.45 camp-pot=0.5 water-bowl=0.2 pack=0.65 drying-boots=0.6 fire-stone-1=0.2 fire-stone-2=0.24 fire-stone-3=0.14 - - --flame art/torch/strips/flame --flame-scale 2.3 --flame-on 'campfire@0.45*1.25' --mute camp-pot=0.7,0.75 --mute pack=0.7,0.75 --mute drying-boots=0.7,0.8 --mute fire-stone-1=0.6,0.7 --mute fire-stone-2=0.6,0.7 --mute fire-stone-3=0.6,0.7 --mute water-bowl=0.7,0.8
tools/make_ash_prints.py --lines art/camp/camp-1.png $L/marks.png 926 522 1226 1012
python3 tools/slice_frames.py $L/marks.png $L --pixel 1 --filter box --anchor bottom marks:10
tools/assemble_props.py $L/marks $L/decals/new - - - - - - - - day-marks=0.95 camp-gear=0.95 --mute camp-gear=0.75,0.8
tools/gen_image.py art/camp/barricade.png --prompt "$(cat $P/camp-barricade.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/camp/camp-1.png --size 1024x1024 -n 1   # kept as barricade-1.png
python3 tools/slice_frames.py art/camp/barricade-1.png $L --pixel 1 --filter box --anchor bottom barricade:1
tools/assemble_props.py $L/barricade $L/props/barricade barricade=1.15 --mute barricade=0.75,0.8
tools/make_ash_prints.py --flat $L/decals/new.png 66   # then its first 66 pixels at 0.65 of their brightness, before restyle.py
```

**The chamber's pasts** (`chamber`, 1.1 a level): a blueprint's `pasts NAME ...` names others, the same cells and
doorways with no tags of their own, which a generated level may build in its place (`block-past`, blocks.lisp: rolled from the level's
seed and the place, among those the level has fewest of, so none comes twice before all have; the generator, the kit check of a
layout and a save know only the first name). `chamber` itself is damp: a pool where the floor sank, moss, pale fungus and a `drip-bucket` a leak still
drips into (a kind's `:leak`). `chamber-store`: racks on legs (`prop NAME SKIP Y` stands goods on a lower board; the goods are `:row`s),
barrels, crates and jars to break. `chamber-stand`: two tables on their sides (`toppled DIR [MATERIAL]`, solid as high as they stand)
across a corner, the `last-defender` behind them and `arrows-in-wall` over him. `chamber-wayside`: a `wayside-figure` on a step, candle stubs, what people
left, and `scratched-prayers` (two walls of them, `tools/draw_prayers.py`: generated, they broke into specks). Furniture is of the material `timber`, the beams' wood, which no theme redraws:

```bash
P=art/prompts; L=/tmp/pasts; mkdir -p $L/props $L/decals
tools/gen_image.py art/chamber/pasts.png --prompt "$(cat $P/chamber-pasts.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/camp/camp-1.png --ref art/props/sheet-1.png --size 1536x1024 -n 2   # pasts-2 kept
tools/cut_goods.py art/chamber/pasts-2.png $L/cut.png   # the shelf goods apart, for --split
python3 tools/slice_frames.py $L/cut.png $L --pixel 1 --filter box --anchor bottom pasts:10
tools/assemble_props.py $L/pasts $L/props/new shelf-jars=0.45 shelf-boxes=0.42 smashed-jar=0.72 last-defender=0.95 broken-weapons=0.45 wayside-figure=1.2 drip-bucket=0.55 pale-fungus=0.55 - - --split shelf-jars=shelf-jar-1,shelf-jar-2,shelf-jar-3,shelf-jar-4,shelf-jar-5 --split shelf-boxes=shelf-box-1,shelf-box-2,shelf-box-3,shelf-box-4 --mute shelf-jars=0.6,0.75 --mute smashed-jar=0.6,0.75 --mute drip-bucket=0.7,0.8 --mute pale-fungus=0.7,0.8 --mute wayside-figure=0.8,0.85 --mute broken-weapons=0.8,0.85
tools/assemble_props.py $L/pasts $L/decals/arrows - - - - - - - - arrows-in-wall=1.25 - --mute arrows-in-wall=0.8,0.85
tools/cut_goods.py --stone $L/decals/arrows.png   # the magenta's tint off the chipped stone
tools/draw_prayers.py $L/decals/prayers; tools/draw_prayers.py $L/decals/prayers2 --more
```

**The cell's pasts** (`cell` and its mirror, the commonest room of all, 1.7 a level): `cell` is a prison cell (a `straw-bed`, shackles, a `barred-hatch`, days
counted), `cell-guards` a guards' room (a cot, a table with a game and candles, spears and cloaks), `cell-hideout` somebody's hideout (a bedroll, a
`dead-fire`, a pack) and `cell-walled` one whose way out was walled up (`walled-doorway`, a decal standing on the floor: its wall's cells are `unskirted`, so
the plinth stops either side of it as at a doorway). A mirrored block's pasts are theirs mirrored (each says `mirror yes`), and count as
their twins. What is solid stands in a corner or by a wall: the room is 7 m and fought in:

```bash
P=art/prompts; L=/tmp/cell; mkdir -p $L/props $L/decals
tools/gen_image.py art/cell/pasts.png --prompt "$(cat $P/cell-pasts.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/chamber/pasts-2.png --ref art/textures/wall-stone-2.png --size 1536x1024 -n 2   # pasts-2, and pasts-1 for its shackles
for k in 1 2; do python3 tools/slice_frames.py art/cell/pasts-$k.png $L --pixel 1 --filter box --anchor bottom t$k:6; done
tools/assemble_props.py $L/t2,$L/t1 $L/props/new straw-bed=0.4 slop-bucket=0.55 dead-fire=0.3 - - - - - - - - floor-shackles=0.3 --mute straw-bed=0.65,0.75 --mute slop-bucket=0.7,0.75 --mute dead-fire=0.6,0.75 --mute floor-shackles=0.75,0.85
tools/assemble_props.py $L/t2 $L/decals/new - - - walled-doorway=2.15 barred-hatch=0.72 - --mute walled-doorway=0.75,0.85 --mute barred-hatch=0.75,0.85
```

**The cistern** (`cistern`, a flooded run's end): its ledge is 2 m, so all of it is on the walls or in the water. A `well-bucket` on its
`bucket-chain` from the roof (a hanging kind's `:ends`: what hangs on the end of it, since a strip's cell is 2 m at most), dripping onto the
water (a drip lands on what liquid lies over the floor); `tide-mark`s round the walls; the `drowned-one` at the bottom. A winch on the wall and a
diver's rope down to the flooded passage were tried and dropped (the sheet still has them). What hangs is stored upside down (`--flip`):

```bash
P=art/prompts; L=/tmp/cistern; mkdir -p $L/props $L/decals
tools/gen_image.py art/cistern/sheet.png --prompt "$(cat $P/cistern.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/camp/camp-1.png --ref art/chamber/pasts-2.png --size 1536x1024 -n 2   # sheet-2 kept
python3 tools/slice_frames.py art/cistern/sheet-2.png $L --pixel 1 --filter box --anchor bottom whole:8
tools/assemble_props.py $L/whole $L/props/new - bucket-chain=1.9 well-bucket=1.9 - - drowned-one=0.9 sunken-things=0.5 - --flip bucket-chain --flip well-bucket --mute bucket-chain=0.7,0.75 --mute well-bucket=0.7,0.75 --mute drowned-one=0.7,1.4 --mute sunken-things=0.6,0.95
tools/assemble_props.py $L/whole $L/decals/new - - - - - - - tide-mark=0.172 --mute tide-mark=0.6,0.7
```

**The balcony room's lower floor** (`balcony`) was a library: bookcases along its west side (no window spots behind them), a desk whose `candle-stubs`
light them, fallen books; its 2 m ledge is left bare. A `bookcase DIR [HEIGHT]` (`bookcase-boxes`, blueprint.lisp) is geometry: a box of the surface
`books`, five rows of shelves on a 2.5 m texture, so a row stands on a board every half metre on any storey, and a frame of `timber` standing out
before it, clear of the skirting, which runs on behind. The sheets of shelves are both used, for no stretch to come twice:

```bash
P=art/prompts; L=/tmp/library; mkdir -p $L/props
tools/gen_image.py art/library/shelves.png --prompt "$(cat $P/library-shelves.txt $P/style-common.txt)" --ref art/style/anchor.png --size 1536x1024 -n 2   # shelves-1 and shelves-2, both used
tools/gen_image.py art/library/props.png --prompt "$(cat $P/library-props.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/chamber/pasts-2.png --size 1536x1024 -n 1   # kept as props-1.png
tools/make_bookcase.py data/textures/books.png art/library/shelves-1.png art/library/shelves-2.png; tools/restyle.py --palette art/style/palette.txt data/textures/books.png
python3 tools/slice_frames.py art/library/props-1.png $L --pixel 1 --filter box --anchor bottom lib:6
tools/assemble_props.py $L/lib $L/props/new fallen-books=0.3 fallen-pages=0.15 book-stack=0.45 open-book=0.32 inkwell=0.26 fallen-books-2=0.34 --mute fallen-books=0.85,0.95 --mute fallen-pages=0.8,0.9 --mute book-stack=0.85,0.95 --mute open-book=0.7,0.75 --mute inkwell=0.6,0.75 --mute fallen-books-2=0.85,0.95
```

Each sheet is then restyled and appended as the Rift Lord's. After appending, the running game keeps the old index: `(setf *decal-atlas* nil
*prop-atlas* nil)` before rebuilding the room.

The tapestry (`tall-rift`, an assassin stepping out of a rift behind a king) was too on the nose over the Rift Lord himself, so
it hangs in the high quarter's pool with the rest. It is the only one with blue dye: faded to the others' mean saturation and
brightness it still looked fresh among brown cloths, hence `fade_cloth.py`'s `--blue` and `--bright`.

**The black sun** (`relief-black-sun`), bare stone, is lit as the wall it is carved in (`*wall-lit-hangings*`, banner.lisp:
its wall's normal in the billboard shader's `wall_light`), so it is the wall stone's own tone, not darkened as the colossal
reliefs are. Every other hanging is lit whatever the light's angle, as the monsters are, so by a torch on its own wall, which
only grazes the stone, it shows brighter than the wall: this one was half as bright again and looked stuck on. Torches flat on
its wall hardly light it, so put them facing it. 5.4 m across, so the string course breaks
wider for it than for the 4 m ones (`*hanging-half-widths*`, blueprint.lisp); hung from 8.1 m in a 9 m hall:

```bash
P=art/prompts; tools/gen_image.py art/relief/black-sun.png --prompt "$(cat $P/relief-black-sun.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/wall-stone-2.png --ref art/relief/colossus-2.png --ref art/pantheon/altar-crown-1.png --ref art/tapestry/maw-1.png --size 1024x1024 -n 2
python3 tools/slice_frames.py art/relief/black-sun-1.png data/sprites/banner --pixel 3.63 --filter box --anchor bottom relief-black-sun:1
python3 -c "from PIL import Image; p='data/sprites/banner/relief-black-sun.png'; im=Image.open(p).convert('RGBA'); a=im.getchannel('A'); h,s,v=im.convert('RGB').convert('HSV').split(); o=Image.merge('HSV',(h,s,v.point(lambda x: round(x*0.85)))).convert('RGB').convert('RGBA'); o.putalpha(a); o.save(p)"
tools/restyle.py --house data/sprites/banner/relief-black-sun.png
```

A tall hanging goes on the floor cells before its wall, not on the wall's own, or the band runs across it.

The decals (src/decals.lisp) are one generated sheet of eight, `art/decals/sheet-1.png`
(`art/prompts/wall-decals.txt` and `style-common.txt`; the anchor and the wall stone as references),
assembled as the props are, each cut to its height at 64 px a metre and standing on its cell's bottom
(`--cold` keeps the plaque's verdigris and the seep's crust). The sheet's own scorch (`-`, left out)
came out a violet bush on the palette; the scorch is its own picture, a flat burn stain
(`art/decals/scorch-2.png`, `art/prompts/decal-scorch.txt`), and the caves' mineral veins and lichen
are `art/decals/cave-1.png` (`art/prompts/cave-decals.txt`, the cave rock as reference), and the ice caves'
hoarfrost, frozen seep, cracks and a skull and a hand frozen in the ice `art/decals/ice-1.png`
(`art/prompts/ice-decals.txt`, the ice-rock as reference), and the ossuary theme's burial niches (a loculus, a
skull in a niche, a niche of stacked bones, a shelf of skulls) `art/decals/niches-2.png`
(`art/prompts/ossuary-niches.txt`, the rock and its wall as references):

```bash
python3 tools/slice_frames.py art/decals/sheet-1.png /tmp/decals --pixel 1 --filter box --cold --anchor bottom all:8
python3 tools/slice_frames.py art/decals/scorch-2.png /tmp/decals --pixel 1 --filter box --anchor bottom scorch:1
python3 tools/slice_frames.py art/decals/cave-1.png /tmp/decals --pixel 1 --filter box --cold --anchor bottom cave:2
python3 tools/slice_frames.py art/decals/ice-1.png /tmp/decals --pixel 1 --filter box --cold --anchor bottom ice:5
python3 tools/slice_frames.py art/decals/niches-2.png /tmp/decals --pixel 1 --filter box --anchor bottom niches:4
tools/assemble_props.py /tmp/decals/all,/tmp/decals/scorch,/tmp/decals/cave,/tmp/decals/ice,/tmp/decals/niches data/sprites/decals/decals moss=0.9 crack=1.1 - chain=1.4 plaque=0.45 seep=1.0 handprint=0.75 roots=0.9 scorch=1.1 veins=0.9 lichen=0.5 hoarfrost=0.6 frozen-seep=1.4 ice-cracks=0.9 skull-in-ice=0.7 hand-in-ice=1.0 loculus=0.55 skull-niche=1.1 bone-niche=1.5 skull-shelf=0.55
tools/restyle.py --house data/sprites/decals/decals.png
```

The tapestries (banner.lisp's `*tapestries*`, hung as banners are) are one generated picture each
(`art/prompts/tapestry-common.txt`, `tapestry-<name>.txt` and `style-common.txt`; the anchor and the
Deepwardens' banner as references), old and rotting, sliced to about 2.5 m wide (on the palette the
descent's violet comes out brown and the war's blue greyer):

```bash
P=art/prompts; tools/gen_image.py art/tapestry/maw.png --prompt "$(cat $P/tapestry-common.txt $P/tapestry-maw.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/banner/deepwardens-1.png --size 1536x1024 -n 1
python3 tools/slice_frames.py art/tapestry/maw-1.png data/sprites/banner --pixel 9.8 --filter box --anchor bottom tapestry-maw:1
python3 tools/slice_frames.py art/tapestry/hunt-1.png data/sprites/banner --pixel 9.8 --filter box --anchor bottom tapestry-hunt:1
python3 tools/slice_frames.py art/tapestry/war-1.png data/sprites/banner --pixel 9.8 --filter box --anchor bottom tapestry-war:1
python3 tools/slice_frames.py art/tapestry/descent-1.png data/sprites/banner --pixel 9.8 --filter box --anchor bottom tapestry-descent:1
tools/restyle.py --house data/sprites/banner/tapestry-{maw,hunt,war,descent}.png
```

The high quarter's tall tapestries (`tall-maw`, `tall-giant`, `tall-tower`, about 3.4 × 6.5 m, hung from
8.2 m nearly to the floor, the band broken behind them (`tall-hanging-p`, `cut-runs`, blueprint.lisp, the cut kept as
`deco_bandgap_` pieces that `place-block` puts back where nothing hangs; a plain banner hung from above the band's foot, as over the town's gates, breaks it `*banner-half-width*` either side); a banner may name a choice, `a|b|c`,
rolled from where it hangs (`banner-choice`), passing over what its block has hung already (`*room-hangings*`), so a
room never shows one twice: the high walls take `tall-maw|tall-giant|tall-tower|tall-offering|tall-schism|tall-shadow|tall-tarry|tall-rift|relief-colossus|relief-king|relief-wyrm`, 25% none;
`add-banner` also finds a 45° wall, `diagonal-wall-near`, as on the gallery corner's cut corner) are made the same way from `tapestry-tall-common.txt` (a tall hanging)
and `tapestry-tall-<name>.txt`, 1024 × 1536:

```bash
P=art/prompts; t=maw; tools/gen_image.py art/tapestry/tall-$t.png --prompt "$(cat $P/tapestry-tall-common.txt $P/tapestry-tall-$t.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/banner/deepwardens-1.png --size 1024x1536 -n 1
python3 tools/slice_frames.py art/tapestry/tall-maw.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-maw:1
python3 tools/slice_frames.py art/tapestry/tall-giant-2.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-giant:1
python3 tools/slice_frames.py art/tapestry/tall-tower.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-tower:1
tools/restyle.py --house data/sprites/banner/tapestry-tall-{maw,giant,tower}.png
```

The Black Sun's pair (`tall-offering`, the black sun drinking the blood of a captive on the cult's altar, and
`tall-schism`, the cult's temple burning while the grey penitents walk away with their chains), made the same way, came
out freshly dyed, so `tools/fade_cloth.py` takes their mean saturation and brightness down to the older tall ones' and
a little toward mud before the palette:

```bash
python3 tools/slice_frames.py art/tapestry/tall-offering-2.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-offering:1
python3 tools/slice_frames.py art/tapestry/tall-schism-1.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-schism:1
tools/fade_cloth.py --saturation 100 --value 70 data/sprites/banner/tapestry-tall-{offering,schism}.png
tools/restyle.py --house data/sprites/banner/tapestry-tall-{offering,schism}.png
```

The Wyrm's pair, in the descent tapestry's violet and stars (`tall-shadow`, a pilgrim going down whose shadow alone
is a winged serpent, shed skins on the steps behind him; `tall-tarry`, pilgrims withered where they stopped on the
upper landings while the living walk on down to the eye), the same way, faded alike:

```bash
python3 tools/slice_frames.py art/tapestry/tall-shadow-1.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-shadow:1
python3 tools/slice_frames.py art/tapestry/tall-tarry-2.png data/sprites/banner --pixel 3.6 --filter box --anchor bottom tapestry-tall-tarry:1
tools/fade_cloth.py --saturation 100 --value 70 data/sprites/banner/tapestry-tall-{shadow,tarry}.png
tools/restyle.py --house data/sprites/banner/tapestry-tall-{shadow,tarry}.png
```

The tall hall's colossal relief (`relief-colossus`, 3.7 × 5.6 m, a banner sprite that never turns, the
band broken behind it) is one picture from `relief-common.txt` and `relief-colossus.txt`, darkened and greyed
after slicing: a sprite is lit whatever the light's angle, and at the wall's own tones it stood out brighter:

```bash
P=art/prompts; tools/gen_image.py art/relief/colossus.png --prompt "$(cat $P/relief-common.txt $P/relief-colossus.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/wall-stone-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/relief/colossus-2.png data/sprites/banner --pixel 3.8 --filter box --anchor bottom relief-colossus:1
python3 -c "from PIL import Image; p='data/sprites/banner/relief-colossus.png'; im=Image.open(p).convert('RGBA'); a=im.getchannel('A'); h,s,v=im.convert('RGB').convert('HSV').split(); o=Image.merge('HSV',(h,s.point(lambda x: round(x*0.55)),v.point(lambda x: round(x*0.52)))).convert('RGB').convert('RGBA'); o.putalpha(a); o.save(p)"
tools/restyle.py --house data/sprites/banner/relief-colossus.png
```

Its two companions are made the same way, from `relief-king.txt` and `relief-wyrm.txt`, each darkened and greyed as the
colossus is (the same `python3 -c` with its own path) before restyling; the king sliced smaller, so it is under 4 m wide:

```bash
python3 tools/slice_frames.py art/relief/king-2.png data/sprites/banner --pixel 4.24 --filter box --anchor bottom relief-king:1
python3 tools/slice_frames.py art/relief/wyrm-1.png data/sprites/banner --pixel 3.82 --filter box --anchor bottom relief-wyrm:1
```

### The pantheon's art

Each god's altar front, idol and statue (src/pantheon.lisp) are generated from `art/prompts/texture-altar-common.txt`,
`idol-common.txt` and `statue-common.txt` plus the god's own file and `style-common.txt`, with the style anchor and the
god's faction's art (its window, its pedestal) as references; the statue takes a colossal relief and the god's altar
front as well. The altar strip is cropped to one seamless repeat of its four panels (from the middle of one seam to the
fourth after it: the Cinder Sun's every 494 px from x = 69) and made as the cult's altar is; the idol is appended to the
props' strip (its frame cut from a full `tools/assemble_props.py` run, since re-running that changes the shipped frames
by a few pixels each); the statue is sliced at 64 px a metre:

```bash
P=art/prompts; tools/gen_image.py art/pantheon/altar-cinder-sun.png --prompt "$(cat $P/texture-altar-common.txt $P/texture-altar-cinder-sun.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/lancet-ash-2.png --ref art/textures/pedestal-ash-1.png --size 1536x1024 -n 2
python3 -c "from PIL import Image; Image.open('art/pantheon/altar-cinder-sun-1.png').crop((69,0,2045,743)).save('/tmp/altar-cs.png')"
tools/make_texture.py /tmp/altar-cs.png data/textures/altar-cinder-sun --metres 2 --strip 0.7 --lift 0.4 --period 1.25 --contrast 1.3 --palette art/style/palette.txt
tools/gen_image.py art/pantheon/idol-cinder-sun.png --prompt "$(cat $P/idol-common.txt $P/idol-cinder-sun.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/lancet-ash-2.png --size 1024x1024 -n 2
python3 tools/slice_frames.py art/pantheon/idol-cinder-sun-1.png /tmp/props --pixel 1 --filter box --anchor bottom idol-cinder-sun:1   # then censer=1.35 after the cressets in the props' command, restyled, its frame appended
tools/gen_image.py art/pantheon/statue-cinder-sun.png --prompt "$(cat $P/statue-common.txt $P/statue-cinder-sun.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/relief/colossus-2.png --ref art/glass/lancet-ash-2.png --ref art/pantheon/altar-cinder-sun-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-cinder-sun-1.png data/sprites/banner --pixel 3.68 --filter box --anchor bottom statue-cinder-sun:1 && tools/restyle.py --house data/sprites/banner/statue-cinder-sun.png
```

The Chained King's take the Wardens' window and pedestal, and the king relief for the statue; their blue keeps through
`--cold`, and the lantern is 1.95 m so the props' cells stay 127 px:

```bash
tools/gen_image.py art/pantheon/altar-chained-king.png --prompt "$(cat $P/texture-altar-common.txt $P/texture-altar-chained-king.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/lancet-warden-2.png --ref art/textures/pedestal-warden-2.png --size 1536x1024 -n 2
python3 -c "from PIL import Image; Image.open('art/pantheon/altar-chained-king-2.png').crop((113,0,2081,743)).save('/tmp/altar-ck.png')"
tools/make_texture.py /tmp/altar-ck.png data/textures/altar-chained-king --metres 2 --strip 0.7 --lift 0.4 --period 1.25 --contrast 1.3 --palette art/style/palette.txt
tools/gen_image.py art/pantheon/idol-chained-king.png --prompt "$(cat $P/idol-common.txt $P/idol-chained-king.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/lancet-warden-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/idol-chained-king-1.png /tmp/props --pixel 1 --filter box --cold --anchor bottom idol-chained-king:1   # lantern=1.95 after censer, appended
tools/gen_image.py art/pantheon/statue-chained-king.png --prompt "$(cat $P/statue-common.txt $P/statue-chained-king.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/relief/king-2.png --ref art/glass/lancet-warden-2.png --ref art/textures/pedestal-warden-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-chained-king-2.png data/sprites/banner --pixel 3.96 --filter box --cold --anchor bottom statue-chained-king:1 && tools/restyle.py --house data/sprites/banner/statue-chained-king.png
```

The tame three's altar is three panels a 1.5 m texture, its paint taken off (`tools/strip_paint.py`: the signs in the
stone's own colour, their lightness kept); their statue was drawn with three single statues of them as references
(`statue-brazier-2`, `statue-star-1`, `statue-bolt-1`, made from `statue-triad.txt` and each god's file, then turned
down for one statue of the three); their banners are made as the factions' are:

```bash
tools/gen_image.py art/pantheon/altar-elements.png --prompt "$(cat $P/texture-altar-elements.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/lancet-flame-1.png --ref art/glass/lancet-frost-2.png --ref art/glass/lancet-storm-2.png --size 1536x1024 -n 2
python3 -c "from PIL import Image; Image.open('art/pantheon/altar-elements-1.png').crop((116,0,1754,866)).save('/tmp/altar-el.png')"
tools/strip_paint.py /tmp/altar-el.png /tmp/altar-el-bare.png
tools/make_texture.py /tmp/altar-el-bare.png data/textures/altar-elements --metres 1.5 --strip 0.7 --lift 0.4 --period 1.25 --contrast 1.3 --palette art/style/palette.txt
tools/gen_image.py art/pantheon/statue-elements.png --prompt "$(cat $P/statue-common.txt $P/statue-elements.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/pantheon/statue-brazier-2.png --ref art/pantheon/statue-star-1.png --ref art/pantheon/statue-bolt-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-elements-1.png data/sprites/banner --pixel 3.98 --filter box --anchor bottom statue-elements:1 && tools/restyle.py --house data/sprites/banner/statue-elements.png
for b in flame:lancet-flame-1 bolt:lancet-storm-2 triad:lancet-frost-2; do n=${b%:*}; tools/gen_image.py art/pantheon/banner-$n.png --prompt "$(cat $P/banner-gods-common.txt $P/banner-$n.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/banner/deepwardens-1.png --ref art/glass/${b#*:}.png --size 1024x1536 -n 2; done   # the triad's also the flame and storm lancets
python3 tools/slice_frames.py art/pantheon/banner-flame-1.png data/sprites/banner --pixel 9.85 --filter box --anchor bottom god-flame:1
python3 tools/slice_frames.py art/pantheon/banner-bolt-1.png data/sprites/banner --pixel 9.85 --filter box --violet --anchor bottom god-bolt:1
python3 tools/slice_frames.py art/pantheon/banner-triad-1.png data/sprites/banner --pixel 9.85 --filter box --violet --anchor bottom god-triad:1
tools/restyle.py --house data/sprites/banner/god-flame.png data/sprites/banner/god-bolt.png data/sprites/banner/god-triad.png
```

The Halved Coin's take the Company's window and carved pedestal; its statue the Chained King's for the pose and
scale; its floor mosaic the hall's medallion, keyed and laid on the flagstones as `floor-medallion` is (186 px at
(35,35), darkened to 0.88):

```bash
tools/gen_image.py art/pantheon/altar-coin.png --prompt "$(cat $P/texture-altar-common.txt $P/texture-altar-coin.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/company-1.png --ref art/textures/pedestal-company-carved-1.png --size 1536x1024 -n 2
python3 -c "from PIL import Image; Image.open('art/pantheon/altar-coin-2.png').crop((132,0,2080,743)).save('/tmp/altar-coin.png')"
tools/make_texture.py /tmp/altar-coin.png data/textures/altar-coin --metres 2 --strip 0.7 --lift 0.4 --period 1.25 --contrast 1.2 --palette art/style/palette.txt
tools/gen_image.py art/pantheon/idol-coin.png --prompt "$(cat $P/idol-common.txt $P/idol-coin.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/glass/company-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/idol-coin-2.png /tmp/props --pixel 1 --filter box --anchor bottom idol-coin:1   # lamp-stand=1.95 after lantern, appended
tools/gen_image.py art/pantheon/statue-coin.png --prompt "$(cat $P/statue-common.txt $P/statue-coin.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/pantheon/statue-chained-king-2.png --ref art/glass/company-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-coin-2.png data/sprites/banner --pixel 3.98 --filter box --anchor bottom statue-coin:1 && tools/restyle.py --house data/sprites/banner/statue-coin.png
tools/gen_image.py art/pantheon/floor-coin.png --prompt "$(cat $P/floor-coin.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/textures/medallion-2.png --ref art/glass/company-1.png --size 1024x1024 -n 2
# then the medallion's composite (Level textures) with art/pantheon/floor-coin-2.png into /tmp/floor-coin.png
tools/make_texture.py /tmp/floor-coin.png data/textures/floor-coin --metres 4 --palette art/style/palette.txt
```

The Black Sun's altar is the cult's (`cult-altar`, Level textures); its statue takes the Cinder Sun's and the cult's
tapestry of the Maw (`art/tapestry/maw-1.png`), its offering stand the tapestry:

```bash
tools/gen_image.py art/pantheon/statue-black-sun.png --prompt "$(cat $P/statue-common.txt $P/statue-black-sun.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/pantheon/statue-cinder-sun-1.png --ref art/tapestry/maw-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-black-sun-2.png data/sprites/banner --pixel 3.41 --filter box --anchor bottom statue-black-sun:1 && tools/restyle.py --house data/sprites/banner/statue-black-sun.png
tools/gen_image.py art/pantheon/idol-black-sun.png --prompt "$(cat $P/idol-common.txt $P/idol-black-sun.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/tapestry/maw-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/idol-black-sun-1.png /tmp/props --pixel 1 --filter box --anchor bottom idol-black-sun:1   # sun-stand=1.95 after lamp-stand, appended
```

The Wyrm's take the cult's tapestry of the descent (`art/tapestry/descent-1.png`) and the wyrm relief. Asked to turn
the statue's pilgrims round, the generator faced them all one way, so its stair is a helix seen from the front, every
stretch running down to the right (`statue-wyrm-helix.txt`, the first take as the reference). The altar's amber eyes
are given the slate's colour as the eye relief's are:

```bash
tools/gen_image.py art/pantheon/statue-wyrm.png --prompt "$(cat $P/statue-common.txt $P/statue-wyrm.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/pantheon/statue-cinder-sun-1.png --ref art/tapestry/descent-1.png --size 1024x1536 -n 2
tools/gen_image.py art/pantheon/statue-wyrm-helix.png --prompt "$(cat $P/statue-wyrm-helix.txt $P/style-common.txt)" --ref art/pantheon/statue-wyrm-1.png --ref art/style/anchor.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-wyrm-helix-1.png data/sprites/banner --pixel 3.43 --filter box --anchor bottom statue-wyrm:1 && tools/restyle.py --house data/sprites/banner/statue-wyrm.png
tools/gen_image.py art/pantheon/altar-wyrm.png --prompt "$(cat $P/texture-altar-common.txt $P/texture-altar-wyrm.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/tapestry/descent-1.png --ref art/relief/wyrm-1.png --size 1536x1024 -n 2
# crop((22,0,2022,743)) of art/pantheon/altar-wyrm-1.png, its amber made slate as relief-eye's is (Level textures), into /tmp/altar-wyrm-bare.png
tools/make_texture.py /tmp/altar-wyrm-bare.png data/textures/altar-wyrm --metres 2 --strip 0.7 --lift 0.4 --period 1.25 --contrast 1.2 --palette art/style/palette.txt
tools/gen_image.py art/pantheon/idol-wyrm.png --prompt "$(cat $P/idol-common.txt $P/idol-wyrm.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/relief/wyrm-1.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/idol-wyrm-2.png /tmp/props --pixel 1 --filter box --anchor bottom idol-wyrm:1   # serpent-brazier=1.95 after sun-stand, appended
```

The Crown of Fangs' take the colossus relief for the crown's fangs, its altar the cult's altar for the carving too; the
altar's first divider falls off the picture's left edge, so its repeat is three whole panels and the first again:

```bash
tools/gen_image.py art/pantheon/statue-crown.png --prompt "$(cat $P/statue-common.txt $P/statue-crown.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/pantheon/statue-cinder-sun-1.png --ref art/relief/colossus-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/statue-crown-1.png data/sprites/banner --pixel 3.43 --filter box --anchor bottom statue-crown:1 && tools/restyle.py --house data/sprites/banner/statue-crown.png
tools/gen_image.py art/pantheon/altar-crown.png --prompt "$(cat $P/texture-altar-common.txt $P/texture-altar-crown.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/relief/colossus-2.png --ref art/textures/cult-altar-1.png --size 1536x1024 -n 2
python3 -c "from PIL import Image; im=Image.open('art/pantheon/altar-crown-1.png').convert('RGB'); a=im.crop((506,0,2069,743)); b=im.crop((506,0,1025,743)); o=Image.new('RGB',(a.width+b.width,743)); o.paste(a,(0,0)); o.paste(b,(a.width,0)); o.save('/tmp/altar-crown.png')"
tools/make_texture.py /tmp/altar-crown.png data/textures/altar-crown --metres 2 --strip 0.7 --lift 0.4 --period 1.25 --contrast 1.2 --palette art/style/palette.txt
tools/gen_image.py art/pantheon/idol-crown.png --prompt "$(cat $P/idol-common.txt $P/idol-crown.txt $P/style-common.txt)" --ref art/style/anchor.png --ref art/relief/colossus-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/pantheon/idol-crown-1.png /tmp/props --pixel 1 --filter box --anchor bottom idol-crown:1   # crown-stand=1.95 after serpent-brazier, appended
```

The gods' fire burns: `tools/animate_fire.py` gives a prop whose fire is painted into its picture frames in
which its fire alone (its texels of `fire`, `green` or `blue`, from ROW of its cell down if given, so the
serpent's venom-green chin stays still) gutters and shimmers, appending them to the props' strip and its
index, after `assemble_props.py` and the idols' frames. The strip must stay under 16384 px wide, the GPU's
limit (8 frames a prop went over, and the game froze), so 6:

```bash
tools/animate_fire.py data/sprites/props/props serpent-brazier=green:25 crown-stand=fire censer=fire lantern=blue lamp-stand=fire sun-stand=fire --frames 6
```

The arena's gate is one generated picture, an ornate iron portcullis flat-on with magenta in its
gaps (`art/prompts/gate-portcullis.txt`, the imp's turnaround and the stone wall as references),
filling the square edge to edge so the sprite is the doorway's width; `--pixel 6.3` gives the
monsters' 64 px per metre at its 3.1 m. Leave off `--colors`: a 32-colour palette greyed the
skull plate's ember eyes.

```bash
tools/gen_image.py art/gate/portcullis.png --prompt-file art/prompts/gate-portcullis.txt --ref art/imp/turnaround.png --ref art/textures/wall-stone-2.png --size 1024x1024 -n 3
python3 tools/slice_frames.py art/gate/portcullis-2.png data/sprites/gate --pixel 6.3 --filter box gate:1
```

The wall torch is two generated images: `art/torch/unlit-2.png` (the unlit torch in its
iron collar, front view, from `art/prompts/torch-unlit.txt`) and `art/torch/flame-2.png`
(an 8-frame flame loop, 2 × 4, from `torch-flame.txt`). The flame references the imp's
turnaround and the bolt sheet for style. The torch references the turnaround and
`sconce-2.png`, an earlier sconce with a backplate (`torch-sconce.txt`), for the torch's
look. Drop the plate: the sprite floats off the wall. Each is sliced into
`art/torch/strips/`, then `tools/overlay_strip.py` lays the flame on the torch head
(`--sink`: how far into it) as the game's 8-frame strip. The index's `:overlay-bottom`,
the flame's base row, is what `add-torch` stands on y. The `--pixel` values give both about
135 art pixels per metre at `*torch-size*` 0.96 m. That's twice the monsters' density: any
coarser and the collar and rag wrapping turn to mush.

```bash
python3 tools/slice_frames.py art/torch/unlit-2.png art/torch/strips --pixel 14 --filter box --colors 32 --anchor bottom unlit:1
python3 tools/slice_frames.py art/torch/flame-2.png art/torch/strips --pixel 9 --filter box --colors 16 --anchor bottom flame:8
tools/overlay_strip.py art/torch/strips/unlit art/torch/strips/flame data/sprites/torch/torch --sink 0.11
```

The torch put out (an arena's while its boss sleeps, entrance.lisp) is the unlit torch alone in the same
cells, so it stands where the burning one does:

```bash
tools/overlay_strip.py art/torch/strips/unlit art/torch/strips/flame data/sprites/torch/unlit --sink 0.11 --base-only
tools/restyle.py --house data/sprites/torch/unlit.png
```

The wyrm theme's serpent sconce (`art/prompts/torch-serpent.txt`, the imp's turnaround, the unlit torch
and the serpent brazier as references) is a bronze serpent coiled up a shaft under a winged cup, the
torch's flame turned venom green standing in the cup behind its rim (`--at`, a share of the sconce's
height down from its top, and `--behind`):

```bash
tools/gen_image.py art/torch/serpent.png --prompt-file art/prompts/torch-serpent.txt --ref art/imp/turnaround.png --ref art/torch/unlit-2.png --ref art/pantheon/idol-wyrm-2.png --size 1024x1536 -n 2
python3 tools/slice_frames.py art/torch/serpent-1.png art/torch/strips --pixel 14 --filter box --colors 32 --anchor bottom serpent:1
tools/recolor_hue.py art/torch/strips/flame /tmp/flame-green --from 30 --reach 60 --hue 105 --spread 0.5
tools/overlay_strip.py art/torch/strips/serpent /tmp/flame-green data/sprites/torch/serpent --at 0.24 --behind && tools/restyle.py --house data/sprites/torch/serpent.png
```

The maw theme's crown sconce (`art/prompts/torch-crown.txt`, the imp's turnaround, the unlit torch and the
Crown's crown stand as references): an iron crown of fangs on a bracket, the torch's flame burning in it. Its
bone fangs are lightened before slicing, or the palette took them into the iron:

```bash
tools/gen_image.py art/torch/crown.png --prompt-file art/prompts/torch-crown.txt --ref art/imp/turnaround.png --ref art/torch/unlit-2.png --ref art/pantheon/idol-crown-1.png --size 1024x1536 -n 2
python3 -c "
from PIL import Image; import numpy as np
im=Image.open('art/torch/crown-1.png').convert('RGB'); hsv=np.array(im.convert('HSV')).astype(float); h,s,v=hsv[...,0],hsv[...,1],hsv[...,2]
a=np.array(im).astype(int); mag=(a[...,0]>200)&(a[...,2]>200)&(a[...,1]<80)
b=(~mag)&(v>120)&(s<120)&(h>10)&(h<45); v[b]=np.clip(v[b]*1.3,0,255); s[b]=s[b]*0.7
Image.fromarray(np.dstack([h,s,v]).astype('uint8'),'HSV').convert('RGB').save('/tmp/crown-bone.png')"
python3 tools/slice_frames.py /tmp/crown-bone.png art/torch/strips --pixel 14 --filter box --colors 32 --anchor bottom crown:1
tools/overlay_strip.py art/torch/strips/crown art/torch/strips/flame data/sprites/torch/crown --at 0.08 --behind && tools/restyle.py --house data/sprites/torch/crown.png
```

## Level blocks

Blocks are pieces of dungeon, one `.glb` each in `data/blocks/`, drawn with the greybox
shader in their material colours. Most are built from text blueprints (next section); a
Blender export that keeps the conventions works the same. Conventions:

- Metres, +Y up, the block's origin at its centre on the floor.
- The grid: a block is whole 4 m cells across (`*cell-size*`) and whole 5 m storeys tall
  (`*storey-height*`, in `hexmaw.blueprint`). Storey k's floor is at 5k, on a slab
  from 5k − 0.5. A corridor is one cell: a 3 m doorway and two 0.5 m walls.
- Every mesh object is drawn and its bounding box is a solid, unless its name starts
  with `deco_` (drawn, no collision), `plug_`, or `lava_` (not drawn: its bounding box is
  a lava volume, its top the surface, in a pit whose floor is a solid), or `groove_` (not drawn:
  a dry pit's volume, filled with lava only in play, `*grooves*`). Model collision as boxes: a sloped or
  L-shaped object's bounding box is the whole box around it. One named `wedge_<n>_<rest>`
  is that box with corner n cut away (1 north-east, 2 north-west, 3 south-west, 4
  south-east, as the block lies; turned with it): its mesh must be that prism, unrotated.
- Empties named `connector_<rest>` mark doorways, on the block's outer face, at the middle
  of a cell edge, on a storey's floor. A connector faces out through the face it lies on.
  Its kind is in its name: `connector_narrow_north` is `narrow` (2 × 2.5 m),
  `connector_river_north` a `river` (7 × 3.5 m, two cells, 3 m of lava down its middle
  between 2 m banks), `connector_stream_north` a `stream` (3 × 3.5 m, all lava, no
  banks), `connector_high_north` a `high` (7 × 9 m, two cells: the high blocks', floor to ceiling),
  `connector_ice_north` an `ice` (3 × 3 m, the ice caves': see "Generated levels"),
  anything else a `door` (3 × 3 m); `*connector-kinds*` lists them (a river's
  fourth value is its middle's width, a stream's its whole width: `flooded-kind-p`, and its
  fifth what fills the middle, `:lava`, `:water` or `:ice`: `kind-liquid`, `middle-cell-p`),
  `connector_underwater_north` an `underwater` (3 × 3 m, full of water: a flooded passage's
  and a cistern's), `connector_canal_north` a `canal` (a river's with deep water: 7 × 3.5 m,
  its middle 3 m open down to the water filling the storey below, which runs on through the
  wall under it, so its plug reaches down there too; any `:water` kind is so, `under-channel-p`),
  `connector_creek_north` a `creek` (the canal's doorway in the caves, a network of its own),
  `connector_rill_north` a `rill` (3 × 3.5 m, open wall to wall over the water, no banks: the
  creek's narrow kind, swum), `connector_frozen_north` a `frozen` (a river's with a channel of
  ice sunk 0.4 m, `pit 0.4, floor ice`, in place of its lava: the ice caves' river) and
  `connector_slide_north` a `slide` (3 × 3.5 m, that ice wall to wall: the frozen river's narrow
  kind), `connector_shrine_north` a `shrine` (a door the town leaves for a tame god's room, which meets it
  as a door: `facing-p`, `attach-shrines`, see "The settlement"), `connector_window_north` a `window` (no doorway: 3 m on a 1.2 m sill up to 2.7 m, wall under it; it
  opens only onto another window met face to face, never growing the level: src/windows.lisp), and each kind joins only itself. A doorway two cells
  wide is centred on the boundary between them. Light
  passes between blocks only through connectors: a block is one room for lighting, so its
  walls stop light from a block stacked above, below or beside it.
- Meshes named `plug_<rest>` fill the doorway of `connector_<rest>`, flush with the wall
  (`deco_plug_<rest>`, a piece of it drawn only: a blueprint's dressing across the doorway).
  They're left out when the block is placed; `seal-connector` puts them in, and takes the
  doorway's portal away, to shut a doorway nothing is attached to. A plug piece may be a wedge,
  `wedge_<n>_plug_<rest>`: a lava or frozen river doorway's plug brings teeth of rock across its
  middle just inside the wall (`river-plug-teeth`, blueprint.lisp: per square metre a 0.5 m slab
  and two 0.5 m wedges meeting in a point), so a sealed river ends in jagged rock rather than
  flat against the wall. Only plain middle squares get one, so keep the row next to a river
  doorway plain lava (`tools/cave_plans.py`'s jagged shores start a row in). A block without one
  is walled off outside instead, into the next cell, with a warning.
- Empties named `spawn_<monster>` (e.g. `spawn_imp`) place a monster facing the
  empty's −Z, `spawn_skip30_<monster>` with a 30% chance of none (`spawn-skipped-p`);
  empties named `torch_<anything>` a torch whose flame stands there
  (`add-torch` stands it off the nearest wall). Empties named `pickup_floor_<n>` and
  `pickup_reward_<n>` are spots a pickup may stand on (`src/pickups.lisp`).
- The scene's glTF extras may give `tags` (`room`, `corridor`, `stair`, `start`) and a
  `weight`, for the generator. Blender exports a scene's custom properties there.
- A material named after a surface (`wall`, `floor`, `ceiling`, `dais`, ...; see "Level
  textures") draws that surface; any other material is flat in its base colour. The
  .glb's own textures and UVs aren't read. Blender's duplicate suffix (`.001`) is ignored
  in every name.

`(attach-block 'shrine container "connector_south" :at point :facing :south)` places a
block so that connector sits at `point`, opening toward `:south`, and returns the block's
doorways as `connector` objects (`connector-name`, `-location`, `-direction`, `-kind`,
`-storey`), all open, for the next block or `(seal-connector container c)`. `place-block`
places one by its origin and quarter turns (`:spawns NIL` leaves its monsters out);
`attach-placement`, `block-world-bounds` and `block-cells` say where a block would go
before placing it. Blocks turn in quarter turns only. Re-saving a `.glb` and running
`tools/hd reset` picks up the new version.

While `build-level` runs (`with-block-batches`), placed pieces don't become entities:
`enter-piece` adds each piece's triangles, turned into world space, to a batch per look
(surface textures and colour), and `flush-block-batches` enters each batch as one
`block-piece`, so a level is a handful of draws instead of hundreds. The greybox shader
works in world space, so the picture is the same; what's lost is Trial's culling of each
box against the view, which costs the GPU a little (0.4 ms on seed 38, 0.7 on seed 11). A piece
placed outside `build-level` is entered on its own as before. `*blocks*` (the read
blocks) outlives reloads, and pieces read before batching existed have no `:mesh`, so
they are entered on their own too; `(clrhash *blocks*)` and a reset re-read them.

## Blueprints

A blueprint, `data/blueprints/<name>.txt`, draws a block top-down in text; `tools/blueprint`
builds it into `data/blocks/<name>.glb` (`tools/blueprint chamber stair` builds those,
`--check` only checks, `--stale` builds only those newer than their `.glb`), and the game builds a block whose blueprint is newer when it
loads it, so after editing one `tools/hd reset` shows it. It builds with the blueprint code loaded in it: after changing src/blueprint.lisp, `tools/hd reload-system` first, or a blueprint using something new fails to build in the game (a runtime error every frame, and an empty level) even though `tools/blueprint` builds it. Errors give `file:line:col`.
`chamber.txt`:

```
; The general-purpose room. Its doorways plug, so it is any 1- to 4-door room.
cells 3 3              ; footprint in cells, west-east then north-south
tags room start        ; for the generator; weight 4 makes it 4 times as likely as 1
weight 4
legend                 ; this file's characters, indented: char action[, action...]
  i spawn imp south

plan 0                 ; storey 0, north up, to the next blank line
#########nnnnnn#########
#......................#
T......................T
#......................#
#......................#
w......................e
w..........ii..........e
w......................e
#......................#
#......................#
T......................T
#......................#
#########ssssss#########
```

A column is 0.5 m wide; a row is 1 m deep, except the first and last, the 0.5 m walls. So
a plan is 8 columns and 4 rows per cell, plus one row: a doorway is 6 columns on a north
or south wall and 3 rows on an east or west one. A narrow doorway is 4 columns, on a north or
south wall only: 2 rows can't be centred on a cell's edge. Nothing inside a block can be thinner
than 1 m north to south. Other header lines: `storeys N` (one `plan K` each, K from 0),
`ceiling H` (inside height of the top storey, default 4; corridors use 3), `material NAME
R G B` (defaults `floor`, `wall`, `ceiling`, `stair`; a material named after a surface in
`*surfaces*` is drawn with its textures, the rest flat in their colour, so a material
still waiting for its texture stands out), `mirror yes` (also builds
`<name>-mirror`, flipped west to east, for pieces a turn can't make: `cell`, `tower`),
`remap FROM TO` (draws material TO wherever the block would draw FROM, built-in pieces
included: `remap wall rock` makes every `#`, door lintel and plug rock, `remap floor
cave-floor` the floor slab; not `lava`), `grid free` (skips the grid checks), `lips` (each doorway
gets a ragged lip of its border wall's material, `door-lips`: jambs and a lintel in `*lip-pieces*`
pieces standing `*lip-depth*` (8 to 22 cm, in `*lip-depth-levels*` steps: a centimetre or two apart, neighbours read as cracks) out of the reveal, each drawn whole in the blueprint (`deco_lip_<free>_<along>_...`) and cut when placed to a depth rolled from where it stands in the world, its wall-thickness axis left out (`sized-lip-piece`, blocks.lisp), so two lips joined in one doorway agree, each overlapping the next by `*lip-overlap*`, and its top corners cut off at 45°, a
prism across the wall `*lip-chamfer*` of the doorway's width along each leg (`chamfer-faces`), drawn only,
flush with the wall's inner face (set back, a sliver of the reveal showed round it as a bright seam; where a plug fills the doorway the two draw the same rock in the same place) and 1 cm past its outer one, so two lips at a join overlap; the rock caves, creeks, lava rivers, ice caves, ice gates and frozen rivers have it, so where a cave meets a built block
the rock steps forward of the masonry instead of meeting it flush on one face), `scatter SET [SHARE
SKIP]` (props along the walls: see "Caves" under `src/props.lisp`), `look NAME FROM TO [FROM TO ...]`
(a look the block may be placed in, drawing material TO for FROM: placed, it rolls one of its looks or
none, evenly, from where it stands, `block-look`, blocks.lisp; the hall's `look marble pillar marble-white
marble marble-black`, white marble pillars and black trim in about half the halls; a pair may name a
glass design too, which its panes then show, `look-design`: the chapel's and treasury's storm lancet) and `dress FEATURE MATERIAL
[NUMBERS]` (below).

**Dressing**: `dress` lines add trim by rule (`dress-plan`, `*dress-features*`), finer than the
plan's 0.5 × 1 m grid and with no need to draw it, along every face of a wall, pillar or lintel
that a plain floor cell looks onto (`dress-floor-p`: an interior cell with nothing standing, sunk
or flowing in it; a `hang` is allowed), a cell with only boxes standing on it (a dais, an altar) for what clears them, the cornice (`low-box-top`), and a doorway's floor on the border for the side wall it runs up against at the block's corner (`edge-door-p`), so trim meets the next block's through a doorway wall to wall. `dress plinth MATERIAL [HEIGHT DEPTH]` (0.3, 0.08) runs
along the foot of the walls, drawn only (`deco`), so the nav grid never sees it, and on over lava, a pit or a ford from its sunk floor (`sunk-floor-depth`), a 45° shore of one too (`shore-faces`); `dress cornice
MATERIAL [HEIGHT DEPTH] [roof]` (0.5, 0.25; `roof` only under the block's roof, never a gallery's slab) under the ceiling, over a doorway whose lintel reaches it,
solid but above every head (it needs a ceiling: the block's, the slab of the storey above or a wall
over the cell; not under a `hang`); both wrap round a pillar's outer corners, and the plinth runs on along a 45° wall the full storey tall
(the wall's wedge again, its diagonal moved the plinth's depth out), and round whatever taller than it stands against one (a statue's plinth). So do a `band` and, under the roof, a `cornice` (both drawn only), the band a gap piece by a tall hanging, put back where none hangs, as on a square wall (`diagonal-hung-p`, `deco_bandgap_wedge_<n>_`). **Debris meets what is drawn only**:
every `deco` piece (a plinth, a lip, a `deco` box; not a lip's 45° corner, `deco_chamfer_`, whose box is twice
it) is filed in `*debris-solids*` (gore.lisp, by 4 m column, `add-debris-solid` from `enter-piece`), and drops,
gibs, shards, sparks and grit ask `debris-solid-at`, so an urn's shards rest on a plinth or against it, not in
it; walking and the nav grid still ignore it. `dress pilasters
MATERIAL [SPACING WIDTH DEPTH OFFSET]` (4, 0.5, 0.2, 0) stand floor to ceiling at OFFSET plus whole
SPACINGs from the block's corner along each wall, solid, never within `*pilaster-torch-reach*`
(1 m) of a torch (which would stand off the pilaster) nor on a wall shorter than the pilaster and
a metre, the plinth wrapped round its foot `*pilaster-base-rise*` (4 cm) taller (it came down in front of
the plinth to the floor), as round a doorway's jambs; `dress band MATERIAL [Y HEIGHT DEPTH]` (4.5, 0.5, 0.2) runs a drawn-only band round the walls from Y up, only where the ceiling is well above it (the high blocks' string course at the storey line; trim there reaches up through an open storey to the roof, `cell-covers-up`; over a hall open past an upper storey, the terrace's and `gallery-steps`', that storey's band runs on all round, and over open water the cornice too: a canal's lintel over its channel, the pool's columns; along a stair the band runs on till a step is level with its top, `flight-clip`; the plinth turns an outer corner only where it runs on round it, not onto a stair or a drop, `plinth-ends-p`, and doesn't run round steps built of `stair` boxes or the platform they climb to, `step-side-p`, nor along a short landing's side that runs on in one plane from its flight's, `landing-side-p`, nor round a box of timber, `wooden-p`, `*unskirted*`: beds stood in stone tubs); `dress coping MATERIAL [HEIGHT DEPTH]` (0.06, 0.5) lays a kerb, drawn only, along every edge of floor over an open cell (a canal's channel): slabs reaching `*kerb-out*` (1 cm) past the edge and `*kerb-down*` down the floor's front, so each has a top and a face, DEPTH into the floor whichever way the edge runs, round the channel's corners and on through a doorway to the block's edge (the canals' grey `stair`); `dress ribs MATERIAL [HEIGHT SPAN CORBEL]` (0.25, 8, 0: with a CORBEL, each end springs from a prism that deep and tall under the rib against its pilaster, cut off at 45°, drawn only: the canals' 0.5; under a 3 m ceiling that leaves the ogre its 2.7 m, which 0.3 didn't) join two pilasters facing each other across
at most SPAN metres of plain floor (or a canal's open channel, which it arches over) under one ceiling with a beam HEIGHT deep, resting on both pilasters (which stop under it) and running on into the walls, the cornice broken round it: ended against the pilasters, a timber rib ran into the carved cornice with nothing under it. Its pieces are named `rib_` (its corbels `deco_chamfer_rib_`), and a theme's `"rib"` draws them (`piece-material`): the maw's has plain dressed undersides, which its wide hoods and pillars, of the same material, don't. A doorway's plug carries what its wall would have shut (`dress-plan`'s PLUG-BOX): the plinth (drawn only), the cornice where the lintel doesn't reach it, and a pilaster where one would stand; sealed, a doorway reads as the wall round it. A window spot counts as wall for the pilasters (`standing-spots`: the metre between two spots carries one for good, one across a spot is its plug's), and a rib rests over spots as over wall, its foot (2.75 m in a 3 m corridor) just above a window's top, so it stays, let into the wall, where a window opens; a doorway's plug pilaster never carries one. Keep a cornice out of
3 m rooms with torches: their flames, from 2.4 m, reach into one at 2.5. Pilasters take 0.2 m of a
passage each side, so check the block (`tools/levelcheck --kit NAME`). The corridors are
`dress plinth stone 0.4 0.1`, `dress pilasters pillar 4 0.5 0.2 2` and `dress ribs beam`: a
pilaster and a rib every 4 m, in the middle of each cell; the rooms add `dress cornice frieze`.

Built-in characters: `#` wall (from the storey's floor to the next storey's, or to the
ceiling; on storey 0 down through the floor slab), `.` floor, space open (no floor slab: a drop to the storey below), `n e s w` a
door-kind doorway, which must be on that side's border, `^` a doorway from the plan below going
on up through this storey (only a `high` doorway is taller than a storey, and the check asks for
`^` over it: no wall or slab here, just a lintel if it stops short of the storey's top), `T` a torch at 2.4 m (on a
border wall it goes just inside the room), and `/` and `\` a 45° wall: always a pair, `//`
or `\\`, a 1 m square cut along the diagonal the character draws, rock on the side whose
neighbours (the cells above and beside the pair) are more wall, floor on the other, and
an error when it can't tell. A staircase of pairs moving 2 columns a row is one straight
45° wall; each pair is a `wedge_` prism of the `wall` material (remapped like walls),
standing on the cell's floor slab. The legend action `diagonal DIR [material] [Y0 Y1]
[SIDE]` (DIR `/` or `\`) is the same with any character and any extent: Y0 Y1 as `box`'s
(default: the cell's floor, a pit's or lava's in one, an `open` cell's slab bottom, to
the top), so besides rock it draws the 45° edges of pits and pools (`diagonal / floor
-0.4 0, lava`: floor on one half, lava filling the other; `, pit` for a dry pit), shelves
(`diagonal / cave-floor 0 0.4`), hanging rock (`diagonal \ rock 3 top`) and drops (`diagonal
/ floor -0.5 0, open`, half a slab). Its solid half is the side whose neighbours are solid
over the whole Y0..Y1 (a wall, a box, the floor slab up to its top, a pit's to its floor;
a diagonal neighbour doesn't count), or SIDE (`ne`, `nw`, `se`, `sw`) for what the
neighbours can't decide, such as a 2 × 2 m diamond column of four pairs with no core.
Combined with `lava`, a full-height diagonal stands in the pit and the lava fills its open
half (the caves' `<` and `>`). A pool's lava box runs under the floor half too, hidden
under it; standing there doesn't burn, since liquid checks look just above the feet. Legend actions: `wall [material]`, `floor [material]` (the cell's floor slab in that
material, `floor ice` for ice; `.` is plain `floor`),
`open`, `box Y0 Y1 [material]` (solid from Y0 to Y1 above the storey's floor; `top` is the
storey's top), `deco Y0 Y1 [material]` (no collision), `hang Y [material]` (solid from Y up to
the top, hung from the ceiling: an aisle's lower ceiling, a beam, an architrave, a gallery's thick floor; unlike a `box` it
is never what a spawn or pickup in the cell stands on, which is the highest `box`; no cornice runs under it, and a string
course runs on along its front), `awning EAVE RIDGE [HEM]` (a tent roof of canvas over every cell drawn with it, whatever their
characters, a rectangle in all: two slopes from RIDGE sagging to EAVE, a strip hanging from there to HEM (0.3 m), its gable ends closed, a
sheet drawn from both sides with nothing in it, on a frame of thin poles, `awning-faces`, `awning-frame`; drawn only; needs `material awning`), `legs Y1 [MATERIAL OUT]` (a thin leg, drawn only, up to Y1 at each corner of the rectangle of cells drawn with it, OUT past it, -0.05: a table's, a bed's), `lean-to DIR HIGH LOW` (a sheet of canvas on poles over a rectangle of cells, open at HIGH and falling to LOW toward DIR, a wall; drawn only), `barrier Y0 Y1` (solid, never drawn), `coals [DEPTH SURFACE]` (lava's pit filled with a campfire's coals), `bookcase DIR [HEIGHT]` (a bookcase facing DIR along the wall behind its cells), `toppled DIR [MATERIAL]` (a table on its side over a rectangle of cells, its top toward DIR), `nudge DX DZ` (the boxes, legs, toppled table and prop of these cells moved off the grid: furniture stood against a wall, clear of its skirting, 0.1 m deep, which runs on behind it), `phantom Y0 Y1 [false]` (an invisible
platform, solid but never drawn, outlined by stars; `false`, the stars alone: src/phantoms.lisp; give its cells `open`, or each
gets a floor slab at the storey's floor), `door KIND`, `stairs DIR Y0 Y1
[material]` (the region of that character climbs toward DIR, in risers of at most 0.45 m),
`lava [DEPTH SURFACE]` (that cell's floor slab sinks to DEPTH below the floor, 0.4 by
default, and lava fills it to SURFACE below, 0.1; it can't touch the border), `pit
[DEPTH]` (the same sunken slab, 0.4 by default and less than the slab's 0.5, with no
lava: a dry dip, under a step so it is walked through), `groove [SURFACE]` (with a `pit` in the
same cell: a dry pit lava may fill in play to SURFACE under the floor, 0.1 by default; its volume is a
`groove_` mesh, `*grooves*`; the arena's, `src/turn.lisp`), `water [Y]` (deep water from the
cell's floor up to Y, `top` for the storey's top, by default `*water-surface*` (0.3 m) under
the next storey's floor; never above the slab over the cell or a doorway's lintel; on the
border only under a water doorway's open channel), `shallow [DEPTH]` (a ford: a pit DEPTH
deep, 0.45 by default, `*shallow-depth*`, holding shallows to `*water-surface*` under the floor,
so 0.15 m of water level with deep water's in the storey below; a liquid of kind `:shallows`,
waded by everything, the player at `:speed` 0.75, and no nav hazard or water cell, so walkers
cross there), `falls Y0 Y1` (a waterfall pouring through these cells from Y1 down to Y0 above
the storey's floor: the sheet hangs across the region's longer side, src/waterfall.lisp), `glass
DESIGN Y0 [MATERIAL]` (a stained-glass window, src/glass.lisp: its region one row, the pane running
along x, or one column, along z (a single cell the way it is longer), exactly its design's width
(`*glass-designs*`), its sill Y0 at least `*glass-min-sill*`; the action fills its cells with
MATERIAL, wall by default, under Y0 and over the pane's top, and the pane stands in the middle of
the wall's thickness; never on the border, where it would look out onto nothing. A thicker wall
holds the pane in one row and opens the rest with `box 0 Y0, box Y1 top`), `torch Y [SKIP]` (left out SKIP percent of the time on a generated level, rolled from where it stands, as a prop's; the canals' `t`)
and `spawn MONSTER FACING [SKIP] [when:COND|COND]`, where `when:` limits it to those settlement
conditions (see "The settlement") and SKIP is a percent chance of no monster (every room
has its guaranteed spawns and two `m spawn ... 30`, or `m` and `M` where it has two kinds of
spawn; a generated level rolls them, the test level leaves them out, and the gallery and
`check-kit` place them all), and MONSTER may be a choice, `imp|knight` (on a generated level only
those of it in the level's pool, and a block with a named spawn the pool has none of is left out,
`block-fits-pool-p`: so the high quarter's `spawn ogre` rooms wait for a level with the ogre; a
choice marked `!`, `acolyte|!rime-hag`, is the block's own, placed whatever the pool and never
barring the block, `native-kind-p`: the ice caves' rime hags), or `any`
(one of `*spawn-pool*` by weight: imp 3, acolyte, knight, harpy, necromancer, ogre, gale wraith,
riftwalker, rime hag and arc votary 1 each, though each level of a run has its own pool, its `:pool`), or `any-ogre` (the pool without those after the dash, `|` between them: a block too
tight for them, as the `cavern` and `balcony` are for the ogre; **a block with lava always spawns
`any-rime-hag`**, never plain `any`), or `boss` (`make-boss`, boss.lisp), picked as the
block is placed (`spawn-choice`, from `*block-random*`, which the generator binds to its
own state; one float draw whatever the weights, so changing a pool's weights never changes the layout,
though adding or removing a kind some block names does). They combine with commas: `I box 0 0.8 dais, spawn acolyte south` stands the
acolyte on the dais. Each connected group of one spawn character
is one monster at its centre, so `ii` centres one on a 1 m spot. `pickup floor` or `pickup
reward` is a spot where a level may put a pickup, one per group like a spawn, on top of a `box` in
the cell or down in its `pit` (`& box 0 0.8 sarcophagus, pickup reward`, `& water, pickup reward` on
the bottom of a pool). `pickup treasure` always holds a found item, never plain (`place-treasure`, loot.lisp, last of all;
`free-pickup-spots` leaves treasure spots out for everything else): the starbridge's island has two. The kit's use `$` and `&`. A floor spot holds a small pickup and must be walked to from a
doorway; a reward spot holds a large one first and may take a jump (up to 1 m), a swim or a
risk. `(check-kit)` reports one that can't be reached. No spots in flooded passages, streams or
on `high-hall`'s perch, which the player can't jump to. `prop NAME [SKIP [Y]]` stands a prop there (Y up, else on the highest box) (src/props.lisp), one per group like a spawn, or for a kind that hangs (an icicle) hangs it from the ceiling; NAME may be a choice, `stones|bones`, rolled from where it stands, all its names hanging or all standing. `cresset Y [SKIP] [DESIGN] [MATERIAL] [flat]`, on a border wall cell, builds a corbel there (`flat`, its slab alone) and stands a fire bowl on it (src/props.lisp's high quarter). `decal NAME Y [SKIP]` lays a decal on the wall nearest the group (src/decals.lisp), its bottom Y up, and `banner WHO Y [SKIP]` hangs a faction's banner or one of the tapestries (`banner maw 3.1 40`: the hall's aisles, the crypt, the vestry, the reliquary's sanctum) from Y (src/banner.lisp), sliding along a square wall up to `*banner-slide*` (0.5 m) to hang wholly on it (`decal-fits-p`; not a statue, relief or god's hanging).
`exit` is where the player leaves the
level (`*level-exits*`, one per group like a spawn, on the storey's floor), which `(check-kit)`
reports if no doorway reaches it. `altar FACING [bare]` is the spellforge's altar (forge-altar.lisp),
one per group, standing on the floor of its cells (or the `box` in them) with its maw toward FACING:
it brings its own body, dais and solids, so the cells are plain floor round it (`A altar south` in
the sanctum, 2.6 by 1.8 m with its pillars, 3.4 by 2.7 with its dais and 5.1 across its floor ring;
the town's `altar south bare` in the temple's vault, and its `obelisk`s, an obelisk standing on the floor of their cells (or the box in them), chained to the block's altar); `cache` is a faction cache's pedestal the same way (`*cache-spots*`, the cache rooms'), and
`captive` and `captor` a prison's or camp's captive and its guards (`*captive-spots*`). Characters with the same
column merge into as few boxes as possible. No two faces may lie in one plane facing one
way, or they flicker: so a wall gets no floor slab under it, and a wall or full-height box
under a floor slab of the storey above stops 0.5 m short, under the slab. A doorway gets `connector_[<kind>_]<side>`,
numbered `_2` and on when a side has several, lower storey first, and its plug; its lintel
and plug are the material of the border wall nearest it (`border-wall`), so an ice gate's ice
doorway is shut with ice-rock and its rock one with rock. A doorway
is the border cells of one kind side by side, whatever their characters, so a river's is
lava cells (`= door river, lava`) between bank cells (`R door river`); its middle lava
width must be lava and the rest bank, so any river doorway meets any other (a stream's is
lava wall to wall, `- door stream, lava`). Wide, it is 14 columns on a north or south face
and 7 rows on an east or west one, centred on a cell boundary.

The kit: corridors `corridor`, `corridor-long`, `corner`, `tee`, `cross`, `dead-end` (a
niche 2 m wide: a 1 m one was too tight for a creature's nav cell, so it never left; no tags,
so the generator leaves it out),
`arch` (beams and torches, the way into a room), `narrow` and `narrowing` (to a narrow
doorway); stairs `stair` (one storey, 1 × 2 cells) and `tower` (a switchback, 2 × 2);
rooms `cell`, `chamber` and its shapes `chamber-octagon` (its corners cut at 45°, a brazier on a dais in the middle) and
`chamber-cross` (four arms off a crossing, solid 4 m blocks in the corners), `apse-hall` (3 × 4, a half-octagon apse at its north
end behind an altar on a dais, benches, no doorway at the apse), `vestry` (2 × 2, narrow doorways only, in opposite cells, between two
stone benches), `reliquary` (a front room with full doorways, a stone screen with two 2 m gaps,
a sanctum behind it with a narrow doorway out: an ogre stops at the screen), `shrine` (dais), `hall` (an arcade of pillars under a marble architrave, timber-ceiled aisles, a coffered, flagged nave sunk a step in its middle inside an inlaid rim, raised north corners; a knight, acolyte, harpy, necromancer or ogre), `crypt`
(sarcophagi), `forge` (a lava channel across it, 3 m: a running jump clears it, kerbed in slabs under stone hoods, with a
bridge and banks to every doorway), `ice-hall` (a sheet of ice ringed by a stone rim, pillars on
the ice), `balcony` (two storeys, a ledge all round over an open floor, and a stair
up to it) and `galleried-hall` (4 × 4, two storeys: a 9 m nave, a gallery 2 m deep with a parapet along each long wall
on pillars, a 3 m bridge across a third of the way along joining them and the two upper doorways, a stair up the
nave's middle to it, the north wall open to the roof for a tall hanging; its stair takes 6 m of floor for its 5 m,
as the kit's `stair` does: in 5 m the walking grid couldn't climb it); `shaft` (3 × 3, four storeys, 19 m: deep water filling the
bottom storey, a ledge all round over it at 5 m, a flight up the west wall to a walkway along the north at 10 m and
one up the east wall to walkways along the south and west at 15 m, each storey's flight on its own wall with the
space over it open for headroom; doorways at all three heights, so the fast way down is a jump into the pool); caves `cave` (wavy 45° walls, an octagonal pillar, an octagonal shelf and
hanging rock, a lava pool against the rock and a dry pit, both with 45° shores), `lava-lake`
(a causeway with 45° edges across lava, a bridge east) and
`cave-passage` (a corridor at 45°, 2 × 2 cells), `grotto` (small, a diamond column),
`cavern` (4 × 3: two pillars, a shelf, hanging rock), `lava-chasm` (a 3 m band of lava, a
running jump or a 45° causeway), `magma-pool` (an island on a causeway) and `deep-cavern` (4 × 4, three storeys,
14 m: a lava pool on the floor, a shelf at 5 m over the east half with a pool of its own, a stair from the shelf across
the drop to a perch at 10 m, an octagonal column floor to roof; each storey has an outline of its own, so the rock
bulges out over the floor below, and its 45° rock over the drop has no floor under its open half, `D` and `E`,
`open_rock` in `tools/cave_plans.py`), and the cave
connectors `cave-bend` and `cave-fork`; and the lava rivers (below): wide `river`,
`river-ford` (bridged, doorways on both banks), `river-bend` and `river-cavern` (a room the
river runs through, bridged), narrow `stream` and `stream-bend` (lava wall to wall, no bank: the only way along is
wading, and it burns), `river-narrows` (wide to narrow: the banks run out and its last cell
is all lava), and the ends `lava-spring`, `lava-sink` and `stream-spring`; most with a mirror;
the water blocks: `pool` (a ledge 2 m wide round deep water filling the storey below, 4
doorways on the ledge), `cistern` (a pool with an underwater doorway at the bottom of its
west wall: the end of a flooded run), the flooded passages `flooded-passage`, `flooded-bend`
and `flooded-tee` (full of water to the roof, swum on one breath, no torches), and the canal:
`canal`, `canal-bend` (mirrored), `canal-ford` (a bridge, doorways onto both banks) and the
end `canal-end` (the banks joined round the channel's head); the creek, a cave river of water
(below), all mirrored but the sump: `creek` (undercut under its west bank, a reward in the
hollow), `creek-bend`, `creek-ford` (shallows over a rock sill, where walkers cross),
`creek-cavern` (a room, a rock arch 0.6 m over the banks that a swimmer passes under),
`creek-narrows` (to a rill), `creek-falls` (three storeys: the river falls a storey over a lip
you can walk across, into a plunge pool, a rock stair down the west bank, a ford below), the
narrow `rill` and `rill-sump` (dives 3 m under the rock), and the ends `creek-spring`,
`rill-spring`, `creek-sink` (the river runs on under the walk joining its banks to a dead end
with a reward) and `creek-sink-sump` (the same to an underwater doorway: a flooded run goes on);
the frozen river (below), the ice caves' own: `frozen-river`, `frozen-ford` (a causeway of snow
across, doorways onto both banks), `frozen-bend`, `frozen-cavern` (a room it runs through, a
snow bridge), `frozen-narrows` (wide to a slide), `frozen-slide` and `frozen-slide-bend` (ice wall
to wall, no bank), and the ends `frozen-spring` (out from under a frozen fall of icicles),
`frozen-sink` (a frozen pool) and `frozen-slide-spring`, all but the sink with a mirror;
and the high quarter (below), for the ogre's leaps: rooms `vault` (the end: a 9 m vault, a
2.5 m terrace and a 5 m walkway with a doorway out at the top), `high-hall` (six pillars the
full 9 m, a 2.5 m dais with no steps, a perch) and `terrace` (climbs a storey, 14 m tall),
and galleries `gallery`, `gallery-corner`, `gallery-steps` (climbs a storey) and
`gallery-chasm` (4 m of lava, a 1.5 m ledge for the player), all 7 m wide.
Rooms built round stained glass (`glass`): `chapel` (3 × 4: a front room with the doorways, a
ashlar facade with a doorway and four lancets, and behind it a nave cut into the rock,
torches lighting the windows from within, a reward on the altar stone) and `outpost` (4 × 4: a
yard behind a broken palisade, crates and a watch platform, an ashlar guardhouse with four leaded
quarry windows onto the yard, the Free Company's banner on its wall, barrels, sacks, bones and a
few decals, and a reward on its table) and `treasury` (3 × 4: an antechamber with
the doorways, then a hall whose long walls each hold two sealed niches behind a pair of lancets,
up in the wall as Hexen's are (the niche's floor is the 1 m sill, its roof the windows' top), a
torch in each niche and a reward on its floor, reached only by breaking the glass and jumping onto
the sill; pilasters between the pairs, a stone plinth, an altar stone on a dais; drawn turned, so the windows stand in 0.5 m walls and the rewards lie within the 2 m a
reward spot may be from walkable floor, `spot-reached-p`; an imp in each niche 30% of the time, by the level's
`:skip-scale`); the augury shrines (`src/augury.lisp`,
tagged only `augury`, placed by the generator), each with two boss lancets and three power windows in
sealed niches or a gallery lit by torches, the room side dark but for lava fire pits, cultists
(`acolyte|necromancer`) at the cult's altar (`cult-altar`, 2 m, candles on its ends) with a reward, and in a niche behind a lancet an imp 30% of
the time: `augury-nave` (3 × 4, a dead end: a narthex, a nave with a
lancet and a power window in each side wall and the third power over the altar), `augury-sanctum` (3 ×
3: a sanctum with a 45° head, two lancets and a power over the altar and a power each side) and
`augury-gallery` (3 × 2: all five in a row behind the altar, a torchlit gallery behind them); the `reliquary`'s screen has a rose
window, and in the town the temple and the barracks are buildings, walled to their 5 m flat roofs
(a plan-1 slab over them, under the 9 m vault) with a 2 m doorway each: the temple has four lancets
in its front onto the plaza and two in its east wall onto the descent's recess, the barracks four
quarry windows onto the plaza and the market. Over run seeds 1 to 30 a level had 3.8 (level
1) to 9.8 windows on average (up to 40), and every settlement 10 (`tools/levelcheck`'s "windows"). The settlement's `town` (8 × 6 cells, two storeys; tagged `town`, never grown into; see "The
settlement"). The run's ends, tagged so growth never picks them: `descent` (the way down) and `arena` (4 × 4
cells, 9 m tall, one doorway on the south, four full-height pillars, the boss, `spawn boss`, at
the north end, a reward spot on a 0.8 m block in each corner by the door, and dry grooves 0.25 m deep
round a plaza in the middle, gaps of 3 m at least between them: west and east a channel 1 m wide with
45° ends that bends toward the middle, north and south a pointed diamond 2 m across (`diagonal` pits
with `groove`); some bosses fill them with lava at half health; see `src/boss.lisp` and `src/turn.lisp`),
and three **lairs by trait**, the same size with the same doorway, also tagged `arena`: `arena-pit` (the
leapers' and chargers': open floor, four pillars pushed into the corners, a broken ring of grooves),
`arena-sanctum` (the casters', which no boss uses now, each caster having a lair of its own: undressed; eight pillars in three rows, one in front of the door, the middle one in a
moat of grooves) and `arena-aerie` (the flyers', now the Storm Wraith's alone, the Harpy Queen having a copy of it, `arena-nest`: a gallery 1.8 m up along the west and east walls with a
stair down from each, and four blocks 1.35 m high, cover from a volley; no grooves). `boss-arena` picks one for a boss's kind:
its kit's `:arena`, a lair of its own where its fight needs one (the Arc Hierophant's `arena-shallows`: four
pools a hand deep, a pillar standing in each, so the cover is where its beam does half again and runs on
through the water; the Winter Crone's `arena-ice`: an ice cave, ice-rock walls cut off in the corners,
snow, three frozen ponds and four diamond columns of ice, no liquid for her rime to miss; the Mother
Root's `arena-hearth`: a rock cave (cut corners, a spur off each side wall, rock hanging from the roof, a cave floor the red roots stand out on) and five fire pits of lava, which its roots never grow into
and its burrowing root stops at; the High Acolyte's `arena-pyre`: open floor to walk out of its
firestorm, four pillars pushed out to the corners, each in a moat of grooves, and its sun wheel cut in
the middle, a ring of grooves in four arcs, all of them lava from its turn, about 45 m²; the Archnecromancer's `arena-crypt`, 5 × 5 cells, the only lair bigger than 4 × 4, where it grave-walks between five biers; `kit-problems`
checks the block exists), else the first of its traits in `*trait-arenas*` (`:flyer`,
`:caster`, `:charger`, the last the ogre's, imp's and knight's), else `arena` (the Rift Lord). The last
level's `:exit` `"arena"` becomes that lair, then `arena` (`level-exit`), and the debug level's boss wing
attaches it; both draw the boss first (`level-boss`, `*drawn-boss*`, which `clear-level` forgets), so the
arena and the boss spawned in it agree.
The stone caves (`cave`, `grotto`, `cavern`, `deep-cavern`, `cave-passage`, `cave-bend`, `cave-fork`,
`lava-lake`, `lava-chasm`, `magma-pool`) are tagged `cave`, and the last three `lava` too. The ice caves have walls of
`ice-rock` and a floor of `snow` (both grip), frozen ponds of slippery ice sunk 0.2 m
(`pit 0.2, floor ice`, 45° shores of snow) and icicles (`box 3 top ice-rock` in octagons,
or diamonds down to 2.2 m in the 3 m corridors), and all their doorways are `ice` (`+ door ice`): `ice-grotto` (a pond
with a diamond column), `ice-lake` (nearly all rink, icicles over it), `ice-sheet` (2 × 3 cells, narrow, its ice flush with the rock, no shore, snow only at the doorways: a blow sends a monster skating into the walls), `ice-cavern` (4 × 3:
pillars, one in a pond, a slippery ice shelf, icicles), `frost-shrine` (octagonal: an acolyte on an octagonal dais of ice, a pond, two columns), `ice-niche` (1 × 1, a monster on ice; what fits behind a gate when nothing bigger
does), and the corridors `ice-passage` (45°), `ice-bend` and `ice-chute` (three cells of
ice, winding 45° at a time). The ice gates, `ice-gate` and `ice-gate-bend` (tagged `corridor ice-gate`), are half
rock cave and half ice cave, with a `door` on the rock side and an `ice` doorway on the
other: rock gives way to ice along a 45° line across the passage, walls and floor alike,
under a drift of snow 0.1 m high with 45° edges (`frost_line`), since a change along a row
or column reads as a slab laid across a cave. Nothing in a cave is a rectangle: the chute
winds, the niche and the shrine are chamfered, hanging ice is octagonal or a diamond
(`hang_diamond`, in the 3 m corridors), and ponds and shelves have 45° edges.
`tools/cave_plans.py` draws every ice block (`POND`, `pond_rock`, `hang_over`,
`hang_diamond`, `frost_line`). The frozen river is the lava river made of ice: a channel of slick
ice sunk 0.4 m (a step, twice a pond's) between 2 m banks of snow, under icicles, with ice-rock
walls and 45° shores (`[ ]`, `diagonal / floor -0.4 0, pit 0.4, floor ice`); its doorways are
`FFFFffffffFFFF` and `FFfffFF` (`F door frozen`, `f door frozen, pit 0.4, floor ice`) and a slide's
`||||||` and `|||`, and its banks open onto the ice caves through `+` ice doorways, so it never
meets lava. It burns nothing: its risk is control. A run along the channel reaches about 12 m/s
and stops only on snow, a bend carries a sliding player into the outer bank's rock (a player on
ice isn't hurt by a wall, but it stops them), and a monster struck on it skates into the rock
and is hurt (see "Impacts"). `ice-hall` is an ordinary dungeon room with an ice
floor, outside all this. Ice never meets lava: `ice-bridge` (the forge frozen, ice up to its
lava channel) has no tags, so the generator leaves it out, until water can fill its channel.
Every piece must let the player walk between all its doorways (drops don't
count), or the generator builds places that are a one-way trip. `(check-kit)` checks it (or,
with no game, `tools/levelcheck --kit`: see "Level sweeps"), for every block or a list of names: it builds each alone (`*level*` `:block`, `*check-block*`)
and reports what's wrong (`block-problems`): ordinary doorways that don't reach each other,
a doorway or bank that leads to no other doorway, a river end that doesn't join both banks,
a monster that can't reach the first doorway, a high block the ogre can't walk between all
its doorways at `*high-body*` (radius 1.0, 2.7 m, step 0.45: its leaps are shortcuts, never
its only way), a pickup spot the player can't get to, a torch with a clear line to the block's lava within
`*torch-lava-reach*` (4.5 m across, 4 m up or down: lava lights its room, and torches over it burnt the room
out; one sealed behind glass, lighting a window, doesn't count, `torches-by-lava`). A block with a stream doorway is checked wading (it can't be crossed dry),
one with an underwater doorway swimming (`*nav-hazards*` `:swim`), the rest dry, so a wide
river's or canal's banks still walk dry; a check starts at a doorway on dry floor. Leave passages at least 1.5 m wide: the nav
grid's 0.5 m cells need a cell centre 0.3 m clear of rock for the player, and a 1 m gap
beside a column had none.

High blocks are at least two storeys (`storeys 2`, plan 1 open but for its walls, 9 m
inside), so whatever a high doorway opens onto has the height. The doorway is 9 m too, so two
joined blocks open floor to ceiling with no wall across the join; it is drawn `H` in its own plan
and `^` in the plan above. Its plug is 9 m as well. The `terrace` and `gallery-steps` are taller
than that (14 m), so their lower doorway has a lintel from 9 m, in `^`'s plan. Their tiers rise 2.5 m, the ogre's highest leap. A pillar the full height is `box 0
top pillar` in plan 0 and `wall pillar` in plan 1 (a wall there has no slab under it, so no
floor-coloured band at 5 m). A stair the ogre can walk is 3 m wide with 1 m treads (6 rows
for 2.5 m), and 2 m of floor before its foot, under a ceiling its head clears a tread up
(the kit's `stair`, rising from under a 3 m doorway, has neither). A tall body's clearance is
a box over 0.9 m above the floor (`*nav-tall-lift*`), so two 0.42 m steps within its 1 m
reach don't block it, but floor beside a flight sees its upper treads as one, so a big body
only gets on a flight head-on. `*high-body*`'s step of 0.45 is stricter than the ogre's 0.9.

Caves are blueprints like the rest: rock is wall characters inside the rectangle (every
`#` is rock under `remap wall rock`), 45° rock is `/` and `\` pairs, or `<` and `>` where it
stands in lava, shelves are `box 0 H cave-floor`, low rock `box H top rock`, dips `pit` or
`lava`, and each has 45° edges through `diagonal` with its heights. Every edge in every cave
block runs at 0° or 45°. Their plans are drawn by `tools/cave_plans.py` (`tools/cave_plans.py
NAME` redraws one, `--check` says which differ), one spec per block: the room's outline as
the first open and first rock column at each row boundary (a line moving 2 columns makes a
diagonal pair), then regions inside it (pools, pits, shelves, hanging rock, causeways),
each with its own pair characters, rock in lava, and doorway strings; the header and legend
stay hand-written in the blueprint, and the tool rewrites the rows after `plan 0`. A spec may
return a plan per storey (`{0: g0, 1: g1}`), and the tool writes each `plan K` in turn: the
creek's do, the water in the lower storey and the banks above. `channel` draws a channel's
outline in both, open above and water below, each 45° pair below rock standing in the water
(`<`, `>`, `diagonal / cave-floor, water`) up to the bank's floor, so the plan-1 cell over it is
plain open and no two faces share a plane; `carve` cuts water into the lower storey alone
(undercuts under a bank, where it reaches the slab and shows no surface); `water_rock` turns a
plan-1 rock pair beside the channel into rock over the water (`(`, `)`: `diagonal / rock 0 top,
open`), with `<` or `>` under it; `creek_door` draws a creek's or rill's doorway in both. A pair
can't tell its side when both outer sides are other diagonals: move it, or give it a SIDE.
So walls and pools are octagonal, not round, floors and ceilings stay flat and terraced,
dips go no deeper than the slab (deeper hollows need the floor
raised round them), their mouths are ordinary doorways on the grid, and each is one room
for lighting: a passage that doubles back inside one block lights through the rock
between, so keep a cave one open space. Shaped pools merge into fewer lava boxes than
stepped ones (seed 11: 23 lava surfaces against 33, 3.0 ms a frame against 4.1, vsync off).
A cave is 80 to 90 boxes and wedges, about four times a chamber: that many solids for collision, but drawn in the level's batches. Keep
shelves clear of doorways: one 0.8 m shelf a column inside a doorway left 0.5 m of floor,
too narrow for the player, and `check-reachable` found whole regions cut off.

To walk the kit: `tools/hd '(progn (setf *level* :gallery) (reload-scene))'` lays every
block out in two rows, corridors and stairs in front, rooms behind, each with one doorway
open toward the spawn and the rest plugged, on ground that stops at each block's walls
(`add-ground`; under a block it would fill its lava pits), and `(game (kit-goto "chamber"))`
stands the player outside one. Upper storeys are only reachable by moving the player there. Every pickup spot holds a pickup
in the gallery, to look them over.

## Generated levels

The main menu's New game builds the first of a run (see "A run" below);
`(setf *level* :generated)` and a reset do too (`generate-level`):
it starts in a block tagged `start` (the player and `*spawn-point*` at its centre, and no
monster spawns within `*start-clearance*`, 16 m, of it: a neighbour's monster looking
through the start room's doorway charged the player the moment the level began;
`*spawn-clearance*` holds the point while the level is built, and the spawn's random
choice is still made, so a seed builds the same level), keeps a frontier of open doorways, and picks one at a time:
from a room it adds a corridor or stair, from a corridor another corridor (less likely the
longer the run, `*corridor-run*`) or a room, by weight, trying each of the block's
doorways of the same kind turned to face it until one fits in free grid cells
(`*generator-storeys*` bounds how high and low). A doorway that meets an open one joins
it, which makes loops; one that runs into another block's wall is plugged. `*generator-rooms*`
(16) is how many rooms it aims for: growth stops when the rooms in and the corridors still open
add up to it, since each open corridor then gets a room (`finish`; no network room, whose arms
would be plugged), and a plug only if no room fits. So a corridor ends in a room wherever one
fits, but it can't be taken back: 2.1 of a level's 35 blocks still lead nowhere. Few rooms have
a `narrow` doorway and a stair has to arrive somewhere, so those take one more corridor piece
when no room fits there, finished in turn. If that leaves the level short, growth goes on from
the rooms' doorways. Every doorway still open at the end is plugged. A level has 16 rooms on
172 of 200 seeds and 17 or 18 on the rest, 4 of them a network's. `*level-seed*` fixes
the run's seed (NIL picks one, see "A run"); `*last-level-seed*` is the last level's, and
`(level-map)` prints its cells a storey at a time. The generator draws from its own random
state, since monsters use `random` as they spawn. `*generator-blocks*` limits the blocks it
uses (NIL: every block with tags). A doorway left opening onto nothing is a bug and logs a
warning. Two doorways that meet share one portal (`drop-portal` removes the other), since
the shader takes only 32.

Networks: a network is the blocks joined through doorways ordinary blocks don't have; each
family is an entry in `*networks*` (its doorway kinds, piece and end tags, and the variables
for its length and how many a level may have). There are six: rivers and creeks, below; high
quarters, galleries and high rooms joined through `high` doorways (`high`, ends `high-end`:
the vault), `*high-length*` (3 to 6) blocks long, `*max-high-networks*` (1) a level; flooded
runs, passages joined through `underwater` doorways (`flooded`, ends `cistern`), a cistern at
each end, `*flooded-length*` (2 to 4 blocks, the first cistern included: short, swum on one
breath), `*max-flooded-networks*` (1); and canals (`canal`, ends `canal-end`),
`*canal-length*` (3 to 6), `*max-canals*` (1); and frozen rivers, the ice caves' river,
through `frozen` and `slide` doorways (`frozen-river`, ends `frozen-end`), `*frozen-length*`
(4 to 7: the ice wing is small), `*max-frozen-rivers*` (1). All grow the same way, with `network` in place
of `river` throughout. A cistern has one underwater doorway, so a run ends at it; one reached
through its ledge starts a run. A block may have doorways of two families (`block-families`:
`creek-sink-sump`'s creek doorway and its underwater one): placed, it is in a network of each,
the one it was reached by or a new one (`place`), and while a family is full (`full-p`) no
block that would start another of it is offered, from an ordinary doorway (`tagged`) or a
network's (`fitting`).
`*level-networks*` holds the last level's (`network-family`, `-pieces`, `-target`, `-ends`),
the log line says how each ended, and `(level-map)` draws a high quarter's blocks as `^`, a
flooded run's as `=`, a canal's as `-` and a frozen river's as `*`. Over 200 seeds, 60% of levels had a canal (4 blocks on
average), 11% a flooded run (3) and 24% a high quarter (4), and a level had 0.8 network arms
end in a plug. The vault, 4 × 4 cells and two storeys, is the high quarter's only end and often
doesn't fit.

Rivers: a river is the blocks joined through `river` and `stream` doorways. The first river
block comes in like any corridor or room, through an ordinary doorway (river pieces are
tagged `river` as well as `corridor` or `room`, ends `river-end` and `room`), and starts a
river with a target length of `*river-length*` blocks (5 to 9) shared by its arms. Its open
river doorways are tried before any other (`next-door`): with pieces until the river has
its length, then only ends (one river doorway and ordinary doorways onward), an end still
tried ahead of a plug when no piece fits, and at the room quota every open arm gets its end.
So an arm ends in an end block, in a join with another river doorway, in another room with
its doorway if no end fits, or, if nothing fits, in a plug, and the dungeon carries on from the ends and the pieces' side doorways. After
`*max-rivers*` (1) rivers, river blocks leave the ordinary choices. `(level-map)` draws
river blocks as `~`. A river's two banks meet only at its
ends and crossings (fords, the cavern's bridge), so ends join both banks; a stream has
no banks, so a river that narrows is waded from there on, and the dungeon past it is
reached through lava. Over 200 seeds, 99% of levels had a river,
of 9 blocks on average.

Creeks: a creek is the lava river's counterpart in water, grown the same way through `creek`
and `rill` doorways (pieces tagged `creek`, ends `creek-end`, all tagged `cave` too),
`*creek-length*` (4 to 8), `*max-creeks*` (1), drawn `%` by `(level-map)`. Every block is two
storeys, the water filling the lower to 0.3 m under the banks (three for `creek-falls`). No
creature swims, so a walker crosses only at a ford's shallows, an arch or round by the dungeon,
while the player swims or jumps the 3 m channel; a rill is swum. From a level's many doorways
some creek block nearly always fits, so weights decide little: at full weight a creek was on
every level, at half on 94%. So a level may have one at all only with `*creek-chance*` (0.6), the
seventh of its `*networks*` entry, rolled from the level's seed on a random state of its own
(`network-barred`); a barred family counts as full. Over run seeds 1 to 100 (300 levels), 56% of
levels have a creek, 6.4 blocks on average (243 arms ending in an end, 93 in a plug), none two;
every doorway could be reached, no ice join was wrong, and the only stranded creatures were
ogres (328, about one a level as before). Flooded runs rose from 11% of levels to 27%, started by
`creek-sink-sump` (seed 16, level 1: sink, `flooded-bend`, `flooded-passage`, `cistern`). On run
seed 17's level 4, two views from the middle of every block, vsync off: creek blocks 6.1 ms of
GPU a frame, the canal's 6.5, the level's 5.9.

Ice: the ice caves are a frozen wing of the caves. Their doorways are all of kind `ice`, so
they join only each other and the ice gates, and a gate's rock side joins only a block tagged
`cave` and not `lava` (`gate-allowed-p`: in `try`, and when two doorways meet face to face),
so the way into the ice is always a rock cave, a gate, then ice. An ice doorway that fits no corridor tries the rooms too
(few blocks have one), the first piece through a gate isn't another gate, and a gate doorway
still open at the room quota gets a room, ice or cave. `check-ice-joins` warns about any join
against the rule after every generated level. Over seeds 1 to 100, 20 levels had an ice gate,
and 29 of their 30 gates led into the ice. The frozen river grows inside the ice wing: its first
piece comes in through an ice doorway like any ice corridor or room, and its banks' doorways lead
on into the ice. Over run seeds 1 to 150, every level of each run (601), 132 levels had an ice
wing and 35 a frozen river, of 4.5 blocks on average (1 to 9), two thirds of its arms (47 of
70) ending in an end block, the rest in a plug. With the creek in the kit too, over run seeds 1
to 60 (240 levels), 46 had an ice wing and 15 a frozen river (4.1 blocks), and none warned. On seed 5's third level a frame at a spot on the river costs what one elsewhere does
(32 to 82 fps there, 32 to 127 at the level's other doorways, vsync off, world frozen). The generator asks every block's tags and weight
thousands of times a level, so `build-level` binds `*block-memo*`, which keeps each
definition `find-block` gives (half a millisecond each, since it checks the files): a level
generated in 5 to 10 s before it, under one after.

**Set pieces** are the rooms a level must have, which growth never picks (tagged `altar`, `augury`,
`cache-room`, `prison`, `camp`, `starbridge`: `*set-piece-tags*`): the spellforge's altar room, the augury shrine, a
cache's room, a captive's prison or camp, the starbridge (`starbridge-pieces`, phantoms.lisp). They go in **as the level grows**, not after: `generate-level`
draws the list first (the altar's `:altar-chance` roll, the shrine, and `level-set-pieces`), each with
FROM, the share of the level's rooms in before it is due, and a least depth (`*set-piece-depth*`, 4,
blocks from the start: the altar 0.25 and 3, the shrine 0.55 and 5, the rest 0.3 and 4). Once due, the
next doorway growth takes that far in (not a network's), and the next corridor it ends in a room, tries
the piece's blocks before its own choice (`try-piece`). A set piece counts as a room (`room-block-p`),
and its other doorways join the frontier, so the level grows on through it; one with a single doorway
is a dead end (the augury nave, each faction's gallery cache room, the prison pit, the camp
stockade). One growth never placed goes on a doorway still open at the end, from FROM of the way to
the deepest. Over run seeds 1 to 60 every set piece went in during growth: the altar 6 blocks in on
average (3 to 16), the shrine 7.8 (5 to 15), prisons, camps and cache rooms 5 to 6 (4 to 9). A level
with one grows differently from there on, so placing them changed every level that has one. The way
down and the boss's arena stay at the deepest doorway once growth is done.

Every level is checked once built (`check-reachable`, after `build-nav-grid`): the
player must be able to walk from the spawn point to every placed block's doorways (both
banks of a river's: `doorway-probes`; a stream's middle, in the lava), on the
nav grid with the player's size and step, wading and swimming where it must (`:swim`) (`nav-reached`, which is both ways, since steps
go up as well as down), and every creature must be able to walk to the spawn point at its
own size and step from a cell its body fits where it lives (`stranded-creatures`, wading
too, as a chase does when there's no dry way, and through deep water: no creature swims,
but one beyond a flooded run or across a canal waits there for the player, who does). Each
doorway or creature that fails logs a warning.

### Themes

A generated level's wings are drawn in **themes**, the same built blocks in another dress, remapping
materials as each block is placed (`*themes*`, blocks.lisp, after the block's own look, `piece-material`):
`:crypt`, the dungeon as its blueprints draw it; `:temple`, ashlar, white marble, coffers and black
marble; `:mine`, banded rock shored with timber over a rough floor; `:ossuary`, a catacomb hewn out of tufa
over grave earth under a cornice of bones; `:wyrm`, the cult of the god of descent, plum slate, its
torches serpent sconces burning green; and `:maw`, the last level's, where the Maw, the hunger at the
bottom of the world that magic comes from, has drunk the offerings' blood into the stone and is eating the
world from its edges. A run's level takes its themes and weights from its depth (`*run-themes*`, run.lisp, laid over
each level by `run-levels`, the settlement's too; `*level-themes*`, a generator setting a save keeps): crypt and temple on level 1, mine and
ossuary with them on 2, the wyrm too on 3, and on 4 crypt, mine, ossuary and wyrm 1 each and the maw 3; off a run it is the crypt alone.

- **Wings.** The first block's theme is drawn from the seed; every doorway carries its block's on
  (`connector-theme`), and the block attached there takes it, except where a wing may start: a room
  entered from a corridor starts another theme `*theme-switch-chance*` (15) percent of the time, a themed
  block entered from an unthemed one `*theme-cave-switch-chance*` (30) (`next-theme`). Every roll is a hash
  of where the block stands (`theme-roll`), so no random state is drawn and a seed builds the same layout
  whatever the themes. Caves, rivers, the ice, the town, the arenas and the set pieces, the gods' rooms
  among them, keep their own materials (`*unthemed-tags*`) but carry the theme on. A plug sealed later is
  drawn in its block's theme. `map-block-theme` (automap.lisp) keeps each block's.
- **Seams.** Where two blocks of different themes meet in a doorway each draws its half of the wall's
  thickness; `frame-theme-seams` (generate.lisp) lays a sill of grey slabs (`*seam-sill*`, 3 cm) across the
  doorway's floor (doors, narrow and high doorways), which hides where the floors change. A frame round the
  doorway was tried and dropped.
- **What a theme lays.** Every built block (not a cave, which has its scatter) has theme spots: the middle
  of each 4 m bay of plain wall, on the floor before it (`theme-spots`, blueprint.lisp, empties
  `theme_<n>`). A theme rolls each from where it is: `*theme-decals*`' share gets a decal (the ossuary's
  burial niches, 45%; the wyrm's wrung holes, 30%, src/decals.lisp), else `*theme-props*`' share a prop on
  the floor (the ossuary's bones, skulls and rubble, 30%); never by a torch (`*theme-decal-clearance*`), the
  block's own decals, props or pickup spots, and a hole never on a relief wall. `*theme-torches*` gives a
  theme's torches their look (lights.lisp's `*torch-looks*`).
- **The wyrm's frieze** runs on round a room: `*looped-textures*` (greybox.lisp) lays its 2 m strip along
  each wall as read from inside the room, each wall moved by its facing (`loop_walls`, `*loop-step*` 1.5 m)
  so the coil meets itself at every inside corner off the 4 m grid. Its cornice (and the maw's) is 1 m tall where its foot
  stays `*cornice-clearance*` (2.95 m) over the floor (`*cornice-heights*`, `taller-cornice-piece`, in
  place of the blueprints' 0.5 m), and a cornice that stops in the open has its end skinned in plain stone
  (`*cornice-ends*`, `cornice-ends`), while an outer corner keeps its carving (an end in the plane of the other piece's carved face is left undrawn, `flush-cornice-ends`, or the two fought). The chamber's floor inside
  its mosaic frame is `spiral`, plain flags but in the wyrm's spiral stair seen from above.
- **The maw** (`art/themes/maw-concept-d-1.png`'s stone, `maw-concept-c-2.png`'s bites): grey-brown blocks
  whose joints run with old blood, darker stone for ceilings, daises and pillars, stairs whose treads are
  the wall's courses (`maw-tread`, a band a course: a step's top takes one, rolled from where it stands, from its
  front edge to its back, `tread-along` and `*tread-textures*`, greybox.lisp; a landing, a box over `*tread-most*`
  (0.9 m) deep that is no step of a flight, shows them stacked in world space, staggered as a wall's; the floor's flags ran across the
  treads, and a flight read as one slope; half-metre slabs on the world grid looked like tiles and missed the
  edges of steps 0.67 m deep; landings and floors paved in stair material, the crypt's aisle, are its floor, a
  theme's `"stair-floor"`), and what the maw keeps of the dungeon in its stone: ashlar facades and the chapel's rock-cut nave of its wall
  (whose underside, a lintel's, is the ceilings' dark stone: lit by a brazier below, it shone), the
  crypt's sarcophagi recoloured with their carving (`maw-sarcophagus-side`, `-lid`), a free-standing pillar's carved
  base and capital the same way, in the pillar's stones' colour (`maw-column-base-skull` and the rest; the plain ones,
  a capital's steps, every top and the cornice's underside `maw-dressed-stone`, the dressed stone recoloured), the hall's old mosaic of the
  Maw on its flags (`maw-medallion`, `-corner`: the medallion's recipe over `data/textures/maw-floor.png`, the corner's by `tools/shift_medallion.py`), flags with bloodied
  joints and gutters where the blueprints lay their inlaid bands; no reliefs (their pictures are carved in the
  dungeon's own stone, and a relief wall rolled plain takes the theme's wall, `piece-material`); crown sconces
  (`*theme-torches*`); the Maw's bites in 20% of its theme spots and its eaten doorways (src/decals.lisp). Its
  cornice is crowns of fangs in panels under a band of runes that glow (`*ember-textures*`), 1 m tall, a
  **fitted texture** (`*fitted-textures*`, greybox.lisp): each piece carries its place along itself (a `uv`
  vertex attribute, `fit-along`, `batch-piece`), stretched to a whole number of `*fit-period*`s and laid up from its own foot (`*fit-foot-scale*`)
  over the stretch of its front that shows (`cornice-fits`: from another cornice's face at an inside corner, its end at
  an outer one), and along a 45° wall the chain of wedges is one stretch along the diagonal, from where it meets
  the straight cornice on either side, so the crowns are whole on every face and break at every corner. Its
  free ends' skins (`cornice-ends`) leave the wedges alone. On a run's level 4, at three times the weight of any other theme there.

To see one: `(setf *level-themes* (list (list :wyrm 1)))`, then `(setf *level* :generated)` and
`tools/hd reset` (a run's level takes its own from `*run-themes*`).

### Level sweeps

`tools/levelcheck` builds levels and blocks with no window: each worker is a plain SBCL process
(`boot.lisp`, so a worktree needs its `.ql` link) with no context, GL, music or sound, no eval
server, settings or saves, so several run at once, beside any game, and in CI. It works because
`build-level` needs no context: what it enters into its container are objects that only load
onto the GPU when a scene is staged. So `build-level-alone` (levelcheck.lisp) builds into a bare
`trial:scene`, and the levels are the game's for those seeds: over run seeds 1 to 10, every level
of each (40), the layout, every count, the creatures and pickups in order and every warning
matched a live game's. **Keep it so: nothing `build-level` calls may need the context**
(`preload`, GL calls, `+main+`'s scene, sounds belong in `setup-scene` or in ticks and render
methods). CI's sweep fails when one does. The level's state is global, so `build-level-alone`
refuses to run in a game: there a sweep still goes through `tools/hd` and `reload-scene`.

```bash
tools/levelcheck                                   # run seeds 1-10, every level of each
tools/levelcheck --runs 1-100 --depths 1,2 --jobs 6
tools/levelcheck --kit                             # check-kit, every block alone
tools/levelcheck --runs 1-30 --json > /tmp/levels.jsonl
tools/levelcheck --runs 1-3 --kit --strict         # what CI runs
```

A run seed is what `*level-seed*` fixes, so `--runs 5` is the run a game started with seed 5
plays. The report is a line per level (seed, rooms, blocks, monsters and elites, pickups, the
health, mana, gold and dust they hold, its networks, the town or boss, seconds), its warnings
under it (`--notes` adds the generator's info lines: networks, the pickup budget, hoards), then
each depth's averages and ranges (the settlement's level apart) and how often each network
appears, and the findings by class. `--json` prints the records instead, one object a line
(`level-report`: also monster and pickup kinds, `stranded` classes, `unreachable` doorways,
`ice_joins`, `attempts`, a `layout` digest that changes when any cell's block does, and
`creature_order` and `pickup_order` digests), for a script to count from. What the checks found
comes from `*last-level-checks*`, which `build-level` keeps, not from the warnings' text.
`--strict` exits 1 on a worker error, a kit problem, a doorway the player can't walk to, a
stranded creature other than an ogre (they are expected: see "The ogre"), an ice gate joined
wrong, a doorway opening onto nothing, a doorway a rooted creature's body cuts off (`rooted-blocks`,
kit.lisp: the doorways reached again with `*nav-bodies*` bound to every `rooted-p` creature's disc;
`blocked_by_rooted`), or a level kept after `*max-level-attempts*` seeds; other
warnings are reported only.

Use it for every sweep over seeds: the figures in this file (rooms, monsters and pickups per
level, how often each network appears and how its arms end, stranded creatures, the exit and
arena always reachable), pickup and loot budgets, `--kit` after changing blueprints or
`block-problems`, and a sweep of 50 to 100 runs before merging generator or kit work. A worker
takes about 10 s to load the game, then 0.3 to 2 s a level (1.1 on average over 40; the town's
level is the quickest); `--jobs` (4 by default) splits the runs between workers, about 430 MB
each. Run seeds 1 to 10 take 24 s with 4 workers, against 80 s through `reload-scene` in a live
game; `--kit` takes 5 s for 143 blocks. The driver first builds stale blueprints
(`tools/blueprint --stale`), so workers never write blocks (`*build-blocks*` is NIL in them); and
when the fasls are older than the sources it starts one worker and lets it compile before the
others, which would otherwise write the same fasls at once. From Lisp, in a process with no game:
`(sweep-levels :runs '(1 2) :depths '(1))` and `(kit-report)` return the records as hash tables.

## A run

A run is the generated levels of `*run-levels*` (`src/run.lisp`) one after another: 16, 19 and 22
rooms. Each entry says how many rooms the generator aims for (over `*generator-rooms*`,
`level-settings`) and which block it puts on the doorway furthest from the start (`:exit`, a name or
a list tried in order): the `descent` on levels 1 and 2, the boss's arena, its lair by trait, on level 3 (see
`src/boss.lisp`), whose boss ends the run. `run-levels` puts the settlement's level
(`*settlement-level*`) among them at depth 2 or 3, so a run is 4 levels and the ones from there on
are a depth further down (see "The settlement"); everything that asks about a depth goes through
`run-levels`, `run-length` and `run-level-property`. The settlement's level is as hard as the level
after it, whose keys it takes. The kit is the same on each, but the monsters get
harder going down, by keys in each entry (none are flat stat multipliers):

- built into the level (`level-settings` sets their variables for the generator, so a save keeps
  them, through `*level-setting-keys*`): `:pool`, what `any` picks from (`*spawn-pool*`: no ogre,
  wraith, riftwalker or arc votary on level 1, and more heavy monsters on level 3; leave a kind out rather than give it 0),
  which also limits named spawns: a choice keeps the kinds in the pool, and a block naming only kinds
  outside it isn't used (`block-fits-pool-p`; on level 1 the high quarter's rooms, which spawn ogres,
  and so the whole high quarter; the log says which),
  `:skip-scale`, which scales the chance of an empty `spawn ... 30` (`*spawn-skip-scale*`: 1, 0.75,
  0.5), and `:elite-chance` (0, 0.12, 0.2; see `src/elite.lisp`);
- asked in play (`depth-scale`, 1 off a generated level, from the entry the level in play was built
  from, `*level-entry*`, never `run-levels` again, so a changed `*settlement-override*` or
  `*run-levels*` doesn't change a level already built): `:sight` and `:hearing` scale
  `*sight-range*` and `*hearing-range*` in `sees-target-p`, `:alert` the hunt's `alert-time`,
  `:pause` the pause after an attack, `:cooldown` the necromancer's, wraith's, riftwalker's and
  acolyte's abilities, the knight's charge and the ogre's leap (not the boss's powers). 1, 1.15 and 1.3 the sight; pauses 1, 0.85 and 0.7.
  `:abilities` names the abilities a level's monsters may use beyond their first (`level-ability-p`):
  none on level 1, the acolyte's `:firestorm`, the pack imp's `:flank-leap` (see "The imp") and the
  rime hag's `:rime-field` (her shards lay rime) and the knight's `:shield-charge` (see "The knight") on levels 2 and 3
  (and so in the settlement), and her `:blizzard` and the
  arc votary's `:static-recoil` on level 3 (and in the settlement when it is at depth 3).

Each level's `:loot` says what weapons and runes it hands out (see `src/loot.lisp`). Pickups stay
budgeted per monster, so more monsters bring more, and an elite counts as one. `*run-depth*` is the level the player is on, from 1,
and `*run-seed*` the run's seed: `(level-seed run-seed depth attempt)` gives each level's, the first
try at level 1 being the run seed itself, so `*level-seed*` still reproduces a level 1 and a whole
run. A reset on a generated level rebuilds the same level, since the run keeps its seed; a new one
needs `(setf *run-seed* NIL)` first, and a run with a save (`*run-save*`) keeps its seed whatever
`*level-seed*` says (`current-run-seed`), or its save would stop restoring: start another with New game.

The way down is the `descent` block (1 × 2 cells, two storeys: a doorway at the top, a flight down,
a landing in front of a painted arch, its stair going on into the dark; see "Level textures"). It is tagged only `descent`, so growth never picks it; `generate-level`
puts its `:exit` on the deepest doorway still open when growth stops, by blocks from the start
(`door-depth`, since there is no nav grid yet), just before the rest are plugged. After it, with the level's
`:altar-chance` (1 on level 1, 0.4 below), the `shrine-altar` (`*altar-block*`: a 2 × 2 sanctum, a
spellforge altar on a 0.9 m slab, four doorways, tagged only `altar`) goes in as the level grows, a set
piece from a quarter of its rooms on and at least 3 blocks in (see "Set pieces" under "Generated
levels"). The town (another branch) has the run's own altar. Then `build-level` asks
`level-needs-rebuilding-p`, which says why the level won't do: `level-goal-reached-p` (an exit, or
else the arena's doorway, wading and swimming where they must) failing, the settlement's wing too
small, or, at an `:altar-chance` of 1, no altar the player can walk up to (`altar-reached-p`, the
floor round its stone in reach of `near-altar-p`). Then it empties the scene (`clear`) and tries
the next seed, up to `*max-level-attempts*`; a loaded level is never retried, its seed having
passed. So the first level always has a spellforge: over run seeds 1 to 100 its altar fit, and could
be reached, on the first seed every time. A level whose entry says `:augury` gets an augury shrine
foretelling the boss (`src/augury.lisp`), a set piece too, checked as the altar is.
`level-settings` and the seed are what a save keeps, so a save needs only the level it's on.

Standing on the landing (`at-level-exit-p`: within `*exit-reach*` across and `*exit-height*` of its
floor, which leaves out the stair's last step and the room next door) runs `descend`. It adds a
`level-record` to the player's `level-records` (monsters, slain, blocks, explored, seed), keeps
`carried-state` (`*carried-slots*`: **a new slot that should survive the stairs needs adding there**,
as well as to `saved-slots`; what the player knows, the hotbar, the slot in hand and the
enchantments are there), and rebuilds through `load-level`; `setup-scene` lays that state over
the fresh player. It is one-way: the old level goes with its scene, along with anything in flight. No
key or clearing is needed. `run-totals` adds the records to the level in play, for the death screen.
On arriving, `level-banner` (hud.lisp) says "Level 2 of 3" for `*level-banner-time*` seconds of play,
and the automap labels a revealed exit "Stairs down" (`exit-label`), over the exit's point rather than its
block's middle (`label-point`: the town's is in a recess off the plaza). `tools/hd status` gives the level
and the exit's position. To go down at once: `(game (v<- (feet *player*) (car (aref *level-exits* 0))))`;
to walk the stair, stand at the `descent` connector in `*level-doorways*` and hold W.

Over seeds 1 to 200 at each size, every exit fit on the first seed and could be reached, and the
rooms always reached their target (16.1, 19.1, 22.1 on average; 16 to 18 at the lowest size, 22 to 24
at the highest). Monsters: 15.9 (11 to 21), 19.2 (13 to 27) and 22.7 (16 to 29), so about 58 a run
(an older count: over run seeds 1 to 20, `*creatures*` held 33.0, 42.3 and 54.3 after the depth
scaling, against 31.9, 40.3 and 48.9 before it, with 10% elites on level 2 and 19% on level 3;
all before imp packs, which add a quarter or so);
pickups 13.2, 15.7, 18.3 (before imp packs and the pickups' rebalance: see `src/pickups.lisp`). A level takes 0.4 to 0.5 s to build, 0.8 s at most. Over seeds 1 to 100 on
levels 1 and 2 the walk to the exit is 136 m on average against 143 m for the level's longest walk,
with a median at 99.6% of it and the lowest tenth under 81%: blocks from the start are a good stand-in.
It can be close in a straight line (20 m away, but a 91 m walk). 6 of those 200 exits lie behind a
flooded run, so the only way there is a swim. Frames (seed 12345, 12 spots, frozen, vsync off) cost
5.9 ms on level 1, 6.4 on 2 and 6.1 on 3: the lamps sent decide the cost, not the level's size.
Over run seeds 1 to 100, level 3's arena fit on the first seed every time and could be reached, the
level building in 1.8 s on average through `reload-scene` (2.4 s at most). It can lie close to the
start in a straight line (seed 27: 6.7 m, a storey up), so the boss's spawn ignores the start's
clearance. Bosses (before the riftwalker joined `*boss-kinds*`, which changed every seed's draw):
necromancer 20, gale wraith 19, knight 17, ogre 12, imp 11, acolyte 11, harpy 10.

Controls (the defaults, which Settings → Controls rebinds; `src/input.lisp`): click the window
to capture the mouse, Esc to pause (release the mouse, open the pause menu) and Esc again to
resume. WASD, Shift to run,
Space to jump, C or Ctrl to crouch (in water: W swims where you look, Space up, C or Ctrl
down; swim into a ledge at the surface to climb out), 1 to 9 for what the hotbar holds (at the
start 1 the sword, 2 the fire bolt, 3 heal; whatever is found goes on the next free key), the mouse wheel to change the
quickslot's potion or consumable, left click to attack (swing, thrust, or cast the spell in hand; a stamina or mana
spell held overcharges, a beam held keeps on), right button with the casting hands to cast the slot's
off-hand rune (held for Absorb Projectiles), right button
held to raise the shield (a left click while it's up bashes) or, with the spear, pressed to sweep
with the haft (the spear's thrust counters a leap or dive it meets) or, with the maul, pressed to
shake the floor (its left button held charges the blow, let go strikes), Q to use the
quickslot (drink a potion, read a Scroll of Tornado, throw a wildfire flask), I for the inventory (everything lives in the bag; drag a weapon or rune onto 1-9, a rune onto
a rune slot's corner for its off hand, or a potion, scroll or flask onto Q, to bind a key; see `src/inventory.lisp`), M for the automap (see `src/map-view.lisp`), F12 for a screenshot (there is no key to save or
load: a run saves itself, see `src/save.lisp`), and E to talk to the
townsperson looked at (see "The settlement") or, at an altar, to open the spellforge (see
`src/forge.lisp`).

To test combat without the mouse (the hall's monsters below need
`(setf *debug-hall-monsters* t)` and a fresh debug level): `tools/hd '(game (player-cast *player* (quote bolt)))'`
starts a cast, and the bolt leaves from the player's view `*cast-release*` (0.2 s) later,
on the hands' release frame; `(select-weapon *player* :1)` then `(player-attack *player*)` swings the sword (the blow lands
0.23 s in; stand within 2 m of the imp, facing it), and with `:3` thrusts the spear (0.24 s in, within 3.5 m); `(setf (block-raise *player*) 1.0)` under hit-stop
shows the raised shield, and with it raised `(player-attack *player*)` bashes (`block-held`
is what the right button sets; without it the shield comes down again once the world runs); with
the spear (`:3`), the imp 5 m in front with `(setf (alert imp) 10.0 (idle-timer imp) 0.0
(leap-cooldown imp) 0.0)` crouches and pounces, and `(player-attack *player*)` 0.4 s later meets it
in the air (`charging-p` is true while it flies), and `(player-press *player* :mouse-right)` sweeps; `(hurt (aref *creatures* 0) 0)` triggers a hit reaction and a spray of blood (100 kills, and tears an imp apart; `:from point` aims the spray); to look at one death
frame, `(setf *hit-stop* 1000.0)` freezes the world and `(setf (dead imp) 0.35)` shows the
frame at that time; likewise `(setf (brain imp) :attacking (attack-time imp) 0.6)` shows an
attack frame (the blow lands 0.5 s in), and `(setf (alert imp) 6.0)` sets an imp hunting (the acolyte on the platform the same way);
`tools/hd status` shows mana, stamina and each creature's health. On a generated level,
`(game (hurt-player *player* 1000 (feet *player*) :by (aref *creatures* 0)))` kills the player, and the death screen follows. The knight stands by the west
pillars; a bolt at its front comes back at the player, one at its back hurts it, and
`(setf (brace knight) 0.25)` (impact) or `0.1` (brace) under hit-stop shows a block frame;
"The knight" says how to see its shield charge.
The harpy hovers over the hall's south-east, by the east doorway: `(setf (alert harpy) 6.0)`
sets it hunting, and `(dive-left harpy)` is non-NIL while it dives (hurt it then to down it).
The ogre stands in the hall's east: `(setf *leap-debug* t)` and `(setf (alert ogre) 30.0)` with
the player 4 to 12 m from it, and the log says where it leaps and what the shockwave hits;
`(airborne ogre)` is true in the air, and `*hit-stop*` 1000 then freezes it there.
The gale wraith floats at the back of the hall, east of the necromancer: `(setf (alert wraith) 30.0)`
with the player in its sight sets it casting, `(casting-tempest-p wraith)` is true until the
release, and a `(setf (stagger wraith) 0.3)` with `(stop-walking wraith 0.2)` is the flinch that breaks
it. `(cycle-quickslot *player* 1)` then `(use-quickslot *player*)` reads a Scroll of Tornado, and
`(whirl *player*)` is the vortex holding them. Right after several level builds in a row, time
runs fast for a few seconds as Trial's fixed step catches up, so a vortex's age is no measure then.
`(issue (scene +main+) 'mouse-scroll :delta -1.0 :pos (vec2 0 0))` inside `(game ...)` turns
the wheel one notch down (the next kind into the quickslot).

## The settlement

Once a run, at depth 2 or 3 (`settlement-depth`, from the run's seed; `*settlement-depths*`), a
level is grown from the town (`data/blueprints/town.txt`) instead of a start block: `generate-level`'s
`:core`, placed first with its townsfolk and monsters, the player arriving at its `arrive` point.
The town counts as a room for the generator (`room-block-p`), so its two gates (west and east)
grow corridors into a small wing, the undercroft: `*settlement-level*` asks for 6 rooms, the town
included, with no networks and crypts, cells and corridors only (`:settings`, laid over the level's
generator settings by `level-settings`), and `level-needs-rebuilding-p` tries another seed when the
wing has fewer than `:min-wing` rooms (`*last-wing-rooms*`). The way on is the town's own `exit`,
at the back of the recess north of the plaza, before a painted `descent-arch`, lit by a torch on each
side wall in front of the landing: unlit, the recess read as a dark gap and was missed. The player
arrives in the plaza facing it, 11 m off. Over run seeds 21 to
32 the wing had 5 to 7 rooms and 10 to 19 monsters, and no level warned.

`make-settlement` draws its faction, condition and name from the level's seed when it is built
(`*settlement-override*`, as `'(:depth 1 :faction :deepwardens :condition :besieged)`, fixes them for
testing; reloading run.lisp clears it). The faction (`*factions*`) decides the watch's rule, which
crimes count, prices and whether its guards take bribes:

| Faction | Rule | Crimes | Cheap | Bribable |
| --- | --- | --- | --- | --- |
| `:ashen-temple` | no spell cast in town (`player-cast`) | rule, assault, murder | healing, mana | no |
| `:deepwardens` | no sword, spear or maul drawn (a weapon the bag holds, `template-item-p`) in the `market` and `temple` zones (`check-drawn-blade`) | rule, assault, murder | training | no |
| `:free-company` | none | murder | goods (and a random extra in stock) | yes |

The player learns it on arriving: the level banner names the town and who holds it ("Level 2 of 4:
Cinderhold, held by the Deepwardens", `level-banner-text`), and the message line gives the watch's
rule for `*arrival-message-time*` (`announce-settlement`, hud.lisp, from `setup-scene`), or, sacked,
that the watch is dead. A guard's greeting names the faction too (its `*townsfolk-greetings*` are
format strings), and its panel shows the rule.

The condition (`*conditions*`, weights 3, 2, 1) decides who is there, through the blueprint's npc
and spawn conditions (`condition-excluded-p`, which rolls whatever the condition, so a seed builds
the same level): **thriving**, everyone; **besieged**, everyone but some commoners, and the wing
raids the gates; **sacked**, no watch, a few survivors, each service there half the time, monsters
from the pool in the streets and loot on the town's four `pickup` spots (`place-settlement-pickups`).

**Townsfolk** (`townsfolk`, a creature: `commoner`, `shopkeeper`, `priest`, `trainer`,
`quest-giver`, `guard`). Those who only stand at their posts to be talked to (the shopkeeper, priest
and quest-giver) are one front-facing picture each: a billboard whose atlas has one view
shows it from every side. Those who walk about or fight, the guard, the commoners (a `townsman` and a
`townswoman`) and the trainer, have a monster's full set (`define-townsfolk-set`, `*townsfolk-sets*`, by sprite
name; the roles' numbers and step sounds are their templates', `define-monster`, over the
`townsfolk` class's initforms): a turnaround, a walk, a flinch, a death to a corpse and, for the guard, a spear thrust, for the
trainer a two-handed chop with its wooden sword, the
guard's one set recoloured per faction (`guard-<faction>`). Guards step in armour, commoners and the trainer lightly;
none of them has a voice. They keep to their posts (`wander-radius` 0; a commoner 3 m, a guard 0.5, standing
`*guard-pause*`, 4 to 9 s, between steps, `pause-range`; idle there it turns to `post-facing`, its
placed way or, for a guard within `*forge-watch-reach*` of a bound forge, the forge, before it strolls again):
drawn off by a fight, a push or a raid, one walks home once it stops hunting, from up to 80 m (its
`wander` method: `nav-path-to` its `home` once more than its radius and `*post-reach*` away; plain
`plan-wander` looks only a few metres round and never got home), and there turns back to its
`post-yaw`, the way it was placed. A quarter's own guard fights a monster only in its quarter's zone
or within `*quarter-leash*` (6 m) of its post (`keeps-target-p`; the player it was set against, and
the watch's guards, `*town-leash*`, 20 m), so in a siege each quarter holds its own. And while calm (`calm-p`, not `provoked`) never notice the player, even if they could fight
(`attacker-p`). `place-npc` makes one from a blueprint's npc by role (`*roles*`: class and sprite,
the guard's per faction), with a name and greeting from `*townsfolk-names*` and
`*townsfolk-greetings*`. They aren't monsters (`monster-p`): no kill gold, not counted by
`run-summary` or `scatter-pickups`.

**E** (`player-interact`) uses what `interact-target` gives: the nearest `interactable-p`
townsperson within `*interact-reach*` and `*interact-arc*` (`looked-at-creature`, the sword's
test), else `:altar` at an altar (`near-altar-p`, forge.lisp), whose `interact` opens the
spellforge; the director keeps `*interact-prompt*` ("[E] Talk to ...", "[E] Spellforge").
Talking (`start-talk`) sets `*game-state*` `:talk` and puts up a `dialogue-panel`; Esc or Leave
ends it (a guard asking a fine has no Leave, and Esc there refuses it, `escape-talk`). A click acts and sets `*menu-refresh*`, which makes the menu controller build the panel
again (an Alloy panel lays itself out once). The panel is as wide as its title and its widest button's
label measure (`*dialogue-widths*`, 760 to 1100), its prose wrapped to that in the menu font
(`prose-lines`, `wrap-to-width`), and its buttons 40 high (`panel-row-height`), not a menu's 48: a
shopkeeper the player stands well with offers nine under four rows of text, which ran off a 720-row
screen. `tools/dialogue_text.sh` checks every talk in each faction's town in each condition (every
townsperson, page, standing step, watch state and note, every quest in every state;
`tools/dialogue_text.lisp`, about 33,000 states in two minutes) with `menu-text-problems` and
`menu-layout-problems`. Services refuse while the watch is hostile or once the
player has sacked the town (`refusing-p`):

- **Shopkeeper**: buys and sells `*shop-goods*` (health and mana potions, wildfire flasks and Scrolls
  of Tornado, `src/flask.lisp`; the stock, 1 + depth of each, at most `*shop-stock-limits*` (one
  scroll), is on the settlement), selling at `*sell-share*`, on a page of its own (`*talk-page*`
  `:sell`: with four goods, a buy and a sell row each ran the panel off a 720-row screen). A page of its own (`*talk-page*` `:glyphs`,
  `show-talk-page`) sells every glyph whose effect the player doesn't know (`shop-glyphs`, `buy-glyph`,
  `price :glyph`, priced as goods): bought, it is learnt at once (`learn-glyph`), so it takes no room
  and needs no stock. Dead, its stall can be searched (`loot-item`) for its goods.
- **Priest**: heals and restores mana to full, a fee per point, and blesses (`blessed`, a player
  slot: `*bless-time*` seconds of play in which blows do `*bless-scale*`, `blessing-scale` in
  `hurt-player`; carried down the stairs). Its button says what it does, and while it lasts the
  HUD shows it among the status icons (`src/status-icons.lisp`), a gold cross with the seconds left.
- **Trainer**: raises the player's `max-health`, `max-mana` and `max-stamina` (player slots that
  replaced the globals, which are now their starting values), `*training-steps*` at a time,
  `*training-limit*` steps each, each dearer by `*training-step-cost*`.
- **Quest-giver**: one quest into the wing, drawn the first time asked (`ensure-quest`): bring back
  the relic (a `quest-pickup` on the wing's furthest free spot, placed before the glyphs so they
  can't take the wing's last ones, hidden until the quest is taken; touched, it goes into the bag
  as the `:relic` item, the reliquary, and the claim takes it back out),
  a bounty on the wing's commonest monster (`bounty-target`, progress counted from the dead), or,
  besieged, hold the gates through `*gate-raids*` raids, or until the siege is broken (below),
  which counts as held. Claimed back in town for gold and
  `*quest-reputation*`.

`price` is `*base-prices*`, `*price-depth-step*` dearer per depth, by the faction's multiplier and
`(1 - standing / 400)`. **Gold** is the bag's `:gold` item, in stacks of 999 (`gold` is its total,
`kind-total`; `spend` takes it with `take-item`, and a sale or a quest's reward needs `item-room`
for its coins, or is refused). It comes from `:gold` pickups, which
`place-gold` scatters on the spots health, mana, the relic and the glyphs left (`*gold-per-monster*`,
on at most `*gold-spot-share*` of them but one at least, since arcane dust comes after and its piles
grow to fill fewer spots), in piles of `*gold-pile*` coins (`pickup-count`, as dust's; bigger where its
share of spots is too few, so a level gets its whole budget: 200 to 370; `gold-coins` scales a
pile as it is placed), and from kills (each template's `:gold`, else `*kill-gold-default*`; straight into the bag through
`creature-died`), both `*gold-depth-step*` more per depth (`gold-scale`). A pile (gold's or dust's)
the bag can't hold all of leaves a pile of the rest, and kill gold that doesn't fit falls where the
monster died (`drop-loot`, kept in a save's `:drops` with its count). An older save's purse, a
player slot of its own, comes back through `(setf gold)` into the bag. **Reputation** (`reputation`, a plist by faction,
-100 to 100) moves prices, greetings and the watch's patience (`*patient-reputation*`).

**Deeds** (`*deeds*`, `do-deed`, settlement.lisp) are the only way standing moves: each is a row
with its standing and whether it is done once a run (`:once`), once per key (`:keyed`: a raid's
number, a victim) or every time (`:repeat`, losses only: a crime, `*crime-standing*` 4 a point of its
weight). The player's `deeds` is the ledger, `(id faction key)` newest first, carried down the
stairs and saved; `deed-done-p` asks it, `deed-summary` tells it on the death and victory screens
(`standing-stat-lines`, menu.lisp), and the inventory panel shows each standing (`standing-text`).
**No kill, raid, purchase, sale, fine or bribe gains standing by itself**, and nothing summoned
ever counts: a necromancer raises skeletons from the same bones for as long as it lives, so
`raid-pool` leaves them out (they kept a siege from ever breaking) and `slain-by-player` (a
creature slot, set by `creature-died` with the player as BY) is never set on one. The deeds now:
the quest claimed (+15), a raid beaten off with one of its raiders the player's (+3 each), the siege
broken with half the wing's dead raiders the player's (`broke-siege-p`, +15), and as the player
takes the stairs (`settle-departure`, from `descend`, told on arriving, `*arrival-note*`): the rule
kept, with a watch with a rule and no crime counted (`settlement-crimes`, +5), the gate quest left
with the siege unbroken (−15) or another job left undone (−5). Losses: crimes, a murder (−10 more,
per victim, whether the watch counts it or not) and sacking (−100). `noting-standing` says each
change after the message it came with ("The watch: ... (the Deepwardens -4)"). **Steps**
(`standing-step`, `*standing-steps*`): hated (−50 and under) gets only the shop, at
`*hated-markup*` (`refusing-p`); distrusted (−49 to −15) no warning before a fine and no blessing
(`blessing-refused-p`); trusted (15) the faction's boon, once (`boon-ready-p`): the Ashen Temple
blesses free, the Free Company's back room sells one found item (`back-room-item`, from the seed,
`*back-room-price*`), and the Deepwardens mark the next level's way down on the automap
(`:wardens-map` keyed by its depth, `mark-way-down` on arrival); honoured (50) the faction's best
service free once (`:honoured-gift`, keyed by faction: the Temple's full restore, the Wardens'
training step, a good from the Company).

**The contested town.** Every town has all three factions: each keeps a quarter, its keeper's
(`*quarters*`: the priest the Ashen Temple's temple, the trainer the Deepwardens' yard, the
shopkeeper the Free Company's market), and the faction drawn holds the watch: the quest-giver, every
guard and the commoners (`npc-faction`, set as `place-npc` makes them, the townsperson's
`townsfolk-faction`, which `allegiance` answers). So mana restored is the Temple's, maxima the
Wardens', goods and glyphs the Company's, and whom to stand well with is a build's choice. What the
watch decides stays the watch's (the rule, the crimes, fines, bribes, the town's price multipliers);
what a keeper does goes by the player's standing with its own faction: prices (`price`'s SELLER,
`seller-faction`, the one talked to), refusals, the boons, and the panel's "Standing with ..." row.
The E prompt names a keeper's faction, and a guard's whose it is: "Talk to the guard (yard, the
Deepwardens' quarter)", "(the watch, the Ashen Temple)", or off the settlement its faction.
**Whose each part is shows**: each quarter hangs its faction's banners and the watch its own over both
gates and on the barracks' front (`src/banner.lisp`: a blueprint's `banner WHO Y`, WHO a quarter's
name or `watch`, or a tapestry's, and an optional SKIP as a prop's, hangs a `banner` from Y on the wall nearest its cells, a sprite lit like the
monsters that never turns, from `data/sprites/banner/<faction>`, the Temple's censer and sun of cinders,
the Wardens' lantern and key, the Company's halved shield and coin); the temple's lancets are all the
Temple's, and two of the barracks' windows are the watch's, a `watch-window` slot given the holding
faction's design as the town is placed (`watch-designs`, as the augury's slots are: `watch-ash`,
`watch-warden` or `company`); walking into a quarter's zone puts its line up for
`*zone-message-time*` ("The temple, the Ashen Temple's quarter: healing and mana", `*quarters*`' sixth
element), and back onto the plaza "Cinderhold, held by the Deepwardens" (`update-town-part`, from
the director, silent on arriving); the automap labels each quarter in its faction's colour
(`*faction-map-colors*`) and the plaza with the watch's; and the inventory panel says who holds the
town and marks the watch among the standings. The yard has a zone of its own (`zone yard`), and
the barracks one for the automap's watch label (`zone barracks`, the plaza to `town-part`). **Crimes have two sides**: a blow at or a killing of one of a
quarter's people is the watch's crime if its rule counts it, and its own faction's loss whoever
holds the watch (`wrong-quarter`, the same `*crime-standing*` a point of weight; a murder's deed goes
to the victim's faction). **Rivals** (`:rivals` in `*factions*`): the Free Company against the
Temple and the Deepwardens; every gain costs each rival `*rival-share*` (half) of it (`do-deed`), so
the player can't stand well with all three. `noting-standing` notes every faction a change moved
("(the Ashen Temple -8, the Deepwardens -8)", `standing-changes`).

**Each quarter has a guard of its own** (the blueprint's `temple-guard`, `yard-guard` and
`market-guard`, thriving and besieged only; `*quarters*` names each quarter's keeper and guard
roles), in its faction's tabard. A quarter's guard of the watch's faction is the watch's; the
others are not (`watch-p`): `settlement-guards` (fines, the watch turning hostile, raids with no
quarter, sacking) is the watch's alone. A crime against a quarter not the watch's turns its guards
on the player (`provoke-quarter`), and they go back to their posts once they lose the player and
the faction doesn't hate them (`cool-quarters`, from the director). **Forks in town**, each a deed
or two:
- **The quarters' jobs** (`*jobs*`, settlement.lisp; the keeper's "Work" page, `work-buttons`):
  each harms the faction's rival. The Company's keeper wants the Temple's offering lifted from its
  dais, the Wardens' the Company's ledger from its counter, the Temple's the Company's contraband
  found in the wing. Each item is a `job-pickup` on a town reward spot in its quarter (`zone-at`) or
  the furthest free wing spot (`place-job-pickups`, after the relic, none in a town built sacked),
  hidden until its job is taken (`job-active-p`). Lifting the offering or ledger costs its owner
  (`:stole-offering`, `:stole-ledger`) and is theft (`:theft`, weight 2, a crime under the Temple's
  and the Wardens' rule) if a watch guard sees it (`witnesses`, `sees-target-p`), and its quarter's
  guards take it up if they do; the contraband exposes the Company as it is handed over
  (`:exposed-smuggling`). Handing the item over pays `*job-reward*` and is `:job-done` (+15, keyed by
  faction), with the rivals' losses. A job taken and not brought back is `:job-undone` at the stairs.
- **The reliquary** (the council's relic quest): claimed with the quest-giver as before; given
  to a quarter not the watch's (`give-relic`, on its work page: `*relic-gift-share*` of the reward,
  `:relic-given` +15, and `:relic-taken` −10 with the watch if a guard sees); or kept: it is a
  consumable now (`:use :restore`, full health and mana, never bound to Q by itself,
  `:no-auto-quick`), and opening it or taking it down the stairs is `:kept-relic` (−10).
- **The siege by quarter**: each raid goes at a quarter still standing in turn (`start-raid`,
  `raid-quarter`, its people `quarter-people`), the watch calling where. A raid beaten off with the
  player's help is that quarter's faction's `:raid-held`, and when the siege breaks every quarter
  they fought for and still standing is `:quarter-held` (+10). A quarter whose keeper the monsters
  kill has fallen: its services are gone for the run.
- **Plundering a quarter**: its keeper and guards all dead, one at least by the player
  (`check-plunder`): `:plundered` (−100 that faction) and `:plunder-favour` (+10 each rival); a keeper
  the player kills drops its purse (`*keeper-purse*`).

**The factions follow the player down.** On every generated level below the town, each faction
sends what the player's standing with it was on arriving (`faction-presence`, settlement.lisp: from
the carried reputation and ledger, worked out once as the level is first built,
`build-generated-level`, and kept in the level's entry as `:presence`, which a save keeps as
`:level`, so a load builds the same people; level sweeps carry nothing, so they have none). A
faction that hunts the player (`wanted-by-p`: hated, or a murder or plunder of theirs in the
ledger) sends `*hunters*` guards in its tabard from a block mid-level, provoked and `sent` at the
player (a sent townsperson goes as far as it must, `keeps-target-p`); one that trusts them leaves a
waystone cache (`faction-cache`, pickups.lisp, in a cache room of its own, below: `*cache-goods*`, the Temple's
potions, the Wardens' potion and scroll, the Company's gold and flask; taken by one it no longer
trusts it is `:robbed-cache`); one that honours them also leaves `*allies*` guards holding a block,
who fight any monster near their post, and a monster the player kills within
`*fought-beside-reach*` of one is `:fought-beside` (+5 once a faction, `note-fought-beside`). On the
boss's level a hunting faction's `*boss-guards*` stand with the boss instead (`with-boss`: the
monsters' side), and the faction standing highest with the player, if it trusts them, sends its
champion (`*champion-health*`, `*champion-damage*`) to wait inside the arena's doorway; both sleep
as the boss does (`waiting`, `dormant-p`) until the arena is sealed (`wake-arena-guests`, from
`seal-arena`; `unseal-arena` puts them back to sleep). Guards stand at `block-points` (each block's
middle the player can walk to, by distance from the spawn), placed last of all from a random state
of the level's (`place-faction-presence`, from `build-level`), so the level's own creatures and
pickups keep their places. What came is said on arriving, a line at a time with the departure's
deeds (`presence-note`, `queue-messages`, hud.lisp). Factions' people aren't hostile to each other,
only to the monsters, so the champion fights the boss's guards.

To try them: `(do-deed *player* :quest-claimed)`, `(deeds *player*)`, `(game (descend))` from the town,
`(hurt <priest> 3 :by *player*)` for a crime with two sides, `(accept-job :free-company)` and
`(job-pickup-of :free-company)` for a job, `(start-raid)` for a raid on a quarter; for the levels
below, `(setf *settlement-override* (list :depth 1))`, New game, `(setf (reputation *player*) (list
:deepwardens 60 :ashen-temple -60))` in the town and `(game (descend))`, then `(getf
(current-level-entry) :presence)`.

**The watch** (`report-crime`): `hurt` and `burn` take `:by` (who struck, through `harmed` and
`creature-died`), so a blow by the player at one of the townsfolk is an assault and a killing a
murder (blows at one of them within `*assault-window*` of the last, a burn's ticks among them, are
one assault: `last-assault`). Crimes weigh 1 (a broken rule), 2 (assault) and 3 (murder) toward `settlement-strikes`: from 1
the watch warns (`hud-say`), from 2 it fines (`*fine-base*` a strike, by depth) and the nearest guard
walks over to ask (`send-for-fine`; pay, refuse, or bribe the Free Company at `*bribe-share*`), and
from 3, a murder, a refusal or `*fine-time*` unpaid, every guard turns on the player
(`watch-turns-hostile`) until paid or bribed off (`calm-watch`; E on a hostile Free Company guard).
The last guard dying sacks the town (`sack-town`): by the player, `*sack-reputation*` off and the
trainer fights; by monsters, nothing worse.

**Fighting in town**: monsters and townsfolk fight each other with the whole hunt ("Targets and
sides" under "Creature movement"): a monster notices any townsperson on sight, armed or not, and a
guard or the trainer any monster within `*town-leash*` of its post. The `settlement-director` (on
every level, for the prompt; the rest only in the settlement, at `*director-step*`) while besieged
sends 2 or 3 of the wing's nearest `*raid-classes*` at the guards every `*raid-interval*`
(`start-raid`, `sent` at the nearest guard; `run-siege`; `raids-held` counts the ones beaten off,
whoever killed the raiders). Once the wing has no raiders left (`raid-pool` empty with no raid on:
the player cleared it, or the raids used it up) the siege is broken for good (`siege-broken-p`,
"The undercroft falls quiet"): no more raids, a hold-the-gates quest is done, and one not yet drawn
isn't offered. Before, an empty pool stopped the raid timer and the quest could never finish.

A save keeps the settlement's build (faction and condition, `:settlement :built`), its state
(`saved-slots`: strikes, fine, stock, training, quest, raids, ...), the townsfolk's `provoked`,
every creature's `quarry` (and `sent`, `summoner` and grudge), and the level's entry in the run (`:level`), so a load builds the same town.
To try it: `(progn (setf *settlement-override* (list :depth 1)) (game (start-game)))`, then
`(game (start-talk (find-if (lambda (c) (typep c 'priest)) *creatures*)))`, `(game (setf (raid-timer
*settlement*) 0.05))` for a raid, `(game (hurt <commoner> 3 :by *player*))` for the watch.
`tools/hd status` shows the settlement.

The town's plans were drawn by `tools/town_plan.py` (its quarters, townsfolk, spawns and loot spots;
it rewrites the blueprint from `plan 0` on, the legend staying hand-written), but the blueprint has
been edited by hand since (the buildings' walls and windows, the quarters' guards and job spots),
so the tool no longer draws it: edit the blueprint. A passage in it
must stay 1.5 m wide, as in caves: the barracks' beds once left 1 m gaps and stranded the guard
between them. The temple's back half is the bound maw's vault: the Spellforge (`a`) on a dais pedestal
of two steps (`[`, 0.25 m and 4 × 4 m; `]`, 0.5 m and 3 × 2 m, the rune bed in reach from the lower
step) behind a 0.8 m rail with a 2 m gap, four obelisks on plinths round it, chained to it under the
Temple's ward (`I`, see `src/forge-altar.lisp`), a temple guard either side of the gap; the vault has
no torches, lit by the forge alone. E at it opens the forge; using it
is never a crime, the Ashen Temple's rule hooking `player-cast` only. The settlement's level has no
altar room (`:altar-chance` NIL in `*settlement-level*`).

**The tame gods' shrines.** Each quarter's faction keeps its god's room off its quarter (`*town-shrines*`,
pantheon.lisp: the temple the Cinder Sun's sanctum, the yard the Chained King's vigil hall, the market the
Halved Coin's counting-house). The town's blueprint leaves a `door shrine` doorway for each (`%`: the
temple's west aisle, the yard's and the market's south walls), and `generate-level`, as it places the town
and before the level grows, attaches each quarter's room there by the room's own south doorway
(`attach-shrines`, `town-shrine`), so its statue stands at the far end: no monsters, its other doorways
shut, the room counted as its quarter's zone (`*level-zones*`: walking in says whose it is, and the watch's
rule holds there), not among the wing's rooms; where it won't fit the doorway is shut. They are the
dungeon's rooms, full size, which take no theme (`*unthemed-tags*`' `:pantheon`). Over run seeds 1 to 10
every settlement had all three. A chapel built into the temple behind the forge was tried first: it left
no clear way past the priest, the forge and the guards, and an oath to a god wants the room the dungeon's
shrines have.

The townsfolk are one generated lineup, `art/townsfolk/lineup-1.png` (`art/prompts/townsfolk-lineup.txt`,
the imp's and acolyte's turnarounds as references), sliced at the monsters' 64 px per metre (each
sprite's height is its cell's, `/ 64`); only the three who only stand are used from it now. The walkers
and the trainer were made the monsters' way (see "Monster sprites") from their lineup cells (`art/<who>/design.png`,
`<who>` being `guard`, `townsman`, `townswoman`, `trainer`): a turnaround (`art/prompts/<who>-turnaround.txt`,
the design, the imp's and acolyte's turnarounds as references), its standing cells cut by
`tools/cut_stands.py`, then `tools/gen_monster_views.sh <who> <anim> ...` for the walk, flinch and the
guard's and trainer's attack, and a front-only death. The trainer's sheets came with a cyan frame round
their edges, which `slice_turnaround.py` and `stack_views.py` now skip (its pale blends weren't keyed, so
the views were scaled by the whole sheet's height). Sliced so the standing figure is 118 px (the
townsman and the trainer), 114
(the townswoman) and 124 with the spear's tip (the guard, whose tabard is pure green until it is
recoloured per faction: every strip, into `data/sprites/guard/<faction>/`). A strip's height in
metres is its cells' over 64 (`strip-height`). The image service refused the townsman's flinch as
"self-harm" while it said he clutched his middle. The relic is `art/relic/relic.png`
(`art/prompts/relic.txt`), and the gold pile is drawn (`tools/draw_gold.py data/sprites/pickups/gold`):

```bash
python3 tools/slice_frames.py art/townsfolk/lineup-1.png data/sprites/townsfolk --pixel 3.9 --filter box --anchor bottom shopkeeper:1 priest:1 trainer:1 quest-giver:1 && rm data/sprites/townsfolk/{commoner-*,guard,trainer}.*
python3 -c "from PIL import Image; Image.open('art/townsfolk/lineup-1.png').crop((770, 3, 1150, 510)).save('art/trainer/design.png')"
tools/cut_stands.py art/guard/turnaround-2.png art/guard    # and townsman/turnaround-2, townswoman/turnaround-1, trainer/turnaround-1
python3 tools/slice_turnaround.py art/guard/turnaround-2.png data/sprites/guard/turnaround --height 124 --filter box
python3 tools/slice_turnaround.py art/townsman/turnaround-2.png data/sprites/townsman/turnaround --height 118 --filter box
python3 tools/slice_turnaround.py art/townswoman/turnaround-1.png data/sprites/townswoman/turnaround --height 114 --filter box
python3 tools/slice_turnaround.py art/trainer/turnaround-1.png data/sprites/trainer/turnaround --height 118 --filter box
V="front front-quarter side back-quarter back"
for spec in guard:992:walk:20 guard:992:attack:20 guard:992:hurt:10 townsman:944:walk:20 townsman:944:hurt:10 townswoman:912:walk:20 townswoman:912:hurt:10 trainer:944:walk:20 trainer:944:attack:20 trainer:944:hurt:10; do IFS=: read who h a n <<< "$spec"; python3 tools/slice_views.py data/sprites/$who $a:$n $(for v in $V; do echo art/$who/$a-$v.png; done) --height $h --frame 1 --blank 1 --pixel 8 --anchor bottom --filter box; done
python3 tools/slice_frames.py art/guard/death.png data/sprites/guard --pixel 3.5 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/townsman/death.png data/sprites/townsman --pixel 3.73 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/townswoman/death.png data/sprites/townswoman --pixel 3.86 --anchor bottom --filter box death:8
python3 tools/slice_frames.py art/trainer/death.png data/sprites/trainer --pixel 3.6 --anchor bottom --filter box death:8
G=data/sprites/guard; for f in ashen-temple:30:0.25:0.55 deepwardens:212:0.7:0.55 free-company:355:0.75:0.6; do IFS=: read n h s v <<< "$f"; mkdir -p $G/$n; for strip in turnaround walk attack hurt death; do tools/recolor_hue.py $G/$strip $G/$n/$strip --from 120 --reach 30 --hue $h --saturation $s --value $v; done; done
python3 tools/slice_frames.py art/relic/relic.png data/sprites/pickups --pixel 14 --filter box --colors 32 --anchor bottom relic:4
```

The captive (encounters.lisp) is one generated picture, `art/captive/captive-1.png`
(`art/prompts/captive.txt` with `style-common.txt`; the guard's design and the style anchor as
references): the guard kneeling, bare-headed, his wrists chained to a stake, in the green tabard, sliced
at the townsfolk's 64 px a metre (81 px kneeling) and recoloured per faction as the guard's tabard is,
with a wider reach for its ragged hem:

```bash
S=/tmp/captive; python3 tools/slice_frames.py art/captive/captive-1.png $S --pixel 13 --filter box --anchor bottom captive:1
T=data/sprites/townsfolk; for f in ashen-temple:30:0.25:0.55 deepwardens:212:0.7:0.55 free-company:355:0.75:0.6; do IFS=: read n h s v <<< "$f"; tools/recolor_hue.py $S/captive $T/captive-$n --from 115 --reach 55 --hue $h --saturation $s --value $v; tools/restyle.py --house $T/captive-$n.png; done
```

### Encounters before the town

On a generated level before the town, at most one meeting with a faction's people
(`place-faction-encounters`, encounters.lisp, from `build-level` after the presence): drawn from the
level's seed with `*encounter-chance*` (0.7) and `*encounter-weights*`, the faction any of the three,
placed at `block-points` between 30% and 70% of the way from the spawn, from a random state of its
own with `*block-random*` bound to it (names and sprites too), so a load builds the same and the
level's own creatures and pickups keep their places; level sweeps build them too. Who is in it is
`*encounter-group*` (creature to `(kind group)`, rebuilt with the level, emptied by `clear-level`).
Every encounter stays open while the player is on the level, whatever they said, and the stairs
settle what is left (`settle-encounters`, from `descend`).
- **A captive held by monsters** (`captive`, a townsperson with one picture per faction, kneeling in
  chains, in a prison, below): while `bound-p` no one fights it (`hostile-p`), and a
  blow kills it (1 health). E frees it (`free-captive`, `:captive-freed` +15, keyed by depth: it heads
  for the town and is gone from the level, `freed`); killed in chains, its purse and kit drop and it is
  `:slain-member` at `*slain-bound-standing*` (-15).
- **A captive held by a rival's camp**: the same captive and guards of a rival of its faction on the
  camp's captor spots (below), asleep (`waiting`; what sleeps no monster hunts, `target-live-p`) until the player meets the
  camp (`meet-camp`: in a clear line within `*meet-reach*`, or talking to a guard). Talking to a guard
  (`encounter-panel`, off the settlement the talk's panel) offers the ransom (`*ransom*`, `pay-ransom`,
  `:captive-ransomed` +10); E on the captive while its guards live says no; once they are dead E frees
  it. Left in chains after meeting the camp, the stairs settle it: `:left-to-camp` (+5 the captors)
  and `:abandoned-captive` (-5 the captive's faction).
- **A courier's letter**: a commoner's body, long dead, and a sealed letter (`:letter`, a pickup that
  remembers its addressee; the player's `letter` slot, carried and saved). Read (`:use :read`, on Q:
  `:no-auto-quick`), it becomes `:opened-letter` and is `:letter-cache` for the next generated level
  that isn't the town's (`later-depth`): that level's presence gets a `:hidden-cache` of the addressee
  (`letter-caches`, `carried-presence`), its block marked on the map, theft to open below trusted. In
  town the addressee's keeper takes it on its work page (`letter-buttons`): sealed, `*letter-reward*`
  gold and `:letter-delivered` +10; opened, nothing and `:letter-opened` -10. A keeper of a rival of
  the addressee buys it (`*letter-sale*`): `:letter-sold` +10 with the buyer, `:letter-betrayed` -10 with
  the addressee.
- **A faction's cache**: a `faction-cache` (pickups.lisp), free to one it trusts, `:robbed-cache` below.

- **A skirmish**: two patrols of rival factions (`rival-sides-p`: rivals fight where no town keeps the
  peace), asleep until the player is within `*skirmish-wake*`. A kill on one side is
  `:skirmish-aid` (+3) with the other; once a side's rivals are all dead, one of them at least by the
  player, its survivors thank them (`thanks-due-p`, `take-thanks`: a potion and `:fought-beside`).
- **Factions know their dead**: outside the town a blow at a faction's people is `:struck-member`
  (-2, and its group takes it up, `struck-off-settlement`), a kill `:slain-member` (-6), keyed by
  depth and index (`slain-off-settlement`), the hunters and allies of the levels below included. And a
  faction that hates the player fights them there (`hostile-to-player-p`).
- **The gift**: in town, the keeper of a faction whose captive the player freed or ransomed gives
  `*captive-gifts*` when talked to (`give-captive-gift`, `:captive-gift`).

**Prisons and camps**: a captive is held in a room built for it, a set piece the generator places when
the level's encounter (`draw-encounter`) is one (`level-set-pieces`). Held by monsters, a **prison**
(`*prison-blocks*`, tagged `prison`): `prison-pit`, a dead end, the captive chained in an alcove at
the back past racks, three monsters and a fourth 60% of the time; `prison-cells`, passed through, a
hall between cells, the captive in one, two monsters in the hall and one in a cell 60% of the time,
the level's packs and elites as anywhere. Held by a rival faction, a **camp** (`*camp-blocks*`,
tagged `camp`): `camp-stockade`, a dead end, lean-tos, crates and bedrolls round a fire pit, the
captive chained at the back; `camp-post`, passed through, a guardpost round a fire pit, the captive
between two posts; no monsters, its three guards on its `captor` spots. A blueprint's `captive` is
the captive's place and its `captor`s its guards' (`*captive-spots*`, blocks.lisp), which
`take-captive-spot` hands the encounter; with no room fitted, a captive goes in a block with monsters
of its own, or else to a camp, as before.

**Caches** (a trusted faction's below the town, a read letter's, an encounter's) are taken with E,
never by touch (`taken-by-touch-p`): `looked-at-cache` finds the one the player looks at within
`*cache-reach*` (2.5 m) and `*interact-arc*`, and the prompt names it and says when taking it costs
standing, "[E] Take the Deepwardens' cache (theft)" (`cache-theft-p`: below trusted and not robbed
already, since `:robbed-cache` is once a faction); `open-cache` takes all of it or nothing, with "Your
bag has no room for the cache." Each stands on the pedestal of a **cache room** of its faction's
(`cache-blocks`: `cache-<faction>-1`, a dead end, three of its windows onto a sealed gallery of
torches behind the pedestal, 3 × 2 cells, and `-2`, passed through, a hall with three at each end onto niches, 2 × 3; the Temple's with
fire pits and `lancet-ash`, the Wardens' with pillars or a stone platform and `lancet-warden`, the
Company's with crates and `company`; tags `cache-room cache-<faction>`, so growth never picks them).
The generator places one for each cache the level will hold, a set piece (`level-set-pieces`: the
entry's presence and the encounter `draw-encounter` gives the level's seed before it is built). A
blueprint's `cache` is the pedestal's top (`*cache-spots*`, blocks.lisp, with its block's tags), and
`take-cache-spot` hands each cache one of its faction's; with none (no room fitted) it goes on a
spot as before. The kit gallery puts its faction's cache on each pedestal.

To find seeds: each placement logs "Encounter on level N: <kind> of <faction> at ...". With the
town at depth 3 (`(setf *settlement-override* (list :depth 3))`), run seeds 35 (captive), 45 (camp),
38 (letter), 41 (cache) and 32 (skirmish) have one on level 1; `(setf *spectating* T)` keeps the
level's monsters off while trying them.

Not yet: townsfolk have no voices, the town is one lighting room, and nothing is
stolen but from a dead shopkeeper.
