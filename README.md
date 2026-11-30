# Questfund

<img src="curseforge/Questfund.png" width="180" alt="Questfund logo">

Find quest items in your bags and bank, see what repeatable turn-ins still need, and track the right NPC on the map.

Questfund targets **World of Warcraft: Forever 1.60.1**. From version 0.8.0, use the language button in the window header or `/questfund lang en|de|auto` to switch the interface between English and German. Your choice is saved per character. Names supplied by WoW appear in the game client's language. [Download the release ZIP](https://github.com/zonfacter/questfund/releases/latest) and extract the `Questfund` folder into `Interface/AddOns`.

Questfund highlights quest items in the default bags, including the combined bag, and in the open personal bank. It also supports the current character's live bags and personal bank in Bagnon and BagnonBank. With the default colors, mint indicates active quests, orange indicates items without an active quest or quest starters, blue indicates repeatable turn-ins, and gray indicates an unclear association. Hover over a live item slot to see a Questfund card next to the game tooltip. It shows the status, known quest names, and available turn-in details, including the bag count and missing quantity. The **Borders** and **Tooltips** buttons in `/questfund` control the two features independently.

Open the **Farbränder** tab to customize all five status colors. The live preview shows the effect of the glow slider and the optional pulse. Settings are saved per character, and **Standardwerte** restores the defaults.

Open **Diagnostics** or run `/questfund diagnose` to switch each border source and the tooltip card separately. If a feature errors, Questfund pauses it for the session and lets you retry it. To share the local report, open the affected bag or bank, click **Select report**, then press **Ctrl+C**. The report shows versions, visible and marked slot counts, and sanitized error details.

1. Open `/questfund`, click the minimap icon, or use the optional Titan Panel launcher. Drag the minimap icon with the left mouse button to move it along the edge. Its position is saved per character.
2. Open your personal bank once to record its contents. The window shows the time of the last scan while the bank is closed.
3. Choose **Wiederholbar** to see turn-in requirements. Click the coordinates for the world map or **Verfolgen** to start tracking directly on the minimap. Click the marker or tracker for a small zone map.

The turn-in list checks the quest and the destination's faction restrictions. Counts are shown per turn-in, with separate bag and bank totals, how many items to pick up from the bank, and how many are still missing. The navigation distance is a straight-line estimate to the recorded spawn. Quest prerequisites and reputation can still affect availability.

## Development

Run the simulated client tests with `python tests/test_questfund.py` after installing `lupa`. [Data sources and rebuild instructions](Questfund/DATA-SOURCES.md) explain how the committed indexes were generated.

Questfund's original code is licensed under [GPL-3.0-only](LICENSE). [Data sources and upstream notices](Questfund/DATA-SOURCES.md) cover the bundled reference data.
