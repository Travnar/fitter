# Toy previews release (2.18) — design

Status: draft, waiting for the author's approval. Builds on 2.17.

## Intent

Players should be able to see what a listed toy does before choosing it. When Fitter can't show one, it should say so, so it doesn't look broken.

## Where it stands

140 of the 180 listed toys have preview data. The other 40 were traced through the game's public data on 2026-12-22:

| Group | Toys | What the data gives |
|---|---|---|
| 1. Effects | 9: Cyrce's Circlet, Doomsayer's Robes, Coldflame Ring, Blackflame Daggers, Friendsurge Defenders, Mirror of Envious Dreams, Mechagonian Sawblades, Spitzy, Echo of Xal'atath | Effect IDs the current preview can already play |
| 2. Size | 2: World Enlarger, World Shrinker | That they change size, but not by how much |
| 3. Something nearby | 7: Chalice of the Mountain Kings, Pendant of the Scarab Storm, Croak Crock, Desert Flute, Brewer's Balloon, Personal Ball and Chain, Xan'tish's Flute | The summoned creature's ID |
| 4. Placed effects | 3: Kirin Tor standard, Void Totem, Sniffin' Salts | An object or area ID, but not yet its model |
| 5. Transforms | 6: Orb of Deception, Orb of the Sin'dorei, Coin of Many Faces, Faded Wizard Hat, Cartel Transmorpher, Mirror of Humility | That they transform, but not into what |
| 6. No clear lead | 13: Goblin Weather Machine, Ai-Li's Skymirror, Soul Evacuation Crystal, Black Ice, Copy of Daglop's Contract, Dreamsurge Remnant, Compendium of the New Moon, Eternal Black Diamond Ring, Iron Buccaneer's Hat, Jewel of Hellfire, K'aresh Memory Crystal, Will of Northrend, Wild Holly | Nothing usable, or only a cast effect |

These are leads. Every one needs a look in game.

## Goals

1. Add previews for groups 1 to 3, up to 18 toys, taking the total to as many as 158.
2. Give the author a quick way to record what is missing for groups 4 to 6.
3. Tell the player when a toy has no preview.
4. Make previews easier to find than the right-click menu.

**Non-goals:** previewing toys added by ID, sounds, and exact copies of random toys. One true form is enough.

**Anti-goals:** a preview showing something the toy never does; losing the player's outfit on the preview character.

## Approaches

- **A. Add what the data supports, and record the rest in game** (proposed). The release doesn't wait for the recordings.
- B. Record all 40 first. More complete, but the release waits until someone has collected every toy.
- C. Guess the transform models. Fast, but it can show a form the toy doesn't have.

## Design

- **Effects:** data only, using the current preview.
- **Size:** the preview character is scaled by a number stored with the toy. The author confirms the number in game. Clearing the preview restores the normal size.
- **Something nearby:** the preview already shows extra models beside the character for some hearthstones. It gains the ability to look up a creature by ID, as transforms already do.
- **Recorder:** a developer file in `dev/` that isn't in Git or the download. While it is on and the author uses a toy, it saves the toy ID, new auras, the character's model ID and scale. Whether the game reports the transformed model this way is unproven, so it is tried first on a toy whose form is already known.
- Recorded toys are added when their data arrives, in 2.18 if it is there in time and otherwise in later updates.
- **Finding previews:** Ctrl-click previews a toy, which is how the game previews items elsewhere. It never uses, selects or cancels the toy. The right-click entry stays.
- **Tooltip:** shows "Ctrl-click to preview", or "No preview available" in gray.
- **Filter:** the Toys page gets a Has Preview box, using the 2.17 filter code.
- Hearthstones get the same Ctrl-click, so both pages work alike.

A toy whose preview looks wrong in game is left out and marked as having none.

## Testing

Automated: every preview field is one the preview code reads; size and nearby models are cleared; Ctrl-click doesn't use or select a toy; the tooltip matches whether data exists.

In game: a checklist with one row per new toy, plus switching quickly between previews and closing the window during one.

## Left to the builder

Placement of nearby models before the in-game check, the recorder's commands, and exact wording.
