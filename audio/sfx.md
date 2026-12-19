# Sound effects

Every moment that makes a sound, where in the code it starts, and the clip for it. Each
clip's prompt is `audio/prompts/sfx-<clip>.txt`; generate its takes with

```bash
tools/gen_sfx.py audio/sfx/<clip>.wav -f audio/prompts/sfx-<clip>.txt -d <s> -n <takes> [--loop]
```

**Pos**: P is positional, at a point in the world, heard by the way to it through the doorways
("Through walls" below): it plays on Harmony's `:effect` space
mixer, which takes only **mono** (a stereo voice there hangs the mixing thread), so the
chosen take is downmixed. 1P is first-person or UI, not placed, stereo on `:speech`.
**L** is a loop (`--loop`). **s** is the `--duration` to ask for, **takes** the `-n`:
more where the game plays variants in turn (hurt grunts, footsteps). Tier 1 is the
combat loop, tier 2 the world and the body, tier 3 polish.

Hooks are `file:line` in `src/` as of this list. "(edge)" means a level the code keeps
and no event: the sound needs the last tick's value to see the change.

186 clips; tier 1: 105 clips, 385.6 s of takes, tier 2: 43 clips, 130.7 s of takes, tier 3: 38 clips, 129.2 s of takes. About 10 credits a second: 645.5 s, about 6,455 credits for everything.

## Player: weapons and shield

First-person, so stereo is fine (`:speech`).

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| sword-swing | 1 | 1P | 0.5 | 3 | `player-swing` sword.lisp:142, `:sword` |
| spear-thrust | 1 | 1P | 0.6 | 3 | `player-swing` sword.lisp:142, `:spear` |
| blade-hit-flesh | 1 | P | 0.5 | 3 | `swing-hit` sword.lisp:208, target that `bleeds` |
| blade-hit-bone | 1 | P | 0.5 | 3 | `swing-hit` sword.lisp:208, the skeleton |
| shield-raise | 1 | 1P | 0.5 | 3 | `block-raise` leaving 0, sword.lisp:253 (edge) |
| shield-block | 1 | 1P | 0.6 | 3 | `hurt-player` player.lisp:700-702, blocked |
| shield-guard-break | 1 | 1P | 0.8 | 3 | `hurt-player` player.lisp:703-708, `break-guard` 658 |
| shield-bash | 1 | 1P | 0.5 | 3 | `start-blow` on the shield's `bash` sword.lisp (its blow's `:sound`) |
| bash-hit | 1 | P | 0.5 | 3 | `bash-hit` sword.lisp:217, a target |
| bash-glance | 1 | P | 0.6 | 3 | `bash-hit` sword.lisp:223-226, a covered view (knight, warded boss) |
| spear-impale | 1 | P | 0.7 | 3 | `spear-counter` spear.lisp, a thrust that met a charge |
| haft-sweep | 1 | 1P | 0.6 | 3 | `start-alternate` sword.lisp, the right button with the spear (the sweep's `:sound`) |
| draw-sword | 1 | 1P | 0.6 | 2 | `(setf (weapon player))` sword.lisp:270, `:sword` |
| draw-spear | 1 | 1P | 0.6 | 2 | `(setf (weapon player))` sword.lisp:270, `:spear` |
| draw-magic | 1 | 1P | 0.7 | 3 | `(setf (weapon player))` sword.lisp:270, `:hands` and `:tempest` |
| draw-maul | 1 | 1P | 0.7 | 2 | `(setf (weapon player))` sword.lisp, `:maul` |
| maul-charge | 1 | 1P | 1.5 | 3 | `update-blow-charge` maul.lisp, once the button has been held its blow's cry delay (0.2 s); cut off (`cut-sound`) when the blow comes down |
| maul-full | 1 | 1P | 1.0 | 3 | `update-blow-charge` maul.lisp, the charge reaching full |
| maul-swing | 1 | 1P | 0.6 | 3 | `player-swing` sword.lisp, `:maul` (the release), and `start-alternate` for its earthshake (both blows' `:sound`) |
| maul-hit | 1 | P | 0.6 | 3 | `swing-strike` on a `charged-blow` maul.lisp, a target |
| maul-crush | 1 | P | 0.8 | 3 | `swing-strike` and `swing-miss` on a `charged-blow` maul.lisp, a kill torn apart or a corpse pulped |
| maul-guard-break | 1 | P | 0.8 | 3 | `knock-guard-aside` maul.lisp, a full blow on a shield or ward |
| earthshake | 1 | P | 1.2 | 3 | `earthshake-hit` maul.lisp |
| blade-hit-stone | 2 | P | 0.5 | 3 | `wall-strike` sword.lisp, a sword slash or spear thrust that finds no one striking stone, rock or ice |
| maul-hit-stone | 2 | P | 0.7 | 3 | `wall-strike` sword.lisp, a maul blow that finds no one, on stone, rock or ice |
| blade-hit-wood | 2 | P | 0.5 | 3 | `wall-strike` sword.lisp, a blow that finds no one striking a beam or planks (snow plays `footstep-snow`, a bash on a wall `shield-block`, the haft's sweep `bone-hit`) |

## Player: spells

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| bolt-cast | 1 | 1P | 1.2 | 3 | `release-spell` player.lisp:176, bolt |
| bolt-flight | 1 | P L | 2 | 2 | `launch-projectile` spells.lisp:144 until `impact` 157 or despawn 252 |
| bolt-impact | 1 | P | 1.2 | 3 | `impact` spells.lisp:157 |
| bolt-hiss-water | 2 | P | 0.8 | 2 | `impact` from spells.lisp:250, liquid is water |
| cast-fizzle | 1 | 1P | 0.5 | 3 | `player-cast` player.lisp:169 fails for mana or stamina |
| beam-cast | 1 | 1P | 0.8 | 3 | `update-beam` player.lisp, a held beam's first strike |
| beam-channel | 1 | 1P L | 2 | 2 | `update-beam` player.lisp, while a beam is held |
| absorb-channel | 1 | 1P L | 3 | 3 | `update-channel` player.lisp, while Absorb Projectiles is held |
| absorb-take | 1 | 1P | 1 | 4 | `absorb-projectile` magic.lisp, a projectile swallowed |
| tempest-cast | 1 | 1P | 1.2 | 3 | `release-spell` player.lisp:176, tempest; `use-item :tornado` flask.lisp, a Scroll of Tornado read |
| tornado | 1 | P L | 4 | 2 | `start-vortex` vortex.lisp:332 until `leave :after` 380; volume by `vortex-strength` |
| whirl-wind | 2 | 1P L | 3 | 2 | `note-caught` vortex.lisp:687 while `(whirl player)` |
| freeze | 1 | P | 1.0 | 3 | `freeze-patch` skins.lisp, a frost patch forming (a rime hag's ice) |
| flask-throw | 1 | 1P | 0.6 | 3 | `throw-flask` flask.lisp, a wildfire flask thrown (Q) |
| flask-flight | 1 | P L | 2 | 2 | `launch-projectile` spells.lisp, `wildfire`, until it bursts |
| flask-shatter | 1 | P | 1.4 | 4 | `impact` spells.lisp, `wildfire`: the flask smashing (heard at full volume to 10 m) |
| flask-explosion | 1 | P | 1.4 | 5 | `spell-impact` on `wildfire` flask.lisp, with the shatter: the fireball's boom (not into deep water; full volume to 12 m) |
| flask-splash | 1 | P | 1.0 | 3 | `douse-projectile` on a `flask-projectile` flask.lisp: a flask put out in water, splash and hiss |
| fire-patch-ignite | 1 | P | 1.2 | 3 | `lay-fire-patch` flask.lisp, the floor catching fire (the spell-secondary branch's `fire-patch` prompt) |
| fire-patch | 1 | P L | 4 | 2 | `skin-tick` on a `fire-patch` flask.lisp, while the ground burns; volume by its strength |
| forge-burn | 3 | P | 1.4 | 3 | `forging-tick` forging.lisp, the forged rune's sigil starting to burn onto the altar |
| forge-rise | 3 | P | 1.0 | 3 | `forging-tick` forging.lisp, the forged rune reaching its key |
| forge-wake | 3 | P | 1.6 | 3 | `start-forging` forging.lisp, the forge waking: its braziers flaring one after another |
| forge-gather | 3 | P | 1.6 | 3 | `forging-tick` forging.lisp, the gather: the spell's light pouring from the hands into the forge |
| forge-release | 3 | P | 2.2 | 3 | `forging-release` forging.lisp, the forge letting the spell's power go: the flash and the sweep |
| forge-rune | 3 | P | 1.0 | 3 | `forging-rune` forging.lisp, the motes gathering into the forged rune over the rune bed |
| forge-notice | 3 | P | 1.0 | 3 | forge tick forge-altar.lisp, the forge's braziers flaring softly as it notices the player near it |
| forge-ring | 3 | P | 2.6 | 3 | `forging-tick` forging.lisp, the forge's runes whirling into a ring and spinning up, ending at the release |
| forge-scatter | 3 | P | 1.2 | 3 | `forging-release` and `unforging-crack` forging.lisp, the runes flung out of the ring |
| forge-dust | 3 | P | 1.0 | 3 | `forging-tick` forging.lisp, the gather: the dust a forging costs trickling into the maw |
| forge-strain | 3 | P | 1.2 | 3 | `unforging-tick` forging.lisp, a rune or weapon being undone straining over the rune bed |
| forge-crumble | 3 | P | 1.0 | 3 | `unforging-crack` forging.lisp, an unweaved rune cracking and crumbling |
| forge-tear | 3 | P | 1.0 | 3 | `unforging-crack` forging.lisp, a weapon's enchantment torn out of it |
| forge-maw | 3 | P L | 4 | 2 | forge tick forge-altar.lisp, the forge's maw breathing while it has noticed the player |
| forge-chain | 3 | P | 1.2 | 5 | `strain-chains` forge-altar.lisp, a bound forge's chain jerked taut, one at a time; the chain shakes to the take's envelope (make_sfx.py's `ENVELOPES`) |
| forge-ward | 3 | P L | 4 | 3 | forge tick forge-altar.lisp, the bound forge's ward humming, as loud as it stands strong |

## Player: body and movement

First-person unless marked.

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| player-hurt | 1 | 1P | 0.5 | 4 | `hurt-player` player.lisp:684, a blow (`shove`) |
| player-burn | 2 | 1P | 0.6 | 2 | `hurt-player`, `:by :lava` or `:tornado` (no shove) |
| player-death | 1 | 1P | 1.5 | 3 | `player-dies` player.lisp:672 |
| body-impact | 2 | 1P | 0.6 | 3 | player `hit-surface` player.lisp:551 |
| footstep-stone | 2 | 1P | 0.5 | 4 | new stride counter in `walk` player.lisp:576, grounded |
| footstep-snow | 3 | 1P | 0.5 | 4 | the same counter, on a `snow` floor |
| ice-slide | 3 | 1P L | 2 | 2 | `walk` player.lisp:582-585 while `footing` and moving |
| jump | 2 | 1P | 0.5 | 2 | `walk` player.lisp:602 |
| land | 2 | 1P | 0.5 | 3 | `note-impacts` player.lisp:567, above a minimum `vy0` |
| winded | 3 | 1P | 1.5 | 2 | `update-stamina` player.lisp:448, `winded` set |
| splash-in | 2 | 1P | 0.8 | 2 | `(setf (swimming player))` player.lisp:521, NIL to T |
| splash-out | 2 | 1P | 0.8 | 2 | `(setf (swimming player))` player.lisp:521, T to NIL |
| swim-stroke | 3 | 1P | 1.2 | 3 | `swim` player.lisp:347, throttled |
| climb-out | 3 | 1P | 0.6 | 2 | player.lisp:391, `climbing` set |
| underwater | 2 | 1P L | 4 | 2 | `*eye-underwater*` edge, `place-camera` player.lisp:325 |
| surface-gasp | 3 | 1P | 0.8 | 2 | `update-breath` player.lisp:413, surfacing with breath low |
| drowning | 3 | 1P | 0.8 | 2 | drown damage, player.lisp:424 |
| lava-step | 2 | 1P | 0.6 | 2 | `wading` becomes `:lava`, player.lisp:503 |
| heartbeat | 2 | 1P | 1.0 | 7 | `heart-veil` tick low-health.lisp, every beat below a quarter of `max-health`, faster as it falls |

## Creatures

All positional. Generic hooks, one per event with a sound slot per class: **alert** `notice-player` creature.lisp:873 (and the other alert setters, `hurt` 481, `burn` 511, `block-hit` 544, when alert was 0); **wind-up** `start-attack` creature.lisp:1043; **release** `release-attack` 1256 (the class's method); **pain** `hurt` 482-488 when it flinches and lives; **death** `hurt` 490 and `burn` 512; **step** `walk-distance` crossing a stride (walk frame 0 or 2, creature.lisp:762, 1427), walkers only. A boss uses its kind's clips pitched down by `size-scale`.

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| imp-alert | 1 | P | 1 | 3 | alert: imp |
| imp-pain | 1 | P | 0.5 | 3 | pain: imp |
| imp-death | 1 | P | 1.2 | 3 | death: imp |
| imp-claw | 1 | P | 0.5 | 3 | wind-up: imp (hit at 0.5 s) |
| acolyte-alert | 1 | P | 1.2 | 3 | alert: acolyte |
| acolyte-pain | 1 | P | 0.5 | 3 | pain: acolyte |
| acolyte-death | 1 | P | 1.8 | 3 | death: acolyte (it burns: `update-death-glow` creature.lisp:1483) |
| acolyte-cast | 1 | P | 0.8 | 3 | wind-up: acolyte (flame kindles, 0.75 s held) |
| cinder-flight | 1 | P L | 2 | 2 | `launch-projectile` spells.lisp:144, `cinder` |
| cinder-impact | 1 | P | 0.8 | 3 | `impact` spells.lisp:157, `cinder` |
| firestorm-sign | 1 | P L | 4 | 2 | `light-firestorm` acolyte.lisp, the sign's draw-in until the storm comes down |
| firestorm-ignite | 1 | P | 1.2 | 3 | `ignite-firestorm` acolyte.lisp, the storm coming down |
| firestorm-roar | 1 | P L | 6 | 4 | `ignite-firestorm` acolyte.lisp, while it burns; its falling cinders play `cinder-impact` |
| backdraft | 1 | P | 1.2 | 3 | `burst-backdraft` acolyte.lisp, the High Acolyte's fire nova (its backdraft, and the ash step's burst) |
| ash-step | 1 | P | 0.8 | 3 | `ash-puff` acolyte.lisp, the High Acolyte vanishing and coming up again |
| fire-ring | 1 | P L | 5 | 2 | `update-fire-ring` acolyte.lisp, at the ring's middle while it burns |
| knight-alert | 1 | P | 1.2 | 3 | alert: knight |
| knight-pain | 1 | P | 0.6 | 3 | pain: knight |
| knight-death | 1 | P | 2 | 3 | death: knight (kneels, topples, crashes) |
| knight-mace | 1 | P | 0.7 | 3 | wind-up: knight (hit at 0.75 s) |
| shield-scrape | 2 | P L | 2 | 6 | `scrape-shield` knight.lisp, while a charge runs (`run-charge`) |
| shield-deflect | 1 | P | 0.8 | 3 | `block-hit` creature.lisp:540, from `deflect` spells.lisp:187 |
| harpy-alert | 1 | P | 1 | 3 | alert: harpy |
| harpy-pain | 1 | P | 0.5 | 3 | pain: harpy |
| harpy-death | 1 | P | 1.2 | 3 | death: harpy |
| harpy-flap | 1 | P | 0.5 | 3 | flap downstroke, `show-own-pose` flyer.lisp:117 |
| harpy-dive | 1 | P | 1 | 3 | `aim-dive` flyer.lisp:206 |
| harpy-crash | 2 | P | 0.6 | 2 | `lie-downed` flyer.lisp:161, `landed` set |
| necro-alert | 1 | P | 1.5 | 3 | alert: necromancer |
| necro-pain | 1 | P | 0.6 | 3 | pain: necromancer |
| necro-death | 1 | P | 1.8 | 3 | death: necromancer |
| skull-cast | 1 | P | 0.8 | 3 | release: necromancer's grave skull |
| skull-flight | 1 | P L | 2 | 2 | `launch-projectile` spells.lisp:144, `grave-skull` |
| skull-impact | 1 | P | 0.8 | 3 | `impact` spells.lisp:157, `grave-skull` |
| raise-channel | 1 | P L | 2 | 2 | `update-raise-glow` necromancer.lisp:283-301 (stops on a broken channel) |
| raise-release | 1 | P | 1.5 | 3 | `raise-corpse` necromancer.lisp:245 |
| grave-cast | 1 | P | 1.5 | 3 | `cast-grave-circle` necromancer.lisp:254 |
| grave-circle | 1 | P L | 4 | 3 | `place-circle` spells.lisp:604 until it strikes |
| grave-spikes | 1 | P | 1 | 3 | `strike-circle` spells.lisp:523 |
| rune-circle-hum | 1 | P L | 4 | 3 | `place-circle` spells.lisp, the Black Knight's Rune Circle (`rune-circle`, knight.lisp), until it strikes: a low steady hum, most of it 90 to 300 Hz |
| rune-circle-strike | 1 | P | 1.2 | 3 | `strike-circle` spells.lisp, the Black Knight's Rune Circle (`rune-circle`, knight.lisp): iron blades burst up |
| thunder-ring-strike | 1 | P | 5 | 4 | `strike-circle` spells.lisp, the Storm Wraith's Thunder Ring (`thunder-ring`, wraith.lisp): a bolt down and a thunderclap; its wind-up loops `votary-beam` |
| upheaval-churn | 1 | P L | 4 | 3 | `place-circle` spells.lisp, the Mother Root's Upheaval (`upheaval`, bloodroot.lisp), until it strikes: its roots churning under the floor |
| upheaval-strike | 1 | P | 1.5 | 3 | `strike-circle` spells.lisp, the Mother Root's Upheaval: its roots erupt through the floor |
| skeleton-alert | 1 | P | 0.8 | 3 | alert: skeleton |
| skeleton-pain | 1 | P | 0.5 | 3 | pain: skeleton |
| skeleton-collapse | 1 | P | 1.2 | 3 | death: skeleton (falls into a pile of bones) |
| skeleton-chop | 1 | P | 0.6 | 3 | wind-up: skeleton |
| skeleton-rise | 1 | P | 1.2 | 3 | `spawn-raised-skeleton` necromancer.lisp:118 |
| ogre-alert | 1 | P | 1.5 | 3 | alert: ogre |
| ogre-pain | 1 | P | 0.7 | 3 | pain: ogre |
| ogre-death | 1 | P | 2 | 3 | death: ogre |
| ogre-slam | 1 | P | 1.2 | 3 | `release-attack` ogre.lisp:284 (the maul's impact) |
| ogre-leap | 1 | P | 0.8 | 3 | `try-leap` ogre.lisp, as the crouch starts: the warning |
| ogre-land | 1 | P | 2 | 3 | `land-leap` ogre.lisp:351 (the quake) |
| wraith-alert | 1 | P | 1.5 | 3 | alert: gale wraith |
| wraith-pain | 1 | P | 0.6 | 3 | pain: gale wraith |
| wraith-death | 1 | P | 2 | 3 | death: gale wraith (the rags settle) |
| tempest-sign | 1 | P L | 1.5 | 2 | gale-sign tick wraith.lisp:174-197 (also the boss's tornado cast) |
| gust-cast | 1 | P | 0.8 | 3 | release: the wraith's gust |
| gust-hit | 2 | P | 0.6 | 2 | `apply-effect :gust` wraith.lisp:204 |
| gale-rise | 1 | 1P L | 4 | 3 | `update-gale` wraith.lisp, the Storm Wraith's gale front winding up, its volume rising with the cast |
| gale-gust | 1 | 1P L | 4 | 3 | `update-gale` wraith.lisp, held while the gale front's gust blows and faded after, as loud as the tornado; quieter in a lee |
| riftwalker-alert | 1 | P | 1.2 | 3 | alert: riftwalker |
| riftwalker-pain | 1 | P | 0.5 | 3 | pain: riftwalker |
| riftwalker-death | 1 | P | 1.5 | 3 | death: riftwalker |
| riftwalker-stab | 1 | P | 0.5 | 3 | wind-up: the riftwalker's stab (`creature-sound` riftwalker.lisp, `:stab` only) |
| rift-cast | 1 | P | 0.8 | 3 | release: a rift (pull, swap or push) |
| rift-flight | 1 | P L | 2 | 2 | `launch-projectile` spells.lisp, `rift-pull`, `rift-swap`, `rift-push` |
| rift-impact | 1 | P | 0.8 | 3 | `impact` spells.lisp, a rift |
| rift-blink | 1 | P | 0.8 | 3 | `rift-move` riftwalker.lisp, the teleport, at both ends: a blink, a pull, a push, a swap, a called ally |
| rift-call | 2 | P | 1.2 | 2 | `begin-call` riftwalker.lisp, where the ally will step out (it steps out 1 s later) |
| hag-alert | 1 | P | 1.2 | 3 | alert: rime hag |
| hag-pain | 1 | P | 0.5 | 3 | pain: rime hag |
| hag-death | 1 | P | 1.8 | 3 | death: rime hag |
| hag-cast | 1 | P | 0.6 | 3 | wind-up: the rime hag's shard and rime field (`creature-sound` hag.lisp) |
| hag-gather | 1 | P | 1.0 | 3 | wind-up: the rime hag's frost nova, the gather (its tell) |
| frost-nova | 1 | P | 1.2 | 3 | `place-nova` spells.lisp, `hag-nova` (the rime hag's burst) |
| rime-form | 1 | P | 0.8 | 3 | `impact` spells.lisp, `rime-field`, where it lays its rime patch |
| shard-flight | 1 | P L | 1.5 | 3 | `launch-projectile` spells.lisp, `rime-shard` and `rime-field` |
| shard-impact | 1 | P | 0.6 | 3 | `impact` spells.lisp, `rime-shard` |
| blizzard | 1 | P L | 4 | 2 | `light-blizzard` hag.lisp, the rime hag's blizzard, until it dies down; volume by `blizzard-strength` |
| squall-rise | 1 | P | 1.5 | 3 | `raise-squall` hag.lisp, the Winter Crone's squall rising round the player (its loop is `blizzard`) |
| whiteout | 1 | 1P | 2.5 | 3 | `begin-effigies` hag.lisp, the whiteout closing in through her effigies' wind-up |
| effigy-shatter | 1 | P | 1.5 | 3 | `creature-died` hag.lisp, one of the Winter Crone's copies bursting apart |
| votary-alert | 1 | P | 1.2 | 3 | alert: arc votary |
| votary-pain | 1 | P | 0.5 | 3 | pain: arc votary |
| votary-death | 1 | P | 1.8 | 3 | death: arc votary |
| votary-charge | 1 | P | 1.0 | 3 | wind-up: the votary's beam, its 0.9 s charge (`start-attack`) |
| votary-beam-start | 1 | P | 0.6 | 3 | `release-attack` votary.lisp, the beam leaves |
| votary-beam | 1 | P L | 2 | 2 | `hold-votary-beam` votary.lisp, while the beam is held |
| arc-zap | 2 | P | 0.5 | 3 | `votary-pulse`, `water-strike` votary.lisp: the beam jumps from an ally, or runs through water |
| votary-whine | 2 | P L | 3 | 2 | `update-recoil` votary.lisp: its static recoil's stored charge, louder as it fills |
| votary-recoil | 1 | P | 1.4 | 3 | `place-nova` spells.lisp, `static-recoil` (the arc votary's burst) |
| step-light | 2 | P | 0.5 | 3 | step: imp, necromancer, riftwalker, arc votary |
| bloodroot-alert | 1 | P | 1.2 | 2 | alert: bloodroot |
| bloodroot-pain | 1 | P | 0.6 | 2 | pain: bloodroot |
| bloodroot-death | 1 | P | 1.8 | 2 | death: bloodroot |
| seed-impact | 1 | P | 0.7 | 2 | `start-burrow` bloodroot.lisp: its root dives into the floor |
| bloom-swell | 1 | P | 1.2 | 2 | `update-bloodroot-light` bloodroot.lisp: the Bloom's tell, once, a third of the way in |
| bloom | 1 | P | 1.2 | 2 | `place-nova` spells.lisp, `bloom`'s :impact |
| root-drink | 2 | P | 0.8 | 2 | `drink-splats` bloodroot.lisp, a splat drunk |
| snare-tell | 1 | 1P | 0.6 | 2 | `feed-on` bloodroot.lisp: roots bulge round the feet |
| snare-grab | 1 | 1P | 0.6 | 2 | `update-snare` bloodroot.lisp: they grab |
| snare-break | 1 | 1P | 0.6 | 2 | `break-snare` player.lisp: torn free, burnt, let go |
| roots-burn | 2 | P | 0.8 | 2 | `touch-roots` bloodroot.lisp: fire on roots |
| burrow-rumble | 1 | P L | 2.0 | 2 | `update-burrow` bloodroot.lisp: a root tunnelling under the floor, at its head |
| burrow-erupt | 1 | P | 0.8 | 2 | `end-burrow` bloodroot.lisp: it bursts up where it was going, a patch of roots |
| step-armour | 2 | P | 0.5 | 3 | step: knight |
| step-heavy | 2 | P | 0.6 | 3 | step: ogre |
| step-bone | 2 | P | 0.5 | 3 | step: skeleton |
| creature-sizzle | 2 | P | 0.6 | 2 | `burn` creature.lisp:505 (lava tick) |
| flounder | 3 | P L | 2 | 2 | afloat, creature.lisp:1519-1535 |

## Gore

No sound per splat or drip: one burst lands 20 to 40 drops.

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| flesh-wet | 1 | P | 0.5 | 3 | `bleed` gore.lisp:207, once a hit |
| flesh-hit | 1 | P | 0.5 | 4 | `hurt` creature.lisp, every hit on a creature that bleeds: the blow on the body |
| bone-hit | 1 | P | 0.5 | 3 | `hurt`, every hit on one that doesn't (the skeleton) |
| gib-burst | 1 | P | 1 | 3 | `burst-gibs` gore.lisp:524 |
| bone-shatter | 1 | P | 1 | 3 | `burst-gibs` gore.lisp:524, dry (skeleton) |
| gib-bounce | 3 | P | 0.5 | 3 | `step-gib` gore.lisp, above 3 m/s, one every 0.3 s at most, at half volume |

## Boss and arena

The volley, barrage, grave circle, leap, shockwave and tornado powers reuse the cinder, skull, grave, ogre and tornado clips.

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| gate-drop | 1 | P | 1.5 | 3 | `seal-arena` boss.lisp:150 (silent with `:instant`) |
| gate-rise | 2 | P | 2 | 2 | `unseal-arena` boss.lisp:165, after the boss dies (not on a reset) |
| boss-enrage | 1 | P | 2.8 | 4 | `enrage` boss.lisp, the whole turn at half health (0.3 s hit-stop and the 2.5 s turn): a breath, then a roar of fury held through it |
| arena-turn | 2 | P | 2 | 3 | `turn-room` turn.lisp, the room turns at half health (lava fills the grooves, the torches gutter, or nothing changes): a rumble, a gust and a boom, one sound for every kind |
| boss-gather-move | 1 | P | 1 | 3 | `note-move-start` omens.lisp, a wind-up whose omen is Move (cut if the move breaks); magical whooshes from take 10, loud at once with a bright fizz (the swells, 1 to 6, were lost under the music; 7 to 9, a clang and a whistle, sounded strange) |
| boss-gather-guard | 1 | P | 1 | 3 | `note-move-start` omens.lisp, omen Guard; magical whooshes from take 10, loud at once (7 to 9 are chimes) |
| boss-gather-strike | 1 | P | 1 | 3 | `note-move-start` omens.lisp, omen Strike; magical whooshes from take 13, loud at once (7 to 12 are buzzes) |
| boss-break | 2 | P | 1.5 | 3 | `break-boss` stagger.lisp, its stagger meter full: it breaks |
| torch-kindle | 2 | P | 1 | 3 | `update-wake` entrance.lisp, each of the arena's torches catching as the boss wakes, door to far end |
| boss-wake | 1 | P | 2.5 | 3 | `update-wake` entrance.lisp, the boss rising from its sleep, roaring as it rises |
| boss-fall | 1 | P | 3 | 3 | `begin-death-beat` entrance.lisp, the boss's killing blow: its death's beat of slow motion, its glow bursting outward |
| summon-sigil | 2 | P L | 1.5 | 2 | sigil tick boss.lisp:400-404 (stops when the cast breaks, 416) |
| summon-burst | 2 | P | 1 | 3 | `summon-minions` boss.lisp:335 |
| blink-out | 2 | P | 1.2 | 2 | `blink` boss.lisp:464 |
| blink-in | 2 | P | 1.2 | 2 | `blink` boss.lisp:469 |
| ward-hum | 3 | P L | 2 | 2 | the ward's glow, boss.lisp:733 |
| corpse-swell | 1 | P L | 2 | 3 | `update-corpse-burst` necromancer.lisp, the Archnecromancer's corpse burst winding up, at the first corpse (wet and swelling: never the raise's whisper, which says to interrupt) |
| corpse-burst | 1 | P | 1.2 | 3 | `burst-corpses-now` necromancer.lisp, each corpse bursting, with `gib-burst` |
| prison-close | 1 | P | 1.5 | 3 | `close-prison` necromancer.lisp, the bone prison's bars bursting up round the player |
| prison-crumble | 2 | P | 2 | 3 | `crumble-prison` necromancer.lisp, the whole cage falling apart at once (a bar broken alone plays `bone-shatter`) |
| grave-sink | 2 | P | 1.2 | 3 | `begin-grave-walk` necromancer.lisp, the Archnecromancer sinking into the floor |
| grave-surface | 2 | P | 1.2 | 3 | `grave-walk` necromancer.lisp, it comes up at its bier |
| necro-sigil | 2 | P L | 1.5 | 2 | the summon sigil's loop for the Archnecromancer (`summon-look`), in place of `summon-sigil` |
| necro-summon-burst | 2 | P | 1 | 3 | `summon-minions` boss.lisp for the Archnecromancer (`summon-look`), in place of `summon-burst` |

## World ambience

Loops on many sources: play only the nearest few of each kind, nearest by the way to them
through the doorways (`update-ambience`, liquids.lisp).

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| torch-crackle | 2 | P L | 4 | 2 | `add-torch` lights.lisp:102 |
| lava-bubble | 2 | P L | 4 | 2 | lava glow lamps, `add-liquid` liquids.lisp:199-222 |
| water-lap | 3 | P L | 4 | 2 | water surfaces, liquids.lisp |
| waterfall | 2 | P L | 6 | 2 | a waterfall's foot, `add-waterfall` waterfall.lisp (`*falls-points*`) |
| dungeon-drips | 3 | 1P L | 8 | 2 | room tone under everything |
| glass-shatter | 2 | P | 1.2 | 3 | `break-pane` glass.lisp, a stained-glass window shattering, whatever broke it |
| pot-smash | 2 | P | 1.2 | 3 | `break-prop` props.lisp, an urn or amphora broken, whatever broke it |
| crate-smash | 2 | P | 1.2 | 3 | `break-prop` props.lisp, a crate or barrel broken |
| shard-bounce | 3 | P | 0.5 | 3 | `step-gib` gore.lisp, a clay shard of a broken prop bouncing, as `gib-bounce` |
| cave-drip | 3 | P | 1.0 | 3 | `step-drips` props.lisp, a drop from a stalactite's tip reaching the floor, near the player; variants in turn |
| plank-bounce | 3 | P | 0.5 | 3 | `step-gib` gore.lisp, a piece of a broken crate or barrel bouncing, as `gib-bounce` |

## Pickups and inventory

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| pickup-herbs | 2 | 1P | 0.5 | 2 | `pickup` tick :after pickups.lisp:104, `:herbs` |
| pickup-shard | 2 | 1P | 0.8 | 2 | same, `:shard` |
| pickup-potion | 2 | 1P | 0.5 | 2 | same, either potion |
| potion-drink | 2 | 1P | 0.8 | 3 | `use-quickslot` inventory.lisp:71 |
| item-pick | 3 | 1P | 0.5 | 2 | `mouse-press` inventory.lisp:262, `dragging` set |
| item-drop | 3 | 1P | 0.5 | 2 | `mouse-release` inventory.lisp:266; the wheel swapping the quickslot (`cycle-quickslot`) |
| bag-open | 3 | 1P | 0.5 | 2 | `open-inventory` inventory.lisp:232 |
| bag-close | 3 | 1P | 0.5 | 2 | `close-inventory` inventory.lisp:240 |

## UI and transitions

Death and victory screens have their music; F12 needs nothing.

| Clip | Tier | Pos | s | Takes | Hook |
|---|---|---|---|---|---|
| menu-hover | 3 | 1P | 0.5 | 2 | `(setf alloy:hovered-p) :after` menu.lisp:97 |
| menu-select | 3 | 1P | 0.5 | 2 | `queue-menu-action` menu.lisp:335 |
| menu-back | 3 | 1P | 0.5 | 2 | `close-settings`, `close-load-menu`, `keep-save`, `cancel-delete`, `resume-game` (menu.lisp) |
| menu-slider | 3 | 1P | 0.5 | 2 | slider setter menu.lisp:330 |
| game-saved | 3 | 1P | 1 | 2 | `save-and-exit` menu.lisp, saved (the autosaves are silent) |
| refused | 3 | 1P | 0.5 | 2 | a refused save, load, delete or quickslot; a jump, maul blow, sweep or earthshake refused for want of stamina (`refuse-for-want`) |
| map-open | 3 | 1P | 0.8 | 2 | `open-map` map-view.lisp:253 |
| map-close | 3 | 1P | 0.6 | 2 | `close-map` map-view.lisp:259 |
| map-storey | 3 | 1P | 0.5 | 2 | `step-map-storey` map-view.lisp:243, the storey changes |
| level-gong | 3 | 1P | 3 | 2 | the level banner, main.lisp:31 |

## Through walls

A P clip doesn't carry through walls (src/hearing.lisp): its loudness is the length of the way to
it through the doorways, its side the doorway's, and it is muffled (a low-pass down to 600 Hz) the
more of a detour that way is. Past 36 m of way it fades, and from 50 m it is silent. An ambient
loop's reach is a way too: torches 12 m, lava 18, water 14, a waterfall's foot 24, the last quarter
fading. So choose and level a take as heard in the open: the game dulls it. A take with nothing
below 1 kHz nearly vanishes round a corner, which is right for a tick or a tinkle and wrong for
anything the player must hear coming. 1P clips are untouched.

## In the game

`audio/sfx-picks.txt` says which takes each clip plays (take 1 when it has no line), and
`tools/make_sfx.py` turns them into `data/sfx/` (mono for P clips, Ogg, one loudness) and its
`index.lisp`; `src/sound.lisp` plays them. `tools/sfx_picker.py` is a page to choose takes on,
swapping each into the running game. Every clip is hooked. Where the hooks differ from the
tables above:

- A creature's clips are its template's `:sounds` (`define-monster`; a boss and an elite share
  their kind's), and an ability's `:sound` is its wind-up's in place of `:windup`:
  `:windup` plays as `start-attack` starts any attack (the imp's claw, the knight's mace, the
  skeleton's chop, the acolyte's kindling), so a boss's powers play its kind's wind-up too.
  The necromancer's and wraith's casts sound from their abilities instead.
- A spell's clips are `*spell-sounds*` (spells.lisp): its creature cast, flight loop, impact,
  and a circle's loop and strike. A weapon's are its template's `:sounds` (`:draw`) and its blows' `:sound` (`weapon-sound`, sword.lisp).
- `player-hurt` plays for a blow or a crash, not each tick of a burn or drowning.
- Every hit on a creature plays `flesh-hit` (`bone-hit` on one that doesn't bleed), whatever
  struck it, and `flesh-wet` with every wound that bleeds: so a sword hit is `blade-hit-flesh` and
  both. A pain cry plays only when the hit makes it flinch (`pain-roll-p`), as in Doom.
  A vortex's burns, which make no flinch, make a creature it holds cry out every `*whirl-cry-gap*`
  (vortex.lisp).
- The boss's shockwave plays `ogre-land`; its leap is the ogre's.
- The knight's shield charge (knight.lisp): while it runs, its shield's foot grates along the floor,
  the `shield-scrape` loop at the foot (`scrape-sound`, held in `scrape-shield`, quieter off stone:
  ice, snow and wood throw no sparks and grate at `*charge-scrape-soft*`). Its tell bellows `knight-alert` (`:windup` while the charge is its ability) and
  scrapes its feet with `step-armour` at 0.6, its run steps `step-armour` as its walk does, its blow
  on the target (and a creature bowled aside, at 0.7) is `bash-hit` (`:ram`), and its crash into a
  wall `maul-guard-break` (`:crash`). The spear set against it plays `bash-glance` and
  `maul-guard-break`. Clips still worth making: `knight-charge-cry` (1.0 s, a
  bellow behind a visor), `knight-charge-hit` (0.6 s, a tower shield slamming a body) and
  `knight-charge-crash` (0.9 s, a steel shield into stone, plate clattering).
- The imp's pounce crouches to `imp-claw` (`:leap`); its flank leap round the player crouches to
  `imp-alert` (`:vault`), so the two sound apart, and lands with a `step-light` at full volume
  (`leap-landed`, imp.lisp), so a player hears it come down behind them.
- The player's footsteps, strokes and loops are `body-sounds` (player.lisp): a footstep every
  `*footstep-stride*` metres on foot, `footstep-snow` where the floor's tread is snow
  (`floor-tread`, greybox.lisp: snow is in `*footings*` with no friction, so it is no slipperier),
  none while sliding on ice, which plays `ice-slide` instead; a stroke every `*swim-stroke-stride*`.
- A creature's footstep is its `:step` clip, every two walk frames (`creature-steps`), so it
  follows the walk animation; the acolyte glides and the flyers flap, so they have none.
- `player-burn` and `drowning` play for each tick of a burn or of drowning; `gate-rise` only on
  the test level, the one place the gate goes up after a fight.
- Torches, lava and water are `*ambient-sources*` (liquids.lisp): each loop on its nearest few
  sources in reach, chosen again every `*ambience-interval*`, a lava or water box heard from the
  nearest point of its surface. `dungeon-drips` is the room tone, quiet under water.
- `menu-hover` plays for the mouse only, not for the keyboard moving the focus; a Back or Resume
  button plays `menu-back`, not `menu-select`.

Nothing fires on frame changes: a sound tied to a frame (a footstep) watches the frame index
change, as the harpy's flap watches its bob.
