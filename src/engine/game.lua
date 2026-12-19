-- Core turn-based tactical naval simulation engine
-- Part of tidebreak (GPL-3.0)

local RNG   = require("src.util.rng")
local json  = require("src.util.json")
local map   = require("src.engine.map")
local ships = require("src.engine.ships")

local Game = {}
Game.__index = Game

local function deep_copy(t, seen)
  if type(t) ~= "table" then return t end
  seen = seen or {}
  if seen[t] then return seen[t] end
  local out = {}
  seen[t] = out
  for k, v in pairs(t) do
    out[deep_copy(k, seen)] = deep_copy(v, seen)
  end
  return out
end

function Game.new(opts)
  opts = opts or {}
  local seed = tonumber(opts.seed) or 4242
  local width = tonumber(opts.width) or 14
  local height = tonumber(opts.height) or 9
  local self = setmetatable({
    seed = seed,
    rng = RNG.new(seed),
    wave = 1,
    turn = 1,
    gold = 90,
    score = 0,
    phase = "player", -- "player" | "enemy" | "victory" | "defeat"
    map = nil,
    units = {},
    next_uid = 1,
    selected_id = nil,
    cursor = { x = 2, y = math.floor(height / 2) },
    log = {},
    undo_stack = {},
    redo_stack = {},
    max_undo = 32,
    stats = {
      ships_sunk = 0,
      salvage_collected = 0,
      damage_dealt = 0,
      damage_taken = 0,
      turns_played = 0,
    },
    hooks = {},
  }, Game)

  self:setup_wave(1, true, width, height)
  return self
end

function Game:add_log(msg)
  local entry = string.format("[T%d] %s", self.turn, msg)
  self.log[#self.log + 1] = entry
  if #self.log > 80 then
    table.remove(self.log, 1)
  end
end

function Game:on(event, fn)
  if not self.hooks[event] then self.hooks[event] = {} end
  self.hooks[event][#self.hooks[event] + 1] = fn
end

function Game:emit(event, ...)
  local list = self.hooks[event]
  if not list then return end
  for _, fn in ipairs(list) do
    pcall(fn, self, ...)
  end
end

function Game:spawn_unit(class_id, x, y, team_override)
  local def = ships.get(class_id)
  if not def then
    return nil, "Unknown ship class: " .. tostring(class_id)
  end
  local u = {
    id = self.next_uid,
    class_id = def.id,
    name = def.name,
    glyph = def.glyph,
    team = team_override or def.team,
    x = x,
    y = y,
    hp = def.max_hp,
    max_hp = def.max_hp,
    ap = def.ap,
    max_ap = def.ap,
    move_range = def.move_range,
    attack_range = def.attack_range,
    damage = def.damage,
    reward = def.reward or 30,
    alive = true,
  }
  self.next_uid = self.next_uid + 1
  self.units[#self.units + 1] = u
  return u, nil
end

function Game:unit_at(x, y)
  for _, u in ipairs(self.units) do
    if u.alive and u.x == x and u.y == y then
      return u
    end
  end
  return nil
end

function Game:get_unit(id)
  for _, u in ipairs(self.units) do
    if u.alive and u.id == id then
      return u
    end
  end
  return nil
end

function Game:alive_units(team)
  local out = {}
  for _, u in ipairs(self.units) do
    if u.alive and (not team or u.team == team) then
      out[#out + 1] = u
    end
  end
  return out
end

function Game:setup_wave(wave_num, fresh_fleet, width, height)
  self.wave = wave_num
  self.phase = "player"
  local w = width or (self.map and self.map.width) or 14
  local h = height or (self.map and self.map.height) or 9
  self.map = map.generate(w, h, self.rng, wave_num)

  if fresh_fleet then
    self.units = {}
    self.next_uid = 1
    local my = math.floor(h / 2)
    self:spawn_unit("ironclad", 2, my, "player")
    self:spawn_unit("frigate", 2, math.max(1, my - 2), "player")
    self:spawn_unit("corvette", 3, math.min(h, my + 2), "player")
    self:add_log("Fleet deployed at Ironbreak Harbor. Hold the strait!")
  else
    -- Reposition surviving player ships near harbor and heal +3 HP
    local survivors = self:alive_units("player")
    self.units = {}
    local idx = 1
    for _, u in ipairs(survivors) do
      u.hp = math.min(u.max_hp, u.hp + 3)
      u.ap = u.max_ap
      u.x = 2
      u.y = math.min(h, math.max(1, 2 + (idx - 1) * 2))
      self.units[#self.units + 1] = u
      idx = idx + 1
    end
    self:add_log(string.format("Wave %d approaching! Surviving hulls repaired +3 HP.", wave_num))
  end

  -- Spawn enemy wave on the right side
  local enemy_count = 2 + wave_num
  if enemy_count > 7 then enemy_count = 7 end
  for i = 1, enemy_count do
    local cls = "raider"
    if wave_num >= 3 and i == 1 then
      cls = "dreadnought"
    elseif i % 2 == 0 or wave_num >= 2 then
      cls = "gunboat"
    end
    for _ = 1, 30 do
      local ex = self.rng:range(w - 3, w)
      local ey = self.rng:range(1, h)
      if map.is_passable(self.map, ex, ey) and not self:unit_at(ex, ey) then
        self:spawn_unit(cls, ex, ey, "enemy")
        break
      end
    end
  end

  local players = self:alive_units("player")
  if #players > 0 then
    self.selected_id = players[1].id
    self.cursor = { x = players[1].x, y = players[1].y }
  end
  self.undo_stack = {}
  self.redo_stack = {}
  self:emit("wave_start", wave_num)
end

function Game:snapshot()
  return {
    seed = self.seed,
    rng_state = self.rng.state,
    wave = self.wave,
    turn = self.turn,
    gold = self.gold,
    score = self.score,
    phase = self.phase,
    map = deep_copy(self.map),
    units = deep_copy(self.units),
    next_uid = self.next_uid,
    selected_id = self.selected_id,
    cursor = { x = self.cursor.x, y = self.cursor.y },
    log = deep_copy(self.log),
    stats = deep_copy(self.stats),
  }
end

function Game:restore(snap)
  self.seed = snap.seed
  self.rng.state = snap.rng_state
  self.wave = snap.wave
  self.turn = snap.turn
  self.gold = snap.gold
  self.score = snap.score
  self.phase = snap.phase
  self.map = deep_copy(snap.map)
  self.units = deep_copy(snap.units)
  self.next_uid = snap.next_uid
  self.selected_id = snap.selected_id
  self.cursor = { x = snap.cursor.x, y = snap.cursor.y }
  self.log = deep_copy(snap.log)
  self.stats = deep_copy(snap.stats)
end

function Game:push_undo()
  self.undo_stack[#self.undo_stack + 1] = self:snapshot()
  if #self.undo_stack > self.max_undo then
    table.remove(self.undo_stack, 1)
  end
  self.redo_stack = {}
end

function Game:undo()
  if #self.undo_stack == 0 then
    return false, "Nothing to undo."
  end
  self.redo_stack[#self.redo_stack + 1] = self:snapshot()
  local snap = table.remove(self.undo_stack)
  self:restore(snap)
  return true, "Reverted last action."
end

function Game:redo()
  if #self.redo_stack == 0 then
    return false, "Nothing to redo."
  end
  self.undo_stack[#self.undo_stack + 1] = self:snapshot()
  local snap = table.remove(self.redo_stack)
  self:restore(snap)
  return true, "Reapplied action."
end

function Game:can_move(unit, tx, ty)
  if not unit or not unit.alive then return false, "No active unit selected." end
  if unit.ap <= 0 then return false, unit.name .. " has no AP left." end
  if not map.is_passable(self.map, tx, ty) then return false, "Tile is impassable reef." end
  if self:unit_at(tx, ty) then return false, "Tile is occupied." end
  local dist = map.manhattan(unit.x, unit.y, tx, ty)
  if dist == 0 or dist > unit.move_range then
    return false, string.format("Out of move range (%d/%d).", dist, unit.move_range)
  end
  return true, nil
end

function Game:move_unit(unit_id, tx, ty)
  if self.phase ~= "player" then return false, "Not player turn." end
  local unit = self:get_unit(unit_id)
  local ok, err = self:can_move(unit, tx, ty)
  if not ok then return false, err end

  self:push_undo()
  unit.x = tx
  unit.y = ty
  unit.ap = unit.ap - 1
  self.cursor.x = tx
  self.cursor.y = ty

  local tile = self.map.tiles[ty][tx]
  if tile == map.SALVAGE then
    local bonus = 30 + self.wave * 5
    self.gold = self.gold + bonus
    self.score = self.score + bonus
    self.stats.salvage_collected = self.stats.salvage_collected + 1
    self.map.tiles[ty][tx] = map.WATER
    self:add_log(string.format("%s salvaged +%d gold!", unit.name, bonus))
  elseif tile == map.MINE then
    local dmg = 4
    unit.hp = math.max(0, unit.hp - dmg)
    self.stats.damage_taken = self.stats.damage_taken + dmg
    self.map.tiles[ty][tx] = map.WATER
    self:add_log(string.format("%s struck a sea mine for %d dmg!", unit.name, dmg))
    if unit.hp <= 0 then
      unit.alive = false
      self:add_log(unit.name .. " was sunk by a mine!")
    end
  elseif tile == map.HARBOR then
    if unit.hp < unit.max_hp then
      unit.hp = math.min(unit.max_hp, unit.hp + 2)
      self:add_log(unit.name .. " docked and repaired +2 HP.")
    end
  else
    self:add_log(string.format("%s sailed to (%d,%d).", unit.name, tx, ty))
  end

  self:check_end_state()
  self:emit("unit_moved", unit, tx, ty)
  return true, nil
end

function Game:can_attack(attacker, target)
  if not attacker or not attacker.alive then return false, "No active attacker." end
  if not target or not target.alive then return false, "Invalid target." end
  if attacker.team == target.team then return false, "Cannot fire on allied ships." end
  if attacker.ap <= 0 then return false, attacker.name .. " has no AP left." end
  local dist = map.manhattan(attacker.x, attacker.y, target.x, target.y)
  if dist > attacker.attack_range then
    return false, string.format("Target out of range (%d/%d).", dist, attacker.attack_range)
  end
  return true, nil
end

function Game:attack_unit(attacker_id, target_id)
  local attacker = self:get_unit(attacker_id)
  local target = self:get_unit(target_id)
  local ok, err = self:can_attack(attacker, target)
  if not ok then return false, err end

  if self.phase == "player" then
    self:push_undo()
  end

  local dmg = attacker.damage
  -- Shallow water grants +1 defensive cover if target is on shallow
  if self.map.tiles[target.y][target.x] == map.SHALLOW and dmg > 1 then
    dmg = dmg - 1
  end

  target.hp = math.max(0, target.hp - dmg)
  attacker.ap = attacker.ap - 1

  if attacker.team == "player" then
    self.stats.damage_dealt = self.stats.damage_dealt + dmg
  else
    self.stats.damage_taken = self.stats.damage_taken + dmg
  end

  self:add_log(string.format("%s hits %s for %d dmg (%d/%d HP).",
    attacker.name, target.name, dmg, target.hp, target.max_hp))

  if target.hp <= 0 then
    target.alive = false
    if target.team == "enemy" then
      self.gold = self.gold + target.reward
      self.score = self.score + target.reward * 2
      self.stats.ships_sunk = self.stats.ships_sunk + 1
      self:add_log(string.format("SUNK! %s destroyed (+%dg).", target.name, target.reward))
    else
      self:add_log(string.format("LOST! %s went under!", target.name))
    end
  end

  self:check_end_state()
  self:emit("unit_attacked", attacker, target, dmg)
  return true, nil
end

function Game:build_ship(class_id)
  if self.phase ~= "player" then return false, "Not player turn." end
  local def = ships.get(class_id)
  if not def or def.team ~= "player" then
    return false, "Invalid player ship class: " .. tostring(class_id)
  end
  if self.gold < def.cost then
    return false, string.format("Need %dg to launch %s (have %dg).", def.cost, def.name, self.gold)
  end
  -- Find an open tile adjacent to harbor
  local spawn_x, spawn_y = nil, nil
  for y = 1, self.map.height do
    for x = 1, 3 do
      if map.is_passable(self.map, x, y) and not self:unit_at(x, y) then
        spawn_x, spawn_y = x, y
        break
      end
    end
    if spawn_x then break end
  end
  if not spawn_x then
    return false, "Harbor approach is blocked! Clear a tile near column 1-3."
  end

  self:push_undo()
  self.gold = self.gold - def.cost
  local u = self:spawn_unit(class_id, spawn_x, spawn_y, "player")
  self.selected_id = u.id
  self.cursor = { x = u.x, y = u.y }
  self:add_log(string.format("Launched %s from harbor (-%dg).", u.name, def.cost))
  return true, nil
end

function Game:cycle_unit(delta)
  local list = self:alive_units("player")
  if #list == 0 then return nil end
  delta = delta or 1
  local idx = 1
  for i, u in ipairs(list) do
    if u.id == self.selected_id then
      idx = i
      break
    end
  end
  idx = ((idx - 1 + delta) % #list) + 1
  self.selected_id = list[idx].id
  self.cursor = { x = list[idx].x, y = list[idx].y }
  return list[idx]
end

function Game:check_end_state()
  local players = self:alive_units("player")
  local enemies = self:alive_units("enemy")
  if #players == 0 then
    self.phase = "defeat"
    self:add_log("Fleet lost! Harbor fell on Wave " .. self.wave .. ".")
  elseif #enemies == 0 then
    self.score = self.score + self.wave * 100
    if self.wave >= 5 then
      self.phase = "victory"
      self:add_log("VICTORY! The strait is secured!")
    else
      self:setup_wave(self.wave + 1, false)
    end
  end
end

function Game:run_enemy_turn()
  if self.phase ~= "player" and self.phase ~= "enemy" then return end
  self.phase = "enemy"
  local enemies = self:alive_units("enemy")
  for _, e in ipairs(enemies) do
    if e.alive then
      e.ap = e.max_ap
      local players = self:alive_units("player")
      if #players == 0 then break end
      -- Pick closest player ship
      local target = players[1]
      local best_d = map.manhattan(e.x, e.y, target.x, target.y)
      for i = 2, #players do
        local d = map.manhattan(e.x, e.y, players[i].x, players[i].y)
        if d < best_d then
          best_d = d
          target = players[i]
        end
      end

      -- Move closer if out of range
      if best_d > e.attack_range and e.ap > 0 then
        local bx, by, bd = e.x, e.y, best_d
        for dy = -e.move_range, e.move_range do
          for dx = -e.move_range, e.move_range do
            local dist = math.abs(dx) + math.abs(dy)
            if dist >= 1 and dist <= e.move_range then
              local nx, ny = e.x + dx, e.y + dy
              if map.is_passable(self.map, nx, ny) and not self:unit_at(nx, ny) then
                local td = map.manhattan(nx, ny, target.x, target.y)
                if td < bd then
                  bd = td
                  bx, by = nx, ny
                end
              end
            end
          end
        end
        if bx ~= e.x or by ~= e.y then
          e.x = bx
          e.y = by
          e.ap = e.ap - 1
          best_d = bd
        end
      end

      -- Attack if in range
      while e.alive and target.alive and e.ap > 0 and best_d <= e.attack_range do
        self:attack_unit(e.id, target.id)
        if self.phase == "defeat" then return end
      end
    end
  end

  if self.phase == "enemy" then
    self.turn = self.turn + 1
    self.stats.turns_played = self.stats.turns_played + 1
    self.phase = "player"
    for _, p in ipairs(self:alive_units("player")) do
      p.ap = p.max_ap
    end
    self:add_log("--- Your turn ---")
  end
end

function Game:end_turn()
  if self.phase ~= "player" then return false, "Game is over or enemy is acting." end
  self:push_undo()
  self:run_enemy_turn()
  return true, nil
end

function Game:serialize()
  return json.encode(self:snapshot())
end

function Game.deserialize(str)
  local data, err = json.decode(str)
  if not data then
    return nil, "Failed to parse save file: " .. tostring(err)
  end
  local g = Game.new({ seed = data.seed or 4242 })
  local ok, rerr = pcall(g.restore, g, data)
  if not ok then
    return nil, "Corrupted save data: " .. tostring(rerr)
  end
  return g, nil
end

return Game
