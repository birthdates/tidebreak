-- Deterministic PRNG (32-bit LCG) for reproducible maps and benchmarks
-- Part of tidebreak (GPL-3.0)

local RNG = {}
RNG.__index = RNG

function RNG.new(seed)
  local s = math.floor(tonumber(seed) or 1337) % 2147483647
  if s <= 0 then s = 1337 end
  return setmetatable({ state = s }, RNG)
end

function RNG:next_int()
  self.state = (self.state * 48271) % 2147483647
  return self.state
end

function RNG:next_float()
  return (self:next_int() - 1) / 2147483646
end

function RNG:range(min_v, max_v)
  if max_v <= min_v then return min_v end
  return min_v + (self:next_int() % (max_v - min_v + 1))
end

function RNG:choice(list)
  if #list == 0 then return nil end
  return list[self:range(1, #list)]
end

return RNG
