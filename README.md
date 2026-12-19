# ⚓ tidebreak

[![CI](https://github.com/birthdates/tidebreak/actions/workflows/ci.yml/badge.svg)](https://github.com/birthdates/tidebreak/actions/workflows/ci.yml)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
[![Lua](https://img.shields.io/badge/Lua-5.4%20%2F%205.5-2C2D72.svg)](https://www.lua.org/)

An original **tactical naval roguelite & harbor builder** built in pure Lua with zero external dependencies. Command a fleet of Frigates, Corvettes, Mortar Barges, and Ironclads across procedurally generated archipelagos—all inside a rich 24-bit ANSI terminal UI.

```text
⚓ TIDEBREAK  Wave 1/5  |  Turn 1  |  Gold 90g  |  Score 0  |  Theme: Ocean
──────────────────────────────────────────────────────────────────────────
┌──────────────────────────────────────────┐  SELECTED VESSEL
│ ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~ │  Ironclad [I]
│ ~  F  ~  ~  ~  ~  ▲  ≈  ~  ~  ~  ~  ~  ~ │  HP: ████████ 18/18
│ ~  ~  ~  ~  ~  ~  ≈  ~  ~  ~  r  ~  ~  ~ │  AP: 1/2  DMG: 5
│ H  ~  I  ~  ~  ~  ~  ~  $  ~  ~  ~  g  ~ │  MOV: 1   RNG: 2
│ H  ~  ~  ~  ~  ▲  ~  ~  ~  ~  ~  ~  ~  ~ │
│ ~  ~  C  ~  ~  ~  ~  ~  ~  ~  ~  r  ~  ~ │  FLEET STATUS
│ ~  ~  ~  ~  ~  ~  ~  ▲  ~  ~  ~  ~  ~  ~ │  Allies: 3   Enemies: 3
│ ~  ~  ~  ~  $  ~  ~  ~  ~  ~  ~  ~  ~  ~ │  Sunk: 0     Salvage: 0
│ ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~  ~ │  HARBOR BUILD
└──────────────────────────────────────────┘  1:Corv(40g) 2:Frig(60g) 3:Mort(75g)
──────────────────────────────────────────────────────────────────────────
[T1] Fleet deployed at Ironbreak Harbor. Hold the strait!
[T1] Ironclad sailed to (3,4).
▸ Loaded mods: corsair_pack
──────────────────────────────────────────────────────────────────────────
WASD/hjkl Move  Space/Enter Act  Tab Next  e EndTurn  u/r Undo/Redo  t Theme  s Save  l Load  ? Help  q Quit
```

## Why I built this

I wanted to build a complete, tactile, genuinely fun tactical game in pure Lua with zero runtime dependencies—proving you don't need a heavy engine to get procedural maps, responsive AI, undo/redo, JSON persistence, ANSI truecolor themes, and a sandboxed modding API.

## Features

| Feature | Details |
| :--- | :--- |
| **Zero Dependencies** | Pure Lua 5.4 / 5.5 (`src/main.lua`) with custom JSON, PRNG, and ANSI renderer |
| **Tactical Grid Combat** | Action points, movement/attack range overlays, shallow-water cover, sea mines, and salvage |
| **Harbor Fleet Builder** | Spend salvaged gold to launch Corvettes, Frigates, and Mortar Barges mid-battle |
| **Undo / Redo Stack** | Up to 32 full state snapshots (`u` / `r`) for risk-free tactical experimentation |
| **Local Persistence** | Save/load full game state (`~/.tidebreak/save.json`) and theme preference (`config.json`) |
| **Theme Engine** | Live-switchable 24-bit color palettes: **Ocean**, **Brass & Slate**, and **Arctic Nord** (`t`) |
| **Sandboxed Modding API** | Drop `.lua` files into `mods/` to register custom ship classes (includes `corsair_pack.lua`) |
| **Deterministic Seeds** | Reproducible maps and encounters via `--seed <N>` |

## Quick Start

```bash
git clone https://github.com/birthdates/tidebreak.git
cd tidebreak

make run      # Launch the interactive game
make demo     # Print a live tactical frame
make test     # Run the unit & integration test suite
make bench    # Run headless simulation benchmarks
```

Or run directly with Lua:

```bash
lua src/main.lua --theme nord --seed 2026
```

## Controls

| Key | Action |
| :--- | :--- |
| `WASD` / `hjkl` / Arrows | Move cursor |
| `Space` / `Enter` | Select ally, sail to tile, or fire on enemy |
| `Tab` | Cycle active player ship |
| `1` / `2` / `3` | Build Corvette (40g), Frigate (60g), or Mortar Barge (75g) |
| `e` | End turn (runs AI enemy fleet) |
| `u` / `r` | Undo / Redo last player action |
| `t` | Cycle color theme |
| `s` / `l` | Save / Load game state |
| `?` | Toggle help overlay |
| `q` | Quit |

## Modding API

Drop any `.lua` script into `mods/`. Mods execute in a sandboxed environment with access to `api.register_ship(def)` and `api.log(msg)`:

```lua
api.register_ship({
  id = "privateer",
  name = "Privateer",
  glyph = "P",
  team = "player",
  max_hp = 10,
  ap = 3,
  move_range = 3,
  attack_range = 3,
  damage = 3,
  cost = 55,
  description = "Modded agile commerce raider with long reach.",
})
```

## Benchmarks

Measured with `make bench` on Lua 5.5 (macOS, single core):

| Benchmark | Iterations | Total Time | Throughput | Δ Memory |
| :--- | ---: | ---: | ---: | ---: |
| New game + map generation | 1,000 | 31.89 ms | **31,360.7 ops/sec** | +18.0 KB |
| Full AI enemy turns | 500 | 43.29 ms | **11,550.5 ops/sec** | +76.4 KB |
| Save/Load JSON round-trip | 500 | 371.39 ms | **1,346.3 ops/sec** | +56.1 KB |
| ANSI frame render | 1,000 | 107.92 ms | **9,266.1 ops/sec** | +25.5 KB |

## License

Licensed under the [GNU General Public License v3.0](LICENSE).
