# MaliFishing Changelog

## 0.9.3
- Chat messages now start with **mFishing:** instead of MaliFishing:, in two colors. Only the name in chat changes. The addon, its commands and its windows keep their names.
- The minimap button's tooltip has new colors to match the other Mali addons, a new "Drag: move" line, and "options" in lowercase like the rest.

## 0.9.2
- Fixed: your weapons failing to come back when something was in the way, like summoning your mount. The swap now waits for a cast or channel to finish (up to about 15 seconds), then tries up to four times, about 2 seconds apart, and only warns after the last one fails.
- Fixed: if your main hand came back but the off hand didn't, MaliFishing gave up and forgot your weapons. It now keeps the note, so the next time combat ends, fishing stops or the game loads, it finishes the job. The warning says which hand is missing.
- Starting to fish, a fight, or swapping weapons yourself while it waits cancels the swap.

## 0.9.1
- Fixed: your weapons not coming back when combat started during fishing or during a swap. If the swap at the start of combat missed, nothing tried again. Now, when combat ends and the rod is still on (and you aren't fishing), your weapons go back, with retries. A swap that stopped halfway, with your main hand back but the off hand missing, is finished the same way.
- New: while the rod is equipped, MaliFishing keeps a note of your weapons in its saved data. If the game reloads or closes with the rod still on, they go back when you log in.
- Gritta Chumwater (Riverglades, 78.45, 55.07) now lists Rainbow Fin Albacore as well as Bristle Whisker Catfish. Her position is confirmed, so she is no longer marked Needs Verification.
- The Recipe Finder can no longer be resized past the edge of the screen, and it fits again after a UI scale or resolution change. It uses the shared resize grip.
- The interface code now comes from Mali Style Kit 3.2: red buttons stay red on hover, dropdown lists match their button's width and stay above their window, the Flavor window comes to the front when clicked, small icons are smoother, and the Fel color preset is now called Eldritch.
- Internal: combat and channel checks look for hidden ("secret") values before using them.

## 0.9
- Fixed: on a brand-new install (no saved MaliFishing data) the login threw an error, because the HUD width setting wasn't created until after the theme code needed it. Existing installs were not affected.
- Includes everything from 0.8.3 (the Options font fix, `/malifish fonts`, and the HUD showing while fishing with "Only show while fishing").
- The interface code now comes from the shared Mali Style Kit 3.1, so MaliFishing and the other Mali addons share one set of widgets. Nothing should look or behave differently, and Mali remains the default Flavor. The kit fixes the first-open blank text problem inside the kit itself and adds a few button states.
- Added a small hook other Mali addons can use to hand over a container they opened (used by MaliAutoOpen's "Sync with MaliFishing"). It does nothing on its own.
- Internal: removed a leftover assignment and an unused color, and added a behavior test harness (catches, HUD visibility, container verification, opening caught containers, personal bests, account-wide data) that was checked by deliberately breaking the code.

## 0.8.3
- Options: the first time it opens in a session it now repaints everything, and fonts are switched through the game font and back, which is what toggling "use game font" did by hand. Meant to end the blank Reset HUD / Character data text.
- New `/malifish fonts` lists any text that has words but isn't drawing, to help track the cause down if it ever returns.
- HUD: with "Only show while fishing" on, the HUD now always shows while you fish, even if you had hidden it with the minimap icon earlier. Clicking the icon then just ends the quick preview.

## 0.8.2
- Data Browser, Compare: choosing a catch in the dropdown no longer sets it as your HUD target. Right-click targeting stays in the HUD and Catches.
- Data Browser, Compare: a new search box filters the catch list as you type. Press Enter to pick the only match.
- Data Browser: the tab underline no longer runs through the tab names.

## 0.8.1
- Mali is the default Flavor again (new installs and Restore colors). Soulstone is still there as a theme.
- Fixed some option texts (Reset HUD, the opacity slider name, the HUD color labels, Character data) not showing until the font setting was toggled. Fonts are now refreshed after login and whenever Options opens.

## 0.8
- New look ("Mali Style"): every window uses flat panels, 1px pixel-snapped borders, flat check boxes, sliders, search boxes, scroll bars, dropdowns and color swatches, line-icon close buttons and thin dividers. The Data Browser tabs are now underline tabs.
- Inter font (SIL Open Font License, included in media) for all text, including the HUD. Korean and Chinese clients keep the game font automatically, since Inter has no glyphs for them.
- New Flavor window (the Flavor button at the top of Options, or /malifish flavor): 12 color themes with previews (Soulstone is the default; the earlier amber look is kept as "Mali"), six editable colors, saved color profiles (deleting one asks first), Restore colors, a text size slider (80 to 140%), a "Use game font instead of Inter" tick box and "HUD follows Flavor". Themes, profiles and text size are account-wide.
- Text size: the Recipe Finder and Guide scale their text and reflow around it. The HUD, Options, Data Browser and dialogs scale as a whole, capped at 125%.
- The HUD follows Flavor by default. If you had customized the HUD colors, it keeps them until you tick "HUD follows Flavor" (in Options or Flavor). Picking a HUD color swatch in Options turns the follow off.
- Options tidied: Find Recipes, Data browser, Guide and Flavor are four equal buttons across the top; sections have divider lines and even row spacing; slider values sit dimmed beside each slider name; the HUD options are a two-column grid; "Only show history and data for active character" moved into Character data; the buttons now read "Reset HUD" and "Reset fishing data".
- Lure picker: lists all six lures. Lures in your bags show a count, and a lure that isn't in your bags is simply skipped. Dropdown menus no longer show an empty scroll bar when the list fits.
- Border thickness sliders now run 1 to 4 px. The minimal HUD border is a solid line like the regular HUD, so thickness steps evenly (it used to draw the tooltip border art, which grew unevenly). Existing minimal HUD thickness resets to 1 px once.
- New defaults for new installs: catch icon 24 px, background opacity 70%, border thickness 1 px.
- HUD: the Catches button no longer has an arrow (the highlight shows when it is open), and the target catch outline is a fixed 1px line in your theme's Secondary accent color instead of green.
- Guide: larger text and a clearer structure. Each step has a heading with a divider; each location sits under it with its note on a dimmer line and its details (catches, vendors, NPCs) in one consistent indent; spacing is tight inside a location and wider between locations and steps. Headings, NPC names and labels follow your Flavor colors. Skill-up colors, green and "Needs Verification" are unchanged.
- TomTom and Map Pin button tooltips (Guide and Recipe Finder) now show just the target's name. A reason is only added when the button is unavailable.
- Guide, "Where you are now": the skill names are white, the numbers soft grey, the step name and range follow your Accent color, and "Max skill level achieved" is green, so the section headers stand out again.
- New addon icon (a flaming fish skeleton in the Mali palette) for the AddOns list and the minimap button.
- Recipe Finder: 14 bind-on-pickup cooking recipes with no vendor price (Tasty Raptor Bites, Breakfast Omelette, Twice-Spiced Raptor Slice, Bear Brisket, Giant Scrambled Eggs, Raging Raptor Ribs, Raptor Rouladen, Bat Hachee, Bear Bruscitti, Flank au Poivre, Prehistoric Pulled Raptor, Savory Turtle Stew, Soaring Pamplona, Swiftstrike Steak) now say "Likely a quest reward or drop. Needs Verification". They stay under the Unknown source filter, since the game data doesn't say which.
- Unverified entries now carry one quiet line: "Solved this riddle? Comments on CurseForge are welcome. Please include the zone, coordinates and the mob or NPC name." It shows only under a Needs Verification recipe in the Recipe Finder and once at the bottom of the Guide. Clicking it opens a small box with the CurseForge address to copy.
- The Recipe Finder now colors the Needs Verification tag inside longer source lines too.
- Active and danger button states are now set explicitly instead of being guessed from the button text.
- Under the hood: new Style.lua replaces the button styling in SharedUI.lua, and the Blizzard backdrop template is gone from the windows.

## 0.7
- Recipe Finder: new "Show all cooking recipes" tick box adds the other 97 cooking recipes to the list (grey names), with ingredients, color-coded skill-ups and the same layout as the fishing recipes. The Guide still only uses fishing recipes.
- Sources for the extra recipes are inferred from the game data: "Taught by Recipe: X" when a recipe item exists, "Trainer (likely)" with trainer pins (Journeyman range) when none does. Where we can't tell, they say Needs Verification.
- Every recipe now shows the vendor sell price of the cooked item next to the Auctionator price.
- Ingredient lists for all 34 fishing and clam recipes were re-checked against the game data (all match).
- Journeyman Fishing trainers: 10 more added (25 total), including the Forever ones (Baelann Swiftcurrent, Fenn Fairweather, Krix), Katoom, Myizz Luckycatch, Kil'Hiwana, Donald Rabonne, Harold Riggs, Matthew Hooper and Hunter Moore.
- Alterac Swiss: 6 more vendors (Barkeep Dobbins, Ben Trias, Innkeeper Anderson, Neema, Truk Wildbeard, Naria in Shen'dralas). Several have no coordinates yet.
- Cooking trainers, Alterac Swiss innkeepers and the Feralas and Desolace fishing trainers were checked against WoW Forever trainer lists, so their Needs Verification marks are gone. Brannock is now just "Brannock".
- Recipe vendors: Naal Mistrunner and Ronald Burch added for Brilliant Smallfish, Gritta Chumwater (Riverglades) for Bristle Whisker Catfish.
- Southshore fixes from in-game checks: Lindea Rabonne and Donald Rabonne coordinates corrected, Innkeeper Anderson and Neema now have coordinates, and Micha Yance was removed (his Sagefish recipes are retail-only).
- Recipe Finder: new "Camp Features" source with Basic Campfire, Journeyman Campfire, Expert Campfire, Cookie's Feast, Iron Oven, Fish Bowl, Fishing Rack and Fishing Hut, each with its skill level, Blueprint and ingredients. Blueprint drops: Journeyman Campfire (Lord Serpentis, Wailing Caverns), Expert Campfire (Slavecrusher Grox, Krol'dok Stronghold), Cookie's Feast (Cookie, The Deadmines), Iron Oven (Quartermaster Zigris, Lower Blackrock Spire), Fishing Rack (Gelihast, Blackfathom Deeps) and Fishing Hut (Jammal'an the Prophet, The Temple of Atal'Hakkar). Basic Campfire comes from cooking trainers or the starter camp quests, and Fish Bowl from fishing trainers at skill 20 or the Camping 101 quest.
- Guide: the route now shows a "Camp feature" line at the skill level where each one becomes available, with a Details button.
- Extra cooking recipes: Charred Wolf Meat, Herb Baked Egg and Roasted Boar Meat are marked as learned automatically (skill 1), the orange levels of the five confirmed trainer recipes were checked against a Forever recipe list.
- Stormwind checks: Arnold Leland, Catherine Leland, Erika Tate, Ben Trias and Elaine Trias coordinates corrected. Spinefin Halibut is not taught by the Ironforge or Stormwind trainers, so it now shows Needs Verification instead of listing every trainer.
- Critter Cookie, Goldthorn Tea and Smoked Desert Dumplings no longer claim to be trainer recipes, since no guide lists a source. They show Needs Verification.
- Ironforge checks: Emrul Riknussun, Tansy Puddlefizz and Grimnur Stonebrand coordinates corrected. Spiced Wolf Meat, Coyote Steak, Crab Cake, Dry Pork Ribs and Spider Sausage are now confirmed as trainer-taught, with trainer pins.
- Recipe Finder: removed the hover tooltip on list rows, since it covered the details pane while browsing.
- Fixed: the Recipe Finder no longer depends on vendor table order, which caused an error when opening it.
- Under the hood: one shared chat prefix, tooltip, money and color helpers; account-wide totals are cached instead of rebuilt on every redraw; Recipe Finder search text is cached; personal-best checks no longer create new functions every few seconds.
- Guide: trimmed redundant lines (Lee Brown, Dustwallow Marsh coast, Journeyman trainer lines, Alterac Swiss), and starting-water trainers now say "Nearby trainer:".

## 0.6.6
- Skill-up levels (orange / yellow / green / grey) for every recipe, checked against the game's own data, including Brilliant Smallfish and Nightfin Soup (which is yellow at 290).
- Recipe Finder: each recipe shows its color-coded skill-ups.
- Guide: "Where you are now" lists every recipe that still gives you a skill-up, color coded.

## 0.6.5
- Recipe Finder: new "Journeyman Fishing: Trainers" entry under Fishing Guide, with 15 fishing trainers, pins and faction filtering. Brannock Feathermoon and Lui'Mala are marked Needs Verification.
- Guide: Journeyman Fishing is shortened to a link to that list, like Journeyman Cooking.

## 0.6.4
- Guide: Journeyman Cooking is shortened to a single link to the full trainer list in the Recipe Finder.

## 0.6.3
- Guide: removed the Recipe Finder links from Expert Cooking and Clamlette Surprise, since the NPC to get them from is listed right above. Alterac Swiss keeps its link.
- Guide: "Where you are now" says "Max skill level achieved" at 300 skill.
- Recipe Finder: three more Alterac Swiss vendors (Darkshire, Theramore, Stonard), marked Needs Verification with no coordinates yet.

## 0.6.2
- Guide: fishing steps now say "Save these for cooking" in teal instead of "Cook from this step".
- Guide: when a fishing zone has a vendor that sells one of the main leveling recipes for that step (like Elwynn Forest), the vendor is listed under the zone with TomTom and Map Pin buttons.
- Guide: NPC and vendor names are gold so they stand out.

## 0.6.1
- Options: moved the active-character checkbox next to the data reset buttons so it no longer overlaps the Minimal HUD row.

## 0.6
- Account-wide data: catch history, containers and records from all your characters are combined by default, in the HUD breakdown percentages and everywhere in the Data Browser. Each character shows up in the combined data after you log into it once on this version.
- New option "Only show history and data for active character" switches back to just the character you're on.
- Records show which character set them when you have more than one.
- "Reset fishing data..." now asks whether to delete character data only or account-wide data.

## 0.5
- Guide: "Where you are now" is now one line each. Fishing shows your skill and route step, and Cooking shows your skill with every dish that still gives a skill-up, colored by skill-up level.
- Guide: skill-up ranges are color coded (orange / yellow / green / grey). Fishing zone skill ranges are colored by the numbers themselves, low orange and high green.
- Guide: Angler Extreme simplified, with map pins for the Feralas Ahi, Sar'Theris Striker, Savage Coast Blue Sailfin and Misty Reed Mahi Mahi spots, noting where other spots on the same coast work too.
- Guide: tightened spacing, text wraps before the TomTom / Map Pin column, and NPCs under route zones are labeled "Nearby NPC".
- Recipe Finder: new "Fishing Guide" acquisition source with the Journeyman Cooking trainers, Expert Cookbook sellers, Clamlette Surprise and Alterac Swiss vendors, with TomTom / Map Pin buttons and faction filtering. The Guide links to them. Alterac Swiss vendors beyond Elaine Trias and Innkeeper Pala are marked Needs Verification.
- Fixed window layering so the Guide, Recipe Finder and Data Browser close buttons and contents no longer show through each other.
- Data Browser: page controls are centered and sit right under the list.
- Data Browser: Containers are sorted by how often each item shows up in an opening, most common first.
- Options: the HUD background color swatch now sits next to its label.

## 0.4.6
- Data Browser: removed the bottom notes from all four views and trimmed the empty gap under the buttons. Container contents value (Vendor / AH) now sits at the top beside caught and openings.
- Weapons now swap back after 15 seconds of fishing inactivity instead of 30.
- HUD: the tracked catch outline is now green.

## 0.4.5
- Data Browser: Compare no longer lists areas with 0 catches (still sorted highest first). Removed the footer notes and the Diagnostics button.
- HUD: the tracked catch is outlined in the UI's gold instead of marked with an asterisk.

## 0.4 (changes since 0.2)

### New
- UI makeover: a wider, two-column Options window, plus matching flat buttons and dropdowns across the addon.
- Data Browser: Catches, Compare, Containers and Records views, with places grouped by zone and an "Entire zone" total in each zone.
- Recipe Finder: every fishing and clam cooking recipe, with vendors and trainers, TomTom / Map Pin buttons, ingredients, Auctionator prices and search. Anything unconfirmed is marked Needs Verification.
- Fishing & Cooking Guide: Alliance and Horde routes from 1 to 300, a "where you are now" suggestion based on your skills, and rank and quest breakdowns. Open it with `/malifish guide`.
- New slash commands: `/malifish recipes`, `/malifish guide`, and `/malifishing` as an alias.

### Fixes
- Weapon swapping: a restore that failed part-way no longer leaves the fishing key doing nothing.
- Container opening: a failed open gives its credit back so the next press retries it.
- HUD prices: Auctionator prices refresh while the HUD is visible.
- Options: the keybind hint text can no longer get stuck on top of the checkboxes.
- Recipe Finder: TomTom and Map Pin buttons now highlight on hover.
- Data Browser: item names no longer show as "Item 12345", and new zones and catches appear straight away.
- Windows (Guide, Recipe Finder, Data Browser) no longer overlap each other's contents.

### Under the hood
- Fewer files (8 Lua files down to 5 before the guide was added), with the UI patch layers merged into the main code.
