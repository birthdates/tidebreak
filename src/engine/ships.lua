-- Ship class definitions and registry (extensible via Lua mods)
-- Part of tidebreak (GPL-3.0)

local ships = {}

ships.registry = {}

local function register_defaults()
  ships.register({
    id = "corvette",
    name = "Corvette",
    glyph = "C",
    team = "player",
    max_hp = 8,
    ap = 3,
    move_range = 3,
    attack_range = 2,
    damage = 3,
    cost = 40,
    description = "Fast scout & skirmisher with high mobility.",
  })
  ships.register({
    id = "frigate",
    name = "Frigate",
    glyph = "F",
    team = "player",
    max_hp = 12,
    ap = 2,
    move_range = 2,
    attack_range = 3,
    damage = 4,
    cost = 60,
    description = "Balanced line vessel with reliable broadsides.",
  })
  ships.register({
    id = "mortar",
    name = "Mortar Barge",
    glyph = "M",
    team = "player",
    max_hp = 7,
    ap = 2,
    move_range = 1,
    attack_range = 5,
    damage = 5,
    cost = 75,
    description = "Long-range siege artillery; fragile up close.",
  })
  ships.register({
    id = "ironclad",
    name = "Ironclad",
    glyph = "I",
    team = "player",
    max_hp = 18,
    ap = 2,
    move_range = 1,
    attack_range = 2,
    damage = 5,
    cost = 90,
    description = "Heavily armored flagship built to hold the line.",
  })

  -- Enemy classes
  ships.register({
    id = "raider",
    name = "Raider",
    glyph = "r",
    team = "enemy",
    max_hp = 6,
    ap = 2,
    move_range = 3,
    attack_range = 2,
    damage = 2,
    reward = 25,
    description = "Swift corsair skiff that flanks exposed hulls.",
  })
  ships.register({
    id = "gunboat",
    name = "Gunboat",
    glyph = "g",
    team = "enemy",
    max_hp = 10,
    ap = 2,
    move_range = 2,
    attack_range = 3,
    damage = 3,
    reward = 40,
    description = "Standard enemy escort with twin deck cannons.",
  })
  ships.register({
    id = "dreadnought",
    name = "Dreadnought",
    glyph = "D",
    team = "enemy",
    max_hp = 20,
    ap = 2,
    move_range = 1,
    attack_range = 4,
    damage = 5,
    reward = 85,
    description = "Armored leviathan leading heavy assault waves.",
  })
end

function ships.register(def)
  if type(def) ~= "table" or type(def.id) ~= "string" or def.id == "" then
    return false, "Ship definition must be a table with a non-empty string 'id'"
  end
  ships.registry[def.id] = {
    id = def.id,
    name = def.name or def.id,
    glyph = def.glyph or def.id:sub(1, 1):upper(),
    team = def.team or "player",
    max_hp = tonumber(def.max_hp) or 10,
    ap = tonumber(def.ap) or 2,
    move_range = tonumber(def.move_range) or 2,
    attack_range = tonumber(def.attack_range) or 2,
    damage = tonumber(def.damage) or 3,
    cost = tonumber(def.cost) or 50,
    reward = tonumber(def.reward) or 30,
    description = def.description or "",
  }
  return true, nil
end

function ships.get(id)
  return ships.registry[id]
end

function ships.list_by_team(team)
  local out = {}
  for _, def in pairs(ships.registry) do
    if def.team == team then
      out[#out + 1] = def
    end
  end
  table.sort(out, function(a, b) return a.cost < b.cost or (a.cost == b.cost and a.id < b.id) end)
  return out
end

function ships.reset()
  ships.registry = {}
  register_defaults()
end

register_defaults()

return ships
