# Changelog

What changed in each version, for players. A version's entry is written when it is
released; the first one comes with the first public build.

## December 26, 2026 v0.3.1

- Fixed the stonework jumping or changing around carved panels in walls, such as false doors, reliefs and the arch of the way down.

## December 26, 2026 v0.3.0

- Saves from earlier versions won't load. They show greyed out in Load game, where you can delete them.
- The dungeon looks far richer. Rooms and corridors have carved trim, statues, reliefs, tapestries, candles, bones and furniture, and caves have glowing mushrooms, crystals and stalactites.
- Parts of a level now have their own look: crypt, temple, mine, catacomb and the slate halls of the Wyrm. On the last level, the Maw is eating through the walls.
- New rooms: tall shafts and caverns several storeys high, a galleried hall, and chambers that aren't square. Common rooms now come in several versions, such as a storeroom, a prison cell or the scene of a last stand.
- Some rooms now look into each other through barred or glass windows. You can shoot through the bars.
- Urns, crates and barrels break when hit.
- Almost every boss has an arena of its own, furnished to suit it. The town's quarters and the factions' camps are furnished too.
- The Spellforge screen now uses pictures instead of most of its text, and each rune has its own picture everywhere in the game.
- The Spellforge is now a great carved maw that notices you as you approach. Forging, enchanting and unweaving each play a scene, which any key or click skips. In the town, it stands chained in the temple's vault.
- Music is quieter by default, so you can hear the fight over it. If you had changed the volume, your level is kept.
- Monsters turn before they walk, instead of gliding backwards.
- Melee monsters can now hit you when you stand on a block they can't climb.
- Fewer small hitches during play.
- Fixed level changes getting slower the longer you played.
- Fixed bloodroots drinking blood from another bloodroot's roots, even across the level.
- Fixed the ogre's hands and maul showing through its back.

## December 11, 2026 v0.2.1

- Fixed the game stopping as it started on computers with NVIDIA graphics cards.
- Screenshots (F12) are saved without see-through patches where the screen was flashing.

## December 11, 2026 v0.2.0

- Saves from earlier versions won't load, and the game deletes them when it starts.
- The game now saves like a roguelike. Each run has one save, written as you reach each level and whenever you quit, and death or victory deletes it. Continue resumes your last run, and Load game lists every run with a Delete button. Quicksave, Quickload and the save slots are gone.
- A save that can't be loaded shows in Load game, greyed out with the reason, so you can delete it.
- Every boss now has a name and many new moves and powers of its own, including one it gains at half health. Only its second power changes from run to run.
- Bosses warn before every move. Their glow turns red (get out of the way), blue (block or dodge) or green (interrupt it), a sound rises, and the boss bar names the move. A move is slower the first time you see it, and the boss pauses briefly after each one. The bar lists its powers in the order they come.
- Answering a boss's moves well fills a gold stagger bar under its health. Bash or sweep its wind-ups, brace your spear against its charges, land full maul blows or overcharged spells, or absorb its projectiles. When the bar fills, the boss reels for a few seconds and takes extra damage.
- Augury shrines on the first two levels show, in stained glass, the boss waiting at the end of the run, alongside a false one.
- Every town now has all three factions, each keeping its own quarter. The faction holding the town runs the watch, and each quarter's keeper treats you by your standing with its own faction. Gaining standing with one faction costs some with its rivals. Banners, map labels and messages show whose each part of the town is.
- Standing now changes only through what you do: quests, breaking a siege, keeping the watch's rule, crimes and murders. Trusted and honoured standing earn each faction's favours. Hated standing closes everything but the shop.
- Each quarter's keeper offers a job against a rival faction. The council's reliquary can be returned, given to another quarter, or kept and opened for a full restore. Raids hit the quarters in turn.
- Before the town you may meet a faction's people: a captive held by monsters or by a rival camp, a dead courier's letter, a cache, or two patrols fighting. What you do changes your standing.
- After the town, the factions follow you down. One that hates you sends hunters, and guards to stand with the boss. One that trusts you leaves a cache. One that honours you sends allies, and the faction that likes you most sends a champion to the boss fight.
- Faction caches stand in rooms of their own, and you take them by pressing E.
- New quickslot items (Q): the wildfire flask, a thrown firebomb that leaves the ground burning and can hurt you too, and the Scroll of Tornado, which replaces the tornado rune. The shop sells both, and imps can steal them.
- Weapons recoil when a blow lands. The health, mana and stamina bars show what you just lost, and blink when you can't afford an action. Red bands at the screen's edge show where damage came from.
- A heartbeat and a dark vignette warn when your health is low. Settings can turn this off.
- The acolyte's firestorm now looks like a fire tornado and steers round pillars.
- Tornadoes now bend projectiles that pass close to them.
- Casters no longer back away forever: after a couple of steps they stand and cast at close range.
- The rime hag's shards lay rime where they land, and her blizzard pushes you around on ice. She no longer appears in rooms with lava.
- Imps may lurk behind the stained glass of treasury and shrine niches.
- Riftwalkers drop more gold.
- Sound no longer carries through walls. You hear it through doorways, muffled when it comes round a corner.
- On Linux, sound now works without a sound server, straight through ALSA. HEXMAW_AUDIO and HEXMAW_AUDIO_DEVICE choose the output, and `hexmaw check` reports which one it uses.
- Fixed the main menu having no music when the game starts.
- Fixed the game freezing on Linux when it regained focus while another program held the clipboard.
- Fixed the view turning when you resume from the pause menu.
- Fixed ambient sound going silent for good after swimming underwater.
- Fixed closing the game while a level was loading.
- Fixed loading a save adding another glowing sigil over each altar.
- Fixed text overflowing in the Spellforge and in conversations with the townsfolk.

## November 21, 2026 v0.1.2

- Saves from 0.1.1 still load, but loading a save on a generated level restarts that level. The new rooms and monsters change what each seed generates.
- Added the rime hag. She throws frost shards, freezes the floor ahead of you and releases a frost nova when you get close. On the last level, she also summons a blizzard that deflects your projectiles and slows you.
- Added the arc votary, found from the second level onward. It fires a sustained lightning beam, electrifying the floor and any water around the impact. It turns slowly while firing, so circle it or break its line of sight. On the last level, damage it takes builds towards a shock burst.
- Added the bloodroot on the last level. It stays in place while its roots spread across floors and walls, draining and snaring you. Spilt blood heals it. Fire and frost stop the roots, and any attack breaks you free.
- Killing a monster whose element you haven't learnt now drops that element's glyph.
- From the second level onward, acolytes summon a firestorm that follows you. Absorbing their fire makes them cast it sooner.
- From the second level onward, knights charge behind their shields. Dodge the charge to make them crash into a wall, leaving them open to attack, or brace your spear to stop them.
- From the second level onward, imps in packs leap past or over you to attack from the side or behind.
- Added stained-glass windows that shatter when hit by attacks or shockwaves. Some hide rewards. Added three rooms with these windows: a chapel, an outpost and a treasury. The town's temple and barracks are now buildings with windows.
- Aiming at an elite now shows its name, health and an explanation of its glow.
- Missed melee attacks now hit walls, throwing sparks, dust or splinters.
- Fixed the town trainer's movement, combat, flinch and death animations after the town is sacked.
- Fixed the thumb placement on the fire spell casting hands and oversized pixels on distant lightning effects.
- Fixed Quicksave and Quickload failing when bound to mouse buttons.
- Fixed shop buttons sometimes buying or selling the wrong potion.
- Fixed quickloading during a weapon switch or swing sometimes leaving the wrong weapon in hand.
- Fixed absorbed projectiles restoring the wrong amount of mana after a quickload.

## November 16, 2026 v0.1.1

- Saves from 0.1.0 still load, but a save on a generated level starts that level over: the new level pieces change what each seed builds.
- Spells now cost by their strength: weak ones are free (the starting Fire Bolt among them), stronger ones cost stamina, and the strongest, and every heal, cost mana. The Spellforge shows what a spell costs and why.
- Hold a stamina or mana attack spell to overcharge it. A full charge breaks through a shield and always staggers.
- New spell: Absorb Projectiles. You start with it, and while you hold it, enemy projectiles are turned into mana.
- Every rune slot on the hotbar can hold a second rune, cast with the right button.
- New at the Spellforge: Seeker, Beam and Nova spells.
- The casting hands are steel gauntlets now, and heal, ward and Absorb show their own magic instead of fire.
- A new weapon, the maul: hold the left button to charge a blow, and the right button slams the floor.
- The spear's thrust skewers a pouncing imp, a leaping ogre or a diving harpy, and the right button sweeps the haft.
- Blows on steel and stone throw sparks and grit, and embers rise from torches and lava.
- Heavy blows shake the view; Settings → Screen shake turns it off.
- Monsters fight the town's guards and townsfolk with everything they have. Monsters leave each other alone unless one keeps hitting another of a different kind: three blows within 12 seconds and the one struck fights back.
- New places: creeks (cave rivers of water, with fords and waterfalls), frozen rivers in the ice caves, and a new ice cave.
- A monster knocked across ice slides into the wall and is hurt.
- Four new music tracks: two more for exploring (five in all) and two more for fights (seven in all).
- The art shares one palette, and effects, the hands and the HUD keep the monsters' pixel size.
- Far fewer potions, and every level has gold and arcane dust. Gold is an item in the bag.
- The Spellforge greys out Make and says in red why, when you lack the dust or the spell can't be made.
- Area spells burst in a ball and no longer hit through floors and ceilings.
- Spells and other effects no longer tip over when you look up or down.
- The town's way down is lit and marked on the map, and a besieged town's "hold the gates" quest can always be finished.
- You can climb out of water onto a ledge just under the surface.
- Fixed: falling out of the world beside a slanted wall or after a jump, a gap beside the frost shrine's dais, the game seeming to freeze after a quickload in town, the mouse cursor flickering over menu buttons, and a sleeping boss's hum heard across its level.

## November 6, 2026 v0.1.0

The first public build, for playtesting: a first-person, real-time dungeon crawl.

- A run is four generated levels, one of them a town, ending in a boss's arena. Die and the run is over.
- Fight with sword and shield (raise it to block, click to bash) and cast spells: the fire bolt and heal to start. More weapons and spells are found as loot.
- Nine kinds of monsters, from imps that pounce and steal your potions to an ogre that leaps across the room. Deeper levels have tougher ones, and glowing elites.
- Spellforge altars: make your own spells and enchant your weapons with arcane dust. Glyphs you find teach new elements and effects.
- The town has a shop, a priest, a trainer and a quest. Its watch keeps the rules of whoever holds it.
- Lava, ice, deep water to swim through, tornadoes, blood and gibs.
- An automap (M), three save slots and a quicksave (F5, F9).
- Settings: fullscreen, render scale (draws the world at a lower resolution, for slow computers and machines with no 3D graphics), mouse sensitivity, music and sound volume, and rebindable keys.
- Windows, Linux and macOS (Apple silicon) builds. Every build needs OpenGL 3.3. The Mac build is completely untested.
