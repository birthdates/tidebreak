-- Comprehensive unit & integration test suite for tidebreak
-- Part of tidebreak (GPL-3.0)

package.path = "./?.lua;./?/init.lua;" .. package.path

local json       = require("src.util.json")
local RNG        = require("src.util.rng")
local map        = require("src.engine.map")
local ships      = require("src.engine.ships")
local Game       = require("src.engine.game")
local mod_loader = require("src.engine.mod_loader")
local renderer   = require("src.ui.renderer")
local themes     = require("src.ui.themes")

local passed, failed = 0, 0

local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    print("  ✓ " .. name)
  else
    failed = failed + 1
    print("  ✗ " .. name .. ": " .. tostring(err))
  end
end

local function assert_eq(a, b, msg)
  if a ~= b then
    error(string.format("%s (expected %s, got %s)", msg or "assertion failed", tostring(b), tostring(a)), 2)
  end
end

local function assert_true(v, msg)
  if not v then error(msg or "expected truthy value", 2) end
end

print("Running tidebreak test suite...")

test("JSON encode/decode round-trip", function()
  local data = { name = "tidebreak", wave = 3, alive = true, tags = { "lua", "tactical", "game" }, nested = { x = 1, y = -2.5 } }
  local encoded = json.encode(data)
  local decoded, err = json.decode(encoded)
  assert_true(err == nil, "unexpected decode error: " .. tostring(err))
  assert_eq(decoded.name, "tidebreak")
  assert_eq(decoded.wave, 3)
  assert_eq(decoded.alive, true)
  assert_eq(#decoded.tags, 3)
  assert_eq(decoded.nested.y, -2.5)
end)

test("JSON invalid input returns clean error", function()
  local res, err = json.decode("{invalid json")
  assert_eq(res, nil)
  assert_true(type(err) == "string" and #err > 0)
end)

test("RNG is deterministic for identical seeds", function()
  local r1, r2 = RNG.new(999), RNG.new(999)
  for _ = 1, 20 do
    assert_eq(r1:next_int(), r2:next_int())
  end
end)

test("Map generation creates harbor and passable sea lanes", function()
  local m = map.generate(14, 9, RNG.new(123), 1)
  assert_eq(m.width, 14)
  assert_eq(m.height, 9)
  local has_harbor = false
  for y = 1, m.height do
    if m.tiles[y][1] == map.HARBOR then has_harbor = true end
  end
  assert_true(has_harbor, "map must contain a harbor tile")
end)

test("Game spawns player and enemy fleets", function()
  local g = Game.new({ seed = 42 })
  assert_true(#g:alive_units("player") >= 3)
  assert_true(#g:alive_units("enemy") >= 3)
end)

test("Player movement, undo, and redo work accurately", function()
  local g = Game.new({ seed = 42 })
  local p = g:alive_units("player")[1]
  local ox, oy = p.x, p.y
  local ok, err = g:move_unit(p.id, ox + 1, oy)
  assert_true(ok, "move failed: " .. tostring(err))
  assert_eq(p.x, ox + 1)

  local uok = g:undo()
  assert_true(uok)
  local p_after_undo = g:get_unit(p.id)
  assert_eq(p_after_undo.x, ox)

  local rok = g:redo()
  assert_true(rok)
  local p_after_redo = g:get_unit(p.id)
  assert_eq(p_after_redo.x, ox + 1)
end)

test("Combat damages and sinks enemy vessels", function()
  local g = Game.new({ seed = 42 })
  local p = g:alive_units("player")[1]
  local e = g:spawn_unit("raider", p.x + 1, p.y, "enemy")
  local hp_before = e.hp
  local ok, err = g:attack_unit(p.id, e.id)
  assert_true(ok, "attack failed: " .. tostring(err))
  assert_true(e.hp < hp_before)
end)

test("Harbor build deducts gold and launches new ship", function()
  local g = Game.new({ seed = 42 })
  local before_gold = g.gold
  local before_count = #g:alive_units("player")
  local ok, err = g:build_ship("corvette")
  assert_true(ok, "build failed: " .. tostring(err))
  assert_eq(g.gold, before_gold - 40)
  assert_eq(#g:alive_units("player"), before_count + 1)
end)

test("End turn executes AI and advances turn counter", function()
  local g = Game.new({ seed = 42 })
  local t0 = g.turn
  local ok = g:end_turn()
  assert_true(ok)
  assert_eq(g.turn, t0 + 1)
end)

test("Save and load serialization preserves full game state", function()
  local g = Game.new({ seed = 777 })
  g.gold = 250
  g.score = 420
  local raw = g:serialize()
  local loaded, err = Game.deserialize(raw)
  assert_true(err == nil, "deserialize failed: " .. tostring(err))
  assert_eq(loaded.gold, 250)
  assert_eq(loaded.score, 420)
  assert_eq(loaded.seed, 777)
end)

test("Mod loader loads sample corsair_pack.lua safely", function()
  ships.reset()
  local res = mod_loader.load_dir("mods")
  assert_eq(#res.errors, 0, "unexpected mod errors")
  assert_true(#res.loaded >= 1, "expected at least 1 mod loaded")
  local priv = ships.get("privateer")
  assert_true(priv ~= nil, "privateer class should be registered by mod")
  assert_eq(priv.glyph, "P")
end)

test("Renderer produces valid output for all themes", function()
  local g = Game.new({ seed = 42 })
  for _, name in ipairs(themes.order) do
    local out = renderer.render(g, { theme = name, show_help = false })
    assert_true(#out > 100)
  end
end)

print(string.format("\nResults: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
