# 🎣 MaliFishing

![Version](https://img.shields.io/badge/version-0.9.2-8a4fd0) ![WoW Forever](https://img.shields.io/badge/WoW-Forever-4a2a5e) ![License: MIT](https://img.shields.io/badge/license-MIT-1f7a45)

**A lean, mean fishing machine for WoW Forever.**

Cast and reel with one key, see what's biting, find out what your time on the water is worth, and know what to cook with what you pull up. The features you'll actually use, none of the fluff.

## 💰 Fishing & loot

- **One key.** The same key casts and reels. Or turn on double right-click for that OG muscle memory.
- **Gear swaps itself.** Your best rod goes on when you cast, with your lure if you picked one. Your weapons go back on after 15 seconds without fishing or when a fight starts, and they still find their way back after a fight or a reload.
- **Opens your catch.** Pull up a clam, crate, trunk or bloated fish and your next press opens it. Locked boxes and older stuff in your bags are left alone.
- **Pairs well with [MaliAutoOpen](https://www.curseforge.com/wow/addons/maliautoopen).** MaliFishing opens what you fish up, and MaliAutoOpen opens any lootable container you get off mobs. You pick which kinds. Run both, and what it opens counts in your Data Browser too.
- **Hear the bobber.** Optional: a louder splash and quieter background while your line is out. It all goes back after, and your music and master volume are never touched.

## 📊 Catch stats

- **Odds for everything you pull up,** not just fish.
- **Live numbers.** Catches per hour, time spent and vendor gold per hour. With Auctionator, you get auction gold per hour too.
- **Track the one you came for.** Right-click a catch in the breakdown to pin it and its hourly rate to the HUD.
- **Data Browser.** Your whole history, with all your characters combined or just the one you're on. Look up any zone, or pick a fish and see which of your spots has the best odds.

## 🍳 Recipe Finder

- **Every recipe for what you can fish up,** and where to get it: vendors, trainers, drops and quests, filtered by faction.
- **Map pins** for every vendor and trainer with known coordinates, in TomTom or on the game's own map.
- **What it takes and what it's worth.** Ingredients, vendor price and Auctionator price for each dish.
- **Search** by recipe, ingredient, NPC or zone, or filter by source and Cooking skill.
- **More if you want it.** Tick a box for every other cooking recipe in the game (those sources come from game data, so double-check them), or look up Camp Features like campfires, ovens and fishing huts.
- **No guessing.** Anything I haven't confirmed says **Needs Verification**. If you've solved one, leave a comment on CurseForge with the zone, coordinates and who has it.

## 🧭 Fishing & Cooking Guide

- **1 to 300, Alliance or Horde.** Each step says where to fish and what you'll catch, so your fishing keeps up with your cooking.
- **Where you are now.** Your skills, the step you're on and every dish that still gives a skill-up.
- **Every rank and quest,** including Angler Extreme and Clamlette Surprise, with map pins.

## 🎨 HUD & looks

- **Two HUDs.** The full breakdown, or a minimal one with just the stats you want.
- **Your numbers, your way.** This session or all time, this area or the whole zone.
- **No HUD at all.** No need for the maths to know what you're doing? I got you homie, there's an option for that too.
- **Flavor.** 12 color themes, your own colors and saved profiles, text size, and the game font if you like it better.

## 🚀 Getting started

1. **Install.** Use the CurseForge app, or copy the `MaliFishing` folder into `World of Warcraft/<your game version>/Interface/AddOns/`.
2. **Set your key.** It's under **Options › Keybindings › MaliFishing › Cast / Reel**. Mouse buttons work too.
3. **Fish.** Keep a fishing rod in your bags and press your key. MaliFishing handles the rest.

## ⌨️ Commands

| Command | What it does |
| --- | --- |
| `/malifish` | Show or hide the HUD |
| `/malifish options` | Open Options |
| `/malifish browser` | Open the Data Browser |
| `/malifish recipes` | Open the Recipe Finder |
| `/malifish guide` | Open the Fishing & Cooking Guide |
| `/malifish flavor` | Open Flavor (themes, colors, text size) |
| `/malifish reset` | Start a fresh session. Your all-time catches are kept. |
| `/malifish fonts` | List any text that isn't showing up |

`/malifishing` works too.

**Minimap button:** left-click for the HUD, right-click for Options, Shift + left-click to switch HUDs, Shift + right-click for the Data Browser.

## 🛠️ Troubleshooting

**HUD won't show?** Make sure **Always hide HUD** is off in Options.

**No auction prices?** Those come from Auctionator, so it has to be installed. Then tick **Show Auctionator price estimate** in Options.

**Blank text somewhere?** Type `/malifish fonts` and leave a comment with what it says.

**Found a bug or got an idea?** Leave a comment on CurseForge.

I made this to make fishing better and hassle free, selfishly 😈 for myself first and foremost. Secondly, I want to share it with my fellow fishermen and women of Azeroth!

## 💜 Credits

ZiRRuSH · Mali Gnosis · Malignosis

- 🧭 **[wago.tools](https://wago.tools/)** for its game data exports.
- 🔤 **[Inter](https://github.com/rsms/inter)** by The Inter Project Authors, the font behind Mali Style. Its license, the SIL Open Font License 1.1, ships in `media/Inter-OFL.txt`. The bundled copy is converted to TrueType and trimmed to Latin, Greek and Cyrillic.
- The add-on icon and the icons in `media/icons` were made for MaliFishing and fall under its MIT License.

MaliFishing is a fan-made add-on, not affiliated with or endorsed by Blizzard Entertainment.

## 📜 License

MIT License. See `LICENSE.md` for the full terms. Use it, change it, share it; just keep the copyright and license notice with it.
