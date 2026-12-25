<div align="center">
  <img src="icon.svg" width="96" height="96" alt="godot-game-prototype Logo" />
  <h1>godot-game-prototype</h1>

<p align="center">
  <img src="docs/cover.png" alt="godot-game-prototype cover" width="800" />
</p>
  <p><strong>3D open-world action prototype in Godot 4 featuring procedural terrain, animated character controller, and enemy AI.</strong></p>

  <p>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/releases"><img src="https://img.shields.io/github/v/release/wangchaozhi/godot-game-prototype?color=007aff&label=Release" alt="Release" /></a>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/stargazers"><img src="https://img.shields.io/github/stars/wangchaozhi/godot-game-prototype?style=flat&color=f59e0b" alt="Stars" /></a>
  </p>

  <p>
[简体中文](README.md) | **English** | [日本語](README.ja.md)
  </p>

  <p>
    <a href="https://github.com/wangchaozhi/godot-game-prototype/releases/latest">Download Latest</a>
  </p>
</div>

---

A 3D game prototype built with **Godot 4.7** (Forward Plus + Jolt Physics) for experimenting with character animation pipelines, procedural open-world terrain streaming, day/night atmosphere, and melee combat.

## Features

- **Procedural Open-World Terrain (`scripts/terrain.gd`)** — Chunk-based streaming around the player (`64m` chunks, multi-layer `FastNoiseLite` continents, hills, and mountains) with deterministic tree/rock scattering and height-based biomes (sand, grass, rock, snow)
- **Animated 3D Character Controller (`scripts/player.gd`)** — Uses the KayKit Adventurers `Knight.glb` rigged model with state-mapped animations (`Idle`, `Walking_A`, `Running_A`, `Jump_Start`, `Jump_Idle`, `Jump_Land`, and swimming fallbacks), walking, sprinting, jumping, swimming, and melee attacks with soft target lock
- **Enemy AI & Spawning (`scripts/enemy.gd`, `scripts/main.gd`)** — Three enemy archetypes (`Slime`, `Goblin`, `Wisp`) with state-machine AI (`IDLE`, `CHASE`, `ATTACK`, `RECOVER`, `RETURN_HOME`) and dynamic wave spawning around the player
- **Dynamic Atmosphere** — Continuous day/night sky and fog transitions plus underwater fog when below `WATER_LEVEL`
- **Procedural Audio (`scripts/sfx.gd`)** — Synthesized `AudioStreamWAV` tones and footsteps with zero external audio dependencies
- **HUD (`scripts/hud.gd`)** — Real-time health bar, world info overlay, and death screen with run stats

## Controls

| Input | Action |
| --- | --- |
| `W` / `A` / `S` / `D` or Arrow Keys | Move |
| `Shift` | Sprint |
| `Space` | Jump |
| Mouse Move | Look / Orbit Camera |
| Left Click | Melee Attack |
| `Esc` | Toggle Mouse Capture |

## Project Structure

```text
scenes/
  main.tscn          Main 3D world scene
  player.tscn        Player rig & collision setup (Knight.glb)
  enemy.tscn         Enemy scene
scripts/
  main.gd            Day/night cycle, fog, and enemy spawner
  terrain.gd         Procedural chunk-streaming terrain generator
  player.gd          Movement, animation driver, and combat
  enemy.gd           Enemy stats and AI state machine
  hud.gd             Health bar, telemetry, and death overlay
  sfx.gd             Procedural WAV sound effects
assets/
  characters/player/ KayKit Knight model, texture, and license
docs/
  character_animation_assets.md  Character & animation replacement guide
```

## Getting Started

1. Install **Godot 4.7** (Standard / Forward Plus).
2. Clone this repository and open `project.godot` in the Godot Editor.
3. Press **F5** (or click **Run**) to launch `res://scenes/main.tscn`.

For replacing or extending the 3D character and animation clips, see [docs/character_animation_assets.md](docs/character_animation_assets.md).

## CI & Releases

Pushing a git tag triggers `.github/workflows/godot-ci.yml`, which validates the project headlessly in Godot 4.7, exports **Windows**, **Linux**, and **Web** builds, and publishes packaged release archives to GitHub Releases.
