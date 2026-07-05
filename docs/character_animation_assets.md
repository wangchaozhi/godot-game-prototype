# Character Animation Asset Guide

This project currently uses a simple capsule character with procedural motion feedback. When replacing it with a real animated character, use one consistent character/animation source first. Mixing rigs from many sites is possible, but it adds retargeting work.

## Current Project Setup

The player character has been replaced with the KayKit Adventurers `Knight.glb` model:

- Model: `assets/characters/player/model/Knight.glb`
- Imported texture: `assets/characters/player/model/Knight_knight_texture.png`
- License: `assets/characters/player/README_LICENSE.txt`
- Scene hookup: `scenes/player.tscn`, under `Player/Visual/Knight`
- Animation driver: `scripts/player.gd`

The current controller maps these states:

- idle -> `Idle`
- walk -> `Walking_A`
- sprint -> `Running_A`
- jump start -> `Jump_Start`
- airborne/floating -> `Jump_Idle`
- land -> `Jump_Land`
- swim fallback -> `Jump_Idle` while still, `Walking_C` while moving

KayKit Adventurers 1.0 does not include dedicated swim clips in the bundled `Knight.glb`, so swimming currently uses the closest available fallback animations.

## Recommended Download Paths

### Best first choice: KayKit Adventurers / KayKit animations

Use this when you want a stylized low-poly character that fits the current project quickly.

- Godot Asset Library: https://godotengine.org/asset-library/asset/2129
- KayKit Character Animations: https://kaylousberg.itch.io/kaykit-character-animations
- KayKit complete collection: https://kaylousberg.itch.io/kaykit-complete

Download:

- Character pack with rigged models.
- Animation pack in `.glTF`/`.glb` if available, otherwise `.fbx`.
- Texture/gradient atlas files included with the pack.
- License/readme files.

Why: KayKit has Godot-facing packages, stylized proportions, and a useful humanoid animation set.

### Best free broad library: Quaternius

Use this when you want many free low-poly characters and a large humanoid animation library.

- Quaternius home: https://quaternius.com/
- Ultimate Animated Character Pack: https://quaternius.com/packs/ultimatedanimatedcharacter.html
- Universal Animation Library: https://quaternius.itch.io/universal-animation-library
- Universal Animation Library 2: https://quaternius.com/packs/universalanimationlibrary2.html

Download:

- One character pack with a rigged humanoid model.
- Universal animation library files.
- Prefer `.glb`/`.gltf` if present; use `.fbx` if that is the pack format.
- License/readme files.

Why: Quaternius is good for prototyping because the style is consistent and the packs are broad.

### Best custom humanoid workflow: Mixamo

Use this when you want a specific humanoid character and a large menu of single animations.

- Mixamo: https://www.mixamo.com/

Download:

- One character with skin.
- Each animation using the same character/skeleton.
- For walk/run cycles, download "In Place" versions when available, because the current controller moves the player in code.
- For extra animations after the first character download, choose "Without Skin" when available to avoid duplicate meshes.
- Use `.fbx` from Mixamo, then convert through Blender if Godot import needs cleanup.

Why: Mixamo has many humanoid clips, but the pipeline needs more discipline than Godot-ready packs.

### Secondary prototype option: Kenney

Use this for fast placeholders or if you already like the Kenney style.

- Kenney character assets: https://kenney.nl/assets/tag%3Acharacter
- Kenney itch page: https://kenney-assets.itch.io/

Download:

- A 3D animated character pack, not a static character pack.
- Check the included animation count before committing to it.
- License/readme files.

Why: Kenney assets are clean and practical, but some animated character packs include only a small set of animations.

## Required Animation Checklist

Minimum set for the current player controller:

- `idle`
- `walk`
- `run`
- `jump_start`
- `fall`
- `jump_land`
- `swim_idle`
- `swim_forward`

Nice to have next:

- `turn_left`
- `turn_right`
- `strafe_left`
- `strafe_right`
- `sprint`
- `pickup`
- `attack_01`
- `hit`
- `death`
- `emote_wave`

If a pack has different names, keep the original filenames but map them inside Godot's `AnimationPlayer`/`AnimationTree`.

## Project Folder Layout

Put downloaded and imported assets under a dedicated folder:

```text
assets/
  characters/
    player/
      source/
      model/
      animations/
      textures/
      README_LICENSE.txt
```

Suggested rule:

- `source/`: original downloaded files, unchanged.
- `model/`: Godot-ready `.glb`, `.gltf`, `.fbx`, or inherited scenes.
- `animations/`: separate animation files if the pack ships them separately.
- `textures/`: atlases/material textures.

## Godot 4.7 Import Notes

- Prefer `.glb`/`.gltf` for Godot when a pack provides it.
- Use `.fbx` when that is the only option, then check skeleton, materials, and animation tracks after import.
- Keep walk/run animations in-place unless you plan to implement root motion.
- Keep one scale convention. The current capsule is about 1.8 meters tall.
- After import, create a reusable scene such as `scenes/player_model.tscn`.
- Add the imported model under the existing `Player/Visual` node.
- Hide or remove the temporary capsule body, face, and arms once the real model is wired.

## Replacement Plan

1. Download one complete character/animation set from the chosen source.
2. Copy the raw files into `assets/characters/player/source/`.
3. Import the model into Godot and verify that the skeleton and materials load.
4. Create `scenes/player_model.tscn` from the imported character.
5. Add an `AnimationTree` or `AnimationPlayer` to the player model scene.
6. Add the model as a child of `Player/Visual` in `scenes/player.tscn`.
7. Update `scripts/player.gd` to drive real animations:
   - idle when movement speed is low
   - walk/run from horizontal speed
   - jump/fall/land from floor state
   - swim animations when below water level
8. Keep the existing footstep, jump, land, splash, and ambient sounds.
9. Test in Godot and adjust scale, rotation, and animation blend timing.

## Acceptance Checklist

- The player model faces the movement direction.
- Idle, walk, run, jump/fall/land, and swim states all play.
- Walk/run feet do not slide too badly.
- Character height roughly matches the collision capsule.
- Camera does not clip through the model.
- Existing sounds still trigger at the right moments.
- All downloaded assets include a license/readme file in the project.
