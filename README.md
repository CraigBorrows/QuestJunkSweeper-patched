# QuestJunkSweeper (patched)

An unofficial, modified copy of [QuestJunkSweeper](https://www.curseforge.com/wow/addons/questjunksweeper) 0.5.2 for WoW: Forever (interface 16001). It marks quest items in your bags that you no longer need.

All credit for the addon goes to its original authors. This copy is not affiliated with them or with Blizzard Entertainment. **Please don't report problems with this copy to the original project**, and check whether they have a newer version before using this one.

## What's different (modified 30 December 2026)

- **Bagnon lag:** opening your bags no longer scans every UI frame. Bagnon's item buttons are hooked directly.
- **Item corrections:**
  - Skonk's List is kept until its quest is handed in.
  - Scepter of Celebras and Black Tome are always kept.
  - The three Tanaris map fragments are linked to Cuergo's Gold.
  - Bethor's Potion counts as junk after Assault on Fenris Isle.
- **Missing quest links:** 163 links on 124 items, taken from QuestieDB 1.1.14 (the addon shipped with 1.1.0 data). Relic Coffer Key and Banner of Provocation are always kept.

Each change is its own commit on top of the unmodified original.

The verdict changes were tested outside the game by running the addon's own logic, and the Bagnon fix in a simulated client. Quest data can still be wrong, so check an item before you delete it.

## Install

1. Download this repository (Code > Download ZIP) and extract it.
2. Copy the inner `QuestJunkSweeper` folder into `World of Warcraft/_forever_/Interface/AddOns/`, replacing any existing copy.
3. Restart the game.

Updating the original through an addon manager will overwrite these changes.

## Scripts

`tools/` holds the scripts that apply each change to a clean 0.5.2 copy. Script 1 takes the path to `Bags.lua`; scripts 2 and 3 take the addon folder. They stop if the files aren't what they expect.

## Licence

GPL-3.0-only, the same as the original. See [LICENSE](LICENSE). The added quest links derive from [QuestieDB](https://github.com/Questie/QuestieDB).
