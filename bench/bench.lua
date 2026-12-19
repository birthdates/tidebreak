-- Reproducible headless simulation benchmark for tidebreak
-- Part of tidebreak (GPL-3.0)

package.path = "./?.lua;./?/init.lua;" .. package.path

local Game     = require("src.engine.game")
local renderer = require("src.ui.renderer")

local function bench(name, iterations, fn)
  collectgarbage("collect")
  local mem_before = collectgarbage("count")
  local t0 = os.clock()
  fn(iterations)
  local elapsed = os.clock() - t0
  local mem_after = collectgarbage("count")
  print(string.format("%-30s %6d ops | %7.3f ms total | %6.1f ops/sec | Δmem %+.1f KB",
    name, iterations, elapsed * 1000, iterations / math.max(elapsed, 1e-6), mem_after - mem_before))
end

print("tidebreak benchmark (" .. _VERSION .. ")")
print(string.rep("-", 86))

bench("New game + map generation", 1000, function(n)
  for i = 1, n do
    local _ = Game.new({ seed = i })
  end
end)

bench("Full AI enemy turns", 500, function(n)
  local g = Game.new({ seed = 42 })
  for _ = 1, n do
    if g.phase ~= "player" then g = Game.new({ seed = 42 }) end
    g:end_turn()
  end
end)

bench("Save/Load JSON round-trip", 500, function(n)
  local g = Game.new({ seed = 42 })
  for _ = 1, n do
    local raw = g:serialize()
    local _ = Game.deserialize(raw)
  end
end)

bench("ANSI frame render", 1000, function(n)
  local g = Game.new({ seed = 42 })
  local state = { theme = "ocean", show_help = false }
  for _ = 1, n do
    local _ = renderer.render(g, state)
  end
end)
