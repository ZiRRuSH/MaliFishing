## MaliFishing 0.9.3

### Changed
- **Shorter name in chat:** MaliFishing's messages now start with **mFishing:**, in two colors. Only the name in chat changes. The addon, its commands and its windows keep their names.
- **Minimap tooltip:** new colors to match the other Mali addons, and a new "Drag: move" line.

## MaliFishing 0.9.2

### Fixed
- **Weapons not coming back when something was in the way:** summoning your mount (or any cast or channel) could make the swap fail. It now waits for the cast to finish, then tries up to four times, a couple of seconds apart, and only warns after the last one fails.
- **Off hand left empty:** if your main hand came back but the off hand didn't, MaliFishing used to forget your weapons. It now keeps trying: the next time combat ends, fishing stops or the game loads, it finishes the job. The warning also tells you which hand is missing.

## MaliFishing 0.9.1

### Fixed
- **Weapons not coming back after combat:** if combat hit while you were fishing, or while a swap was already under way, and the swap at the start of combat missed, nothing tried again. Now, once combat ends and your rod is still on (and you aren't fishing), your weapons go back, with retries. A swap that stopped halfway, main hand back but off hand missing, is finished the same way.
- **Gritta Chumwater (Riverglades, 78.45, 55.07):** she now shows under Rainbow Fin Albacore as well as Bristle Whisker Catfish, and her spot is confirmed.
- **Recipe Finder on small screens:** it can no longer be dragged larger than your screen, and it fits again after a UI scale or resolution change.

### New
- **Weapons survive a reload:** while the rod is equipped, MaliFishing keeps a note of your weapons. If the game reloads or closes with the rod still on, they go back when you log in.
- **Shared look, updated:** red buttons stay red on hover, dropdown lists match their button and stay above their window, the Flavor window comes to the front when you click it, small icons are smoother, and the Fel color preset is now called Eldritch.

### Under the hood
- Combat and channel checks now look for hidden ("secret") values before using them.

Found a bug or something off in game? Leave a comment.

## MaliFishing 0.9

### Fixed
- **Brand-new installs:** the first login on a fresh install could throw an error. It's gone. Existing installs were never affected.
- **Blank option text:** Options now repaints itself the first time it opens in a session, so labels like Reset HUD and Character data no longer come up empty. If any text ever fails to draw, `/malifish fonts` lists it.
- **HUD with "Only show while fishing":** the HUD now always appears while you fish, even if you hid it earlier with the minimap icon. Clicking the icon just ends the quick preview.

### New
- **Works with MaliAutoOpen:** a small hook lets MaliAutoOpen hand over containers it opens, so your catch tracking stays accurate. It does nothing unless that addon is installed.

### Under the hood
- The windows now run on the shared Mali Style Kit, the same widgets used by the other Mali addons. Nothing should look or behave differently.
- Added a behavior test suite covering catches, HUD visibility, container opening and personal bests, and checked it by breaking the code on purpose.

Found a bug or something off in game? Leave a comment.
