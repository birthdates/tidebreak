-- Procedural nautical grid map generator
-- Part of tidebreak (GPL-3.0)

local map = {}

map.WATER   = "water"
map.SHALLOW = "shallow"
map.ROCK    = "rock"
map.SALVAGE = "salvage"
map.HARBOR  = "harbor"
map.MINE    = "mine"

function map.generate(width, height, rng, wave)
  wave = wave or 1
  local grid = {}
  for y = 1, height do
    local row = {}
    for x = 1, width do
      row[x] = map.WATER
    end
    grid[y] = row
  end

  -- Place player harbor on left edge (mid-height)
  local hy = math.floor(height / 2)
  grid[hy][1] = map.HARBOR
  if hy + 1 <= height then grid[hy + 1][1] = map.HARBOR end

  -- Place rock/reef islands in the middle columns
  local rock_count = math.min(math.floor(width * height * 0.11), 24)
  local placed = 0
  local attempts = 0
  while placed < rock_count and attempts < rock_count * 12 do
    attempts = attempts + 1
    local x = rng:range(3, width - 2)
    local y = rng:range(1, height)
    if grid[y][x] == map.WATER then
      grid[y][x] = map.ROCK
      placed = placed + 1
      -- Add adjacent shallow water
      local dirs = {{1,0},{-1,0},{0,1},{0,-1}}
      for _, d in ipairs(dirs) do
        local nx, ny = x + d[1], y + d[2]
        if nx >= 2 and nx <= width - 1 and ny >= 1 and ny <= height then
          if grid[ny][nx] == map.WATER and rng:next_float() < 0.45 then
            grid[ny][nx] = map.SHALLOW
          end
        end
      end
    end
  end

  -- Place salvage crates
  local salvage_count = rng:range(2, 4)
  for _ = 1, salvage_count do
    for _ = 1, 20 do
      local x = rng:range(3, width - 2)
      local y = rng:range(1, height)
      if grid[y][x] == map.WATER or grid[y][x] == map.SHALLOW then
        grid[y][x] = map.SALVAGE
        break
      end
    end
  end

  -- Place sea mines on wave >= 2
  local mine_count = math.min(wave - 1, 4)
  for _ = 1, mine_count do
    for _ = 1, 20 do
      local x = rng:range(4, width - 3)
      local y = rng:range(1, height)
      if grid[y][x] == map.WATER then
        grid[y][x] = map.MINE
        break
      end
    end
  end

  return {
    width = width,
    height = height,
    tiles = grid,
  }
end

function map.in_bounds(m, x, y)
  return x >= 1 and x <= m.width and y >= 1 and y <= m.height
end

function map.is_passable(m, x, y)
  if not map.in_bounds(m, x, y) then return false end
  return m.tiles[y][x] ~= map.ROCK
end

function map.manhattan(x1, y1, x2, y2)
  return math.abs(x1 - x2) + math.abs(y1 - y2)
end

return map
