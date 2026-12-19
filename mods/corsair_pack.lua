-- Sample Tidebreak Mod: adds the Privateer ship class via the sandboxed API
-- Part of tidebreak (GPL-3.0)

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

api.log("Loaded Privateer vessel class.")
