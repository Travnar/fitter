# 2.16 in-game checklist

Run this on Retail and on Forever before releasing 2.16. Tick each box as it passes.

| # | Do this | This should happen | Retail | Forever |
|---|---|---|---|---|
| 1 | `/reload`. Then open every outfit page, the options (`/fitter options`, including each subpage), loadouts, sharing and import. | No Lua errors. | [ ] | [ ] |
| 2 | Create the mount, hearthstone, outfit update, fishing and sit macros, and bind a key to each action. Use each macro, then each key. | All ten presses do their job. | [ ] | [ ] |
| 3 | Add your own line to a Fitter macro. Log in to another character, then come back. Keep Remove Macro Changes On Update off. | Your line is still in the macro. | [ ] | [ ] |
| 4 | Repeat 3 with a druid, shaman or monk as the other character. Turn on its Use Druid Macro, Use Shaman Macro or Use Monk Macro option, and give it several mount modifiers. Look at the Outfit Mount macro on both characters. | Your line is there on both characters. On the druid, shaman or monk, chat can say that modifiers were left out to make room for it. The class lines are whole. | [ ] | [ ] |
| 5 | Close the game and keep a copy of your saved data. Put real saved data from Fitter 2.15.4 in its place. Use a character with your own line in a Fitter macro. Start the game once with this version. | No Lua errors. Your line is still in the macro, and your outfits and options are unchanged. | [ ] | [ ] |
| 6 | Give two zones different outfits. Open the Macro window on the Outfit Mount macro, travel from one zone to the other, then close the window. | After you close it, the macro matches the new zone. Its `/outfit` line is for that zone's outfit, or is gone if you already wear it. No old line is left. | [ ] | [ ] |
| 7 | Run `/dump C_TransmogOutfitInfo.GetUISituationCategoriesAndOptions()` and read each `situationID`. | All Locations is 3, Rest Area is 4 and World is 5. The "All ..." options are 1, 3, 13, 18, 20, 32 and 37. | [ ] | [ ] |
| 8 | Go to a transmogrifier and stay there. Turn on Auto Enable Zone Situations and Auto Disable Zone Situations. Pick an outfit with no zones, and with Rest Area and World unticked. Assign it a city and an outdoor zone. Check the Situations tab. Then remove both zones and check again. | After adding, Rest Area and World are on. After removing, both are off. | [ ] | [ ] |
| 9 | On a druid with Use Druid Macro on, `/reload`, then add mount modifiers with long names until chat says some were left out. Then hover the Outfit Mount Macro row in `/fitter options`. | Chat says once: "The Outfit Mount macro is full, so Fitter left out ..." and names the modifiers. With a mount key and no mount macro, it says "The Summon Mount key binding is full, ..." instead. The tooltip reads "Uses N of 255 characters.", with N at most 255. No line in the macro is cut off, and the summon line is still there. | [ ] | [ ] |
| 10 | Set a Falling mount modifier and several others, and bind the mount key. Jump from a high place and press the mount key while falling. Land and press it again. | While falling, the key uses the Falling ability. After landing, it mounts as usual. No Lua errors. | [ ] | [ ] |
| 11 | Get into combat. Change a mount modifier while you are still in combat. Leave combat, then look at the Outfit Mount macro. | No Lua errors during combat. After combat, the macro has the new modifier. | [ ] | [ ] |
| 12 | If you can, switch the game to another language and repeat 2 and 8. | Same results as in 2 and 8. | [ ] | [ ] |
| 13 | In `/fitter options`, hover a macro row. Compare the number with the count in the Macro window for that macro. | The numbers match. On a non-English client Fitter's number can be higher, because it counts bytes. That is expected. | [ ] | [ ] |
