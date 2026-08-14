# BedRespawn

A small Project Zomboid mod for Build 42: claim any bed as your respawn point.

## What it does

Right-click a valid bed (regular or good-quality; chairs and other "bad bed" furniture are excluded) and select **Set as Respawn Bed**. From then on, dying respawns you at that bed's location instead of a random spot on the map. Right-click again to clear your claim, or reclaim a different bed at any time.

On respawn, the game lets you fully load in at the default spawn first, then teleports you to your claimed bed about two seconds later, once your character is confirmed fully initialized. This avoids a class of crash that can happen if a mod tries to move the player before the game has finished setting them up.

If the bed you claimed has been destroyed by the time you respawn, the mod still sends you to that location (your base is presumably still there) rather than failing outright.

## Singleplayer and multiplayer

Works the same way in both. In multiplayer, claims are stored server-side and shared between sessions; in singleplayer, everything is handled locally, since there's no server round-trip needed.

Because multiplayer death and respawn are otherwise hard to test alone, singleplayer sessions started with `-debug` get two extra right-click options on beds:

- **Simulate Death and Respawn**: teleports you to your claimed bed immediately, without requiring you to actually die, so you can verify a claim before trusting it.
- **Log All Claims**: prints every currently stored bed claim to the debug log.

These debug options never appear in a normal (non-debug) session.

## Requirements

Project Zomboid Build 42.16 or later. No other mod dependencies.

## Layout

`42/` is the packaged mod, loaded by the game as-is. `common/` holds Steam Workshop metadata (not yet populated).
