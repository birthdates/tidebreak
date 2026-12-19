-- Interactive ANSI terminal renderer for tidebreak
-- Part of tidebreak (GPL-3.0)

local map    = require("src.engine.map")
local themes = require("src.ui.themes")
local ships  = require("src.engine.ships")

local renderer = {}

local function tile_char(t)
  if t == map.WATER then return "~"
  elseif t == map.SHALLOW then return "≈"
  elseif t == map.ROCK then return "▲"
  elseif t == map.HARBOR then return "H"
  elseif t == map.SALVAGE then return "$"
  elseif t == map.MINE then return "¤"
  end
  return "."
end

local function hp_bar(hp, max_hp, width)
  width = width or 10
  local filled = math.floor((hp / math.max(1, max_hp)) * width + 0.5)
  if filled < 0 then filled = 0 end
  if filled > width then filled = width end
  return string.rep("█", filled) .. string.rep("░", width - filled)
end

function renderer.render(game, state)
  state = state or {}
  local t = themes.get(state.theme or "ocean")
  local R = themes.reset
  local lines = {}

  -- Header
  local hdr = string.format(
    "%s⚓ TIDEBREAK%s  %sWave %d/5  |  Turn %d  |  Gold %dg  |  Score %d  |  Theme: %s%s",
    t.title, R, t.accent, game.wave, game.turn, game.gold, game.score, t.name, R
  )
  lines[#lines + 1] = hdr
  lines[#lines + 1] = t.border .. string.rep("─", 74) .. R

  local sel = game:get_unit(game.selected_id)

  -- Map rows paired with side panel
  local side = {}
  if sel then
    side[#side + 1] = t.title .. "SELECTED VESSEL" .. R
    side[#side + 1] = string.format("%s%s [%s]%s", t.good, sel.name, sel.glyph, R)
    side[#side + 1] = string.format("%sHP:%s %s %d/%d", t.muted, R, hp_bar(sel.hp, sel.max_hp, 8), sel.hp, sel.max_hp)
    side[#side + 1] = string.format("%sAP:%s %d/%d  %sDMG:%s %d", t.muted, R, sel.ap, sel.max_ap, t.muted, R, sel.damage)
    side[#side + 1] = string.format("%sMOV:%s %d   %sRNG:%s %d", t.muted, R, sel.move_range, t.muted, R, sel.attack_range)
  else
    side[#side + 1] = t.muted .. "No vessel selected" .. R
  end
  side[#side + 1] = ""
  side[#side + 1] = t.title .. "FLEET STATUS" .. R
  side[#side + 1] = string.format("%sAllies:%s %d   %sEnemies:%s %d",
    t.good, R, #game:alive_units("player"),
    t.bad, R, #game:alive_units("enemy"))
  side[#side + 1] = string.format("%sSunk:%s %d     %sSalvage:%s %d",
    t.accent, R, game.stats.ships_sunk,
    t.accent, R, game.stats.salvage_collected)
  side[#side + 1] = ""
  side[#side + 1] = t.title .. "HARBOR BUILD" .. R
  side[#side + 1] = t.muted .. "1:Corv(40g) 2:Frig(60g) 3:Mort(75g)" .. R

  local m = game.map
  lines[#lines + 1] = t.border .. "┌" .. string.rep("───", m.width) .. "┐" .. R .. "  " .. (side[1] or "")

  for y = 1, m.height do
    local row = { t.border .. "│" .. R }
    for x = 1, m.width do
      local u = game:unit_at(x, y)
      local is_cur = (game.cursor.x == x and game.cursor.y == y)
      local is_move = false
      local is_atk = false
      if sel and sel.ap > 0 and game.phase == "player" then
        local d = map.manhattan(sel.x, sel.y, x, y)
        if not u and map.is_passable(m, x, y) and d >= 1 and d <= sel.move_range then
          is_move = true
        elseif u and u.team == "enemy" and d <= sel.attack_range then
          is_atk = true
        end
      end

      local ch = tile_char(m.tiles[y][x])
      local style = t.water
      if m.tiles[y][x] == map.SHALLOW then style = t.shallow
      elseif m.tiles[y][x] == map.ROCK then style = t.rock
      elseif m.tiles[y][x] == map.HARBOR then style = t.harbor
      elseif m.tiles[y][x] == map.SALVAGE then style = t.salvage
      elseif m.tiles[y][x] == map.MINE then style = t.mine
      end

      if is_move then style = t.move_hint end
      if is_atk then style = t.attack_hint end

      if u then
        ch = u.glyph
        style = (u.team == "player") and t.player or t.enemy
      end
      if is_cur then
        style = t.cursor
      end

      row[#row + 1] = style .. " " .. ch .. " " .. R
    end
    row[#row + 1] = t.border .. "│" .. R .. "  " .. (side[y + 1] or "")
    lines[#lines + 1] = table.concat(row)
  end

  lines[#lines + 1] = t.border .. "└" .. string.rep("───", m.width) .. "┘" .. R .. "  " .. (side[m.height + 2] or "")

  -- Combat Log
  lines[#lines + 1] = t.border .. string.rep("─", 74) .. R
  local start_idx = math.max(1, #game.log - 3)
  for i = start_idx, #game.log do
    lines[#lines + 1] = t.muted .. game.log[i] .. R
  end

  -- Status / Notice bar
  if state.notice and state.notice ~= "" then
    local nc = state.notice_err and t.bad or t.good
    lines[#lines + 1] = nc .. "▸ " .. state.notice .. R
  end

  -- Footer shortcuts
  lines[#lines + 1] = t.border .. string.rep("─", 74) .. R
  lines[#lines + 1] = t.muted ..
    "WASD/hjkl Move  Space/Enter Act  Tab Next  e EndTurn  u/r Undo/Redo  t Theme  s Save  l Load  ? Help  q Quit" .. R

  -- Overlay: Help
  if state.show_help then
    lines[#lines + 1] = ""
    lines[#lines + 1] = t.title .. "  [?] TIDEBREAK HELP" .. R
    lines[#lines + 1] = t.text  .. "  WASD / hjkl : Move cursor on the tactical grid" .. R
    lines[#lines + 1] = t.text  .. "  Enter/Space : Sail selected ship to cursor, or fire on enemy" .. R
    lines[#lines + 1] = t.text  .. "  Tab         : Cycle active player vessel" .. R
    lines[#lines + 1] = t.text  .. "  1 / 2 / 3   : Build Corvette (40g), Frigate (60g), Mortar (75g)" .. R
    lines[#lines + 1] = t.text  .. "  e           : End turn (runs AI enemy fleet)" .. R
    lines[#lines + 1] = t.text  .. "  u / r       : Undo / Redo last player action" .. R
    lines[#lines + 1] = t.text  .. "  t           : Cycle color theme (Ocean, Brass, Nord)" .. R
    lines[#lines + 1] = t.text  .. "  s / l       : Save / Load game state (~/.tidebreak/save.json)" .. R
    lines[#lines + 1] = t.text  .. "  q           : Quit game" .. R
  end

  if game.phase == "victory" then
    lines[#lines + 1] = ""
    lines[#lines + 1] = t.good .. themes.bold .. "  ★ VICTORY! You secured the strait! Final Score: " .. game.score .. " (Press n for new game, q to quit)" .. R
  elseif game.phase == "defeat" then
    lines[#lines + 1] = ""
    lines[#lines + 1] = t.bad .. themes.bold .. "  ✖ DEFEAT! Harbor fell on Wave " .. game.wave .. ". Score: " .. game.score .. " (Press n for new game, q to quit)" .. R
  end

  return table.concat(lines, "\n")
end

return renderer
