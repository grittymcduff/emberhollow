# Emberhollow: prologue prototype

Phase 1 of the Emberhollow roadmap: a playable greybox of the prologue, "The Last Ember". It proves the core idea end to end. You fight with melee, your choices move the Light/Dark meter, the village changes to match, and consequences arrive the next morning as letters.

Built with **Godot 4.3** (free, open source) using the Compatibility renderer, so it can export to Windows, Mac, Linux and the web.

## Look

Crimson dusk over rust-red earth, gilded gold and oxblood: Red Rising's palette and mood, with original characters and designs.

- **Art:** all models are free CC0 kits by Quaternius (village, props, characters, outfits, animations), Kenney (sounds) and ambientCG (ground). See `assets/CREDITS.md`.
- **The Keeper:** Quaternius' Ranger outfit with the tunic recoloured crimson, gilded pauldron and bracers, blond hair, bronze-gold sword.
- **Shades:** the base body rendered as translucent smoke with a crimson rim (`assets/shaders/shade.gdshader`). They glow orange before they strike and ice-blue when staggered.
- **Wisp:** a spirit-fox that glows amber on the Light path or turns to smoke and crimson on the Dark path.
- **Alignment you can see:** lanterns and the Hearth fire burn amber at Lumen and violet at Umbral.

## Run it

1. Download Godot 4.3 or newer (standard version, not .NET) from https://godotengine.org/download
2. Open Godot, click **Import**, and pick `project.godot` in this folder.
3. Press **F5** (or the play button) to run.

## Controls

| Action | Keyboard / mouse | Gamepad |
| --- | --- | --- |
| Move | WASD or arrows | Left stick |
| Light attack (chains 3) | J or left click | X / Square |
| Heavy attack (breaks poise) | K or right click | Y / Triangle |
| Dodge | Space | B / Circle |
| Parry (as a shade glows orange) | L or Shift | LB / L1 |
| Ember Art | R | RB / R1 |
| Talk, Spare a staggered shade | E | A / Cross |
| Consume a staggered shade | Q | D-pad left |
| Debug console | ` or F1 | |

## What's in this slice

- **Arrive:** Walk up the road to the Hearth and meet Elder Rowan. Your first answer nudges your Resonance.
- **Rowan passes:** The Hearth's flame jumps to you.
- **Defend the Hearth:** Three shades attack. They telegraph each strike with an orange glow. Parry it to stagger them, or break their poise with heavy hits. A staggered shade glows blue, and you choose: **Spare** (+Light) or **Consume** (+Dark, heals you).
- **The defining choice:** A wounded shade-fox cub. **Shelter it** (+35 Light, it becomes a glowing ember-fox) or **drain it** (-35 Dark, unlocks Shadowstep, it becomes a shadow-fox). Either way it follows you as Wisp.
- **Sleep = save:** The day advances and echoes resolve overnight. Morning mail reflects what you did: Tilde writes about the fox, and the woods or the smith react to how you finished the shades.
- **Day 2:** Old Tilde remembers your choices. Her dialogue changes with your fox choice and your finisher habits, and her options lock or unlock by Resonance tier.
- **Alignment you can see:** Lanterns glow amber at Lumen and violet at Umbral, and the Hearth's flame turns violet on the Dark side.
- **Ember Arts by tier:** Ward at Lumen (absorbs 3 hits), Shadowstep at Umbral (teleport behind a target), Dusklight in Twilight (a small heal and shield).

## Project layout

```
project.godot              engine settings, autoloads
assets/                    CC0 models, textures, animations, sounds, shaders (see CREDITS.md)
scenes/main.tscn           entry scene (everything is built in code for now)
scripts/
  autoload/world_state.gd  WorldState: Resonance, reputation, flags, memories, echo queue, save/load
  autoload/controls.gd     input map (keyboard, mouse, gamepad)
  main.gd                  prologue flow
  character_model.gd       assembles a body + outfit + hair on one rig and plays the animation library
  world/emberhollow_world.gd   builds the village, sky, lighting, fire, trees and petals
  world/village_builder.gd     assembles houses from the modular village kit
  world/looks.gd               character recipes: Keeper, Rowan, Tilde, shades
  player.gd                movement and the 5 combat verbs
  shade.gd                 enemy: chase, telegraph, strike, poise, spare/consume
  fox.gd                   the shade-fox / Wisp
  dialogue_ui.gd           data-driven dialogue runner
  hud.gd                   bars, Resonance meter, prompts, mail, title screen
  debug_console.gd         test any branch without replaying
data/
  dialogue/prologue.json   all prologue conversations
  echoes.json              delayed consequences (letters)
tests/
  smoke_test.gd            automated playthrough (40 checks)
  screenshots.gd           captures key moments as PNGs
  lookdev.tscn             a turntable scene for checking characters and props
```

## Writing content (no code needed)

Story lives in `data/`. A dialogue option looks like this:

```json
{"text": "Shelter it.", "tag": "Lumen", "weight": "defining",
 "requires": ["resonance >= 30"], "locked_hint": "Lumen tier",
 "effects": ["resonance +35", "flag wisp_form ember", "echo 1 letter_tilde_kind"],
 "next": "f_shelter"}
```

**Conditions:** `resonance >= 30`, `tier Lumen`, `flag wisp_form == ember`, `rep village >= 10`, `memory tilde sheltered_fox >= 3`, `counter shades_spared >= 2`, `bond wisp >= 20`, `unlock shadowstep`, `day >= 2`, `not <condition>`

**Effects:** `resonance +35`, `flag name value`, `rep village +5`, `bond wisp +20`, `memory tilde tag 4`, `counter name 1`, `unlock name`, `echo <days> <echo_id>`, `event <id>`, `toast <text>`

Lines can vary by state with `"variants": [{"if": [...], "text": "..."}]`. Options that fail `requires` show greyed out with their requirement, so players can see what another path would allow.

## Debug console

Press ` (or F1). Useful commands: `res -60` (jump to Umbral), `check memory tilde sheltered_fox >= 3`, `skip shadow` (skip the prologue as a Dark Keeper), `spawn 3`, `day`, `difficulty story` (wider parry window), `state`. Type `help` for everything.

## Tests

From this folder, with Godot on your PATH:

```
godot --headless -- --smoke-test     # 40 checks; exit code 0 = all passed
godot -- --screenshots               # saves PNGs to the Godot user data folder
```

Headless runs print harmless `mesh_get_surface_count` errors from the no-GPU renderer.

## Web build (for pixellabarcade.com)

`builds/web/` comes from the **Web** export preset (single-threaded, so no special server headers are needed). Any static host works, with one catch: the engine file (`index.wasm`, about 39 MB) and the game data (`index.pck`, about 53 MB) are both over Cloudflare Pages' 25 MiB per-file limit. Options: host the game folder on GitHub Pages (100 MB per file) under a subdomain such as `emberhollow.pixellabarcade.com`, or put the two big files in a Cloudflare R2 bucket.

F2 toggles the painterly filter if a slower computer struggles.

## Exporting

Project > Export, add a preset (Windows, macOS, Linux or Web). In the preset's **Resources** tab, add `*.json` to "Filters to export non-resource files", so the dialogue and letters ship with the build. A web export can go straight onto a static host such as Cloudflare Pages.

## Next steps (roadmap Phase 1 to 2)

- Add proper walk and run animations: download Quaternius' free "Universal Animation Library" (the first one) and the walk cycle can replace the current spliced one.
- Gemini art for the gaps: title key art and dialogue portraits.
- Move dialogue to Ink once conversations get long; WorldState's condition and effect strings map directly onto Ink external functions.
- Build the Act 1 vertical slice: the village loop (garden, kitchen, smithy), Rootdeep Barrow, and the Hollow Stag with both variants.
