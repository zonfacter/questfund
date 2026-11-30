# Changelog

## Questfund 0.9.1

- Draw quest item borders above the bag or bank window on an independent mouse-transparent layer. This addresses reports of detected items with invisible borders in the default combined bag.
- Use screen-scaled slot geometry and verify the resulting border position before counting it as marked. The diagnostic report includes a sample slot and border position, layer, and opacity.
- Keep the quest tooltip card steady while the game refreshes the same item tooltip. Update its text and position only when they change.

## Questfund 0.9.0

- Added quest item borders to the current character's live Bagnon bags and personal BagnonBank. The existing color, glow, and pulse settings apply to both.
- Improved border placement for the default combined bag. Questfund reads existing slot positions and draws on its own mouse-transparent frames, with a slot-position fallback for icons without usable coordinates.
- Kept the companion quest tooltip card and added a Diagnostics panel for separate border and tooltip switches. An error in one of these features pauses that feature for the session, with an option to retry it.
- Diagnostics can collect Questfund errors locally and produce a copyable report of add-on versions, visible and marked slot counts, and sanitized error details. Open it from the main window or with `/questfund diagnose`.

## Questfund 0.8.1

- Moved bag and bank highlights onto addon-owned overlays and removed hooks from the default bag and bank frames after a report of a blocked item-use action.
- Added a companion tooltip with a status icon, active quests first, and known turn-in requirements, bag counts, missing quantities, and coordinates. It follows live item tooltips that supply a bag slot, including compatible bag replacements.

## Questfund 0.8.0

- Added English localization for the Questfund window, border settings, tooltips, and map and minimap navigation.
- Switch the interface language per character from the window header or use `/questfund lang en|de|auto`. The automatic option follows the game client when it is set to German and uses English otherwise.

## Questfund 0.7.0

- Added a **Farbränder** tab with a live preview, a separate color picker for each of the five item statuses, a glow slider, and optional pulsing.
- Border preferences are saved per character. Restore the default colors and effects with **Standardwerte**.

## Questfund 0.6.1

- Keep the Questfund launcher and navigation pin on the minimap when OneForAll collects other add-on buttons.

## Questfund 0.6.0

- Added a draggable minimap icon. Left-click to open or close Questfund, or drag the icon along the minimap edge. Its position is saved per character.

## Questfund 0.5.0

- Added colored item borders to the default bags and personal bank. Colors distinguish active quests, inactive quest items and quest starters, repeatable turn-ins, and unclear associations.
- Bag and bank item tooltips show the quest status and known quest names. Known repeatable turn-ins can also show the required quantity and turn-in location.
- Added separate border and tooltip switches and a color legend to the Questfund window.

## Questfund 0.4.0

Release for **World of Warcraft: Forever 1.60.1**.

- Added a **Questlog** view for active quests, including quests with no related item in your bags or bank.
- View known quest givers, objectives, and turn-in NPCs or objects for regular quests. The world map marks the quest's known locations in the current area. Select **Verfolgen** to track one location on the minimap.
- Added map locations for creature, object, and exploration objectives, plus known drop sources for item objectives. If the index has no objective location, Questfund can use a waypoint supplied by the active quest log.
- Extended Horde and Alliance filtering to regular quests, quest givers, and turn-in NPCs. Hostile targets still appear for combat and loot objectives.
- Replaced the small tracking close icon with a larger **Stopp** button and dedicated click area. You can also end tracking with `/questfund stop`.

## Questfund 0.3.0

First public release for **World of Warcraft: Forever 1.60.1**.

- Scan your bags and personal bank for quest items, quest starters, and known repeatable turn-in items. Filter items by whether they are linked to a quest in the current log.
- Show turn-in NPCs or objects, zones, coordinates, required quantities, and missing items. See how many items to retrieve from the bank and when its contents were last scanned.
- Filter repeatable turn-ins by quest and destination faction so Horde and Alliance see their own options alongside shared turn-ins.
- Click coordinates to open the world map with the selected destination marked. Use **Verfolgen** to start minimap tracking directly and keep the compass direction and straight-line distance visible with the world map closed.
- Click the minimap marker or tracker for a compact zone map. The marker moves to the minimap edge when the destination is beyond the visible area.
- Open the German-language interface with `/questfund` or the optional Titan Panel launcher.
