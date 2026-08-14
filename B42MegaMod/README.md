# Kait's Mega Mod Collection (B42MegaMod)

A merged Project Zomboid mod for Build 42, combining five systems into one package.

## Requirements

- Project Zomboid Build 42.16 or later
- [MoodleFramework](https://steamcommunity.com/sharedfiles/filedetails/?id=2934326089) is optional. Without it, every effect below still applies; the custom moodle icons just stay blank.

## Systems

### Gut Feelings (dietary and health traits)
Seven custom traits with mechanical effects, not just flavor text:

- **Diabetes**: blood sugar rises over time without insulin, in four stages of increasing discomfort and eventually direct health loss. Insulin injections reset it. Drives the NeedInsulin, LowBloodSugar, and CarbCrash moodles.
- **Binge Eater**: one random day per week, hunger drains three times faster.
- **Religious Faster**: no hunger drain on Sundays.
- **Foodie**: eating reduces unhappiness and boredom.
- **Guilty Eater**: eating adds discomfort and unhappiness, worse the hungrier you were beforehand.
- **Lactose Intolerant**: eating dairy (about 22 vanilla dairy items, from cheese to ice cream) causes food sickness. Non-dairy food is unaffected.
- **Steel Stomach**: a small hunger bonus after eating.

Supporting items: insulin injector, diet pills (freezes hunger for 8 hours), nausea medication (3-hour food sickness shield), laxatives (instant food sickness purge), tapeworm pills, and a protein shake.

### Kait's Misc Overhaul
- **Weapons and tools**: a butane torch, and Miss Michonne's katana (rare gun store spawn).
- **Food**: six energy drinks, five granola bar flavors, five cereals, five chip flavors, all placed in vanilla fridge/kitchen loot tables.
- **Skill books**: Grandma's Secret Recipes (Cooking) and Tender Loin and Care (Husbandry) grant passive XP while simply carried in your inventory, rather than a one-time read.
- **Keychain books**: ten pocket-sized quick guides, one per skill (Cooking, Carpentry, Farming, Fishing, Foraging, Electrical, Mechanics, Metalworking, Tailoring, First Aid). Each gives 5 XP through a repeatable 5-second reading action, so they stay useful all game instead of being a one-time unlock.

### Drawing Skill
Draw on paper (sheet paper, newspaper, notebook, journal, or a paper bag) with a pen or pencil through a timed action. Produces a Player Drawing item with a random quality score. Examining a finished drawing gives a mood boost that scales with its quality.

### Hidden Threats
A proximity system: zombies that are knocked down but not dead will get back up and attack if the player walks within range, instead of staying harmlessly on the ground.

### Horticulture and Narcotics Lab
Growable and craftable drug chains, each with its own effects and a shared paranoia system.

- **Cannabis**: sativa and indica seeds and buds, ground versions, joints, and a bong (with packed sativa/indica variants), grinders, and rolling papers. Sativa is energizing (stress, boredom, unhappiness down); indica is sedating (deeper relief, but raises fatigue). Bong hits last longer and hit harder than joints. Drives the Stoned moodle.
- **Cocaine**: coca seeds and leaves, washed leaves, paste, and powder. A "Bake Cocaine" recipe yields powder plus Cooking XP. Using it zeroes out fatigue, stress, boredom, unhappiness, panic, and discomfort for 2 hours, at the cost of steadily rising thirst. Drives the Euphoria moodle.
- **LSD**: 13 strains, each craftable in three forms (Vial, Sheet of 10 tabs, and Single tab), determined by which hair dye color you use when crafting. Vials are a guaranteed bad trip (Purgatory moodle: panic and discomfort maxed, phantom sounds, 24 hours, sleep blocked). Single tabs are a guaranteed good trip (Tripping moodle: all negative stats zeroed, 24 hours, sleep blocked). Sheets can be torn into individual tabs.
- **Drug Paranoia**: every drug use (joints, bongs, cocaine, or LSD) increments a lifetime use counter. Each use rolls a chance of a paranoia episode, roughly 0.2% at first use, climbing to about 10% by 50 uses, with a panic spike and phantom zombie sounds for 5 to 10 in-game minutes. Heavy LSD use (50-plus lifetime doses) also halves how long a bad trip lasts, as a nod to tolerance.

## Custom moodles

Stoned, Euphoria, Tripping (positive), and NeedInsulin, LowBloodSugar, CarbCrash, DrugParanoia, Purgatory (negative). All require MoodleFramework to display; the underlying stat effects apply regardless.

## Layout

`42/` is the packaged mod, loaded by the game as-is. `common/` holds Steam Workshop metadata (not yet populated). Development scripts live one level up, in the repository's `Dev Tools/` folder.
