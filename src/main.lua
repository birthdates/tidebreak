-- tidebreak: Tactical Naval Roguelite & Harbor Builder in Pure Lua
-- Part of tidebreak (GPL-3.0)

package.path = "./?.lua;./?/init.lua;" .. package.path

local Game       = require("src.engine.game")
local mod_loader = require("src.engine.mod_loader")
local map        = require("src.engine.map")
local renderer   = require("src.ui.renderer")
local themes     = require("src.ui.themes")
local fs         = require("src.util.fs")
local json       = require("src.util.json")

local data_dir    = fs.home_data_dir()
local save_path   = data_dir .. "/save.json"
local config_path = data_dir .. "/config.json"

local function load_config()
  local raw = fs.read_file(config_path)
  if raw then
    local cfg = json.decode(raw)
    if type(cfg) == "table" then return cfg end
  end
  return { theme = "ocean" }
end

local function save_config(cfg)
  fs.write_file(config_path, json.encode(cfg))
end

local function clear_screen()
  io.write("\27[2J\27[H")
end

local function read_key()
  local ch = io.read(1)
  if not ch then return "q" end
  if ch == "\27" then
    -- Attempt to read arrow escape sequence
    local next1 = io.read(1)
    if next1 == "[" then
      local next2 = io.read(1)
      if next2 == "A" then return "up"
      elseif next2 == "B" then return "down"
      elseif next2 == "C" then return "right"
      elseif next2 == "D" then return "left"
      end
    end
    return "esc"
  end
  return ch
end

local function parse_args(argv)
  local opts = { demo = false, help = false, theme = nil, seed = 4242 }
  local i = 1
  while i <= #argv do
    local a = argv[i]
    if a == "--demo" then
      opts.demo = true
    elseif a == "--help" or a == "-h" then
      opts.help = true
    elseif a == "--theme" and argv[i + 1] then
      opts.theme = argv[i + 1]
      i = i + 1
    elseif a == "--seed" and argv[i + 1] then
      opts.seed = tonumber(argv[i + 1]) or 4242
      i = i + 1
    end
    i = i + 1
  end
  return opts
end

local function main(argv)
  local opts = parse_args(argv or {})
  if opts.help then
    print("tidebreak v0.1.0 - Tactical Naval Roguelite & Harbor Builder")
    print("Usage: lua src/main.lua [options]")
    print("  --demo          Render a sample tactical frame and exit")
    print("  --theme NAME    Set theme (ocean, brass, nord)")
    print("  --seed N        Set deterministic map seed (default: 4242)")
    print("  --help, -h      Show this help message")
    return 0
  end

  local mod_info = mod_loader.load_dir("mods")
  local cfg = load_config()
  local theme_name = opts.theme or cfg.theme or "ocean"

  local game = Game.new({ seed = opts.seed })
  local state = {
    theme = theme_name,
    show_help = false,
    notice = (#mod_info.loaded > 0) and ("Loaded mods: " .. table.concat(mod_info.loaded, ", ")) or "Welcome aboard, Captain! Press ? for help.",
    notice_err = false,
  }

  if opts.demo then
    -- Advance a couple of actions so the demo frame looks lively
    local p = game:alive_units("player")[1]
    if p then game:move_unit(p.id, math.min(game.map.width, p.x + 1), p.y) end
    print(renderer.render(game, state))
    return 0
  end

  -- Interactive mode with raw tty
  local is_tty = (os.execute("test -t 0") == true)
  if is_tty then
    os.execute("stty -icanon -echo 2>/dev/null")
  end

  local function cleanup()
    if is_tty then
      os.execute("stty icanon echo 2>/dev/null")
    end
  end

  local ok, err = pcall(function()
    while true do
      clear_screen()
      io.write(renderer.render(game, state) .. "\n")
      io.flush()

      local key = read_key()
      state.notice = ""
      state.notice_err = false

      if key == "q" or key == "Q" then
        break
      elseif key == "?" then
        state.show_help = not state.show_help
      elseif key == "w" or key == "k" or key == "up" then
        game.cursor.y = math.max(1, game.cursor.y - 1)
      elseif key == "s" and state.show_help then
        state.show_help = false
      elseif key == "j" or key == "down" then
        game.cursor.y = math.min(game.map.height, game.cursor.y + 1)
      elseif key == "a" or key == "h" or key == "left" then
        game.cursor.x = math.max(1, game.cursor.x - 1)
      elseif key == "d" or key == "right" then
        game.cursor.x = math.min(game.map.width, game.cursor.x + 1)
      elseif key == "\t" then
        local u = game:cycle_unit(1)
        if u then state.notice = "Selected " .. u.name end
      elseif key == " " or key == "\n" or key == "\r" then
        local target = game:unit_at(game.cursor.x, game.cursor.y)
        if target and target.team == "player" then
          game.selected_id = target.id
          state.notice = "Selected " .. target.name
        elseif target and target.team == "enemy" then
          local aok, aerr = game:attack_unit(game.selected_id, target.id)
          if not aok then state.notice, state.notice_err = aerr, true end
        else
          local mok, merr = game:move_unit(game.selected_id, game.cursor.x, game.cursor.y)
          if not mok then state.notice, state.notice_err = merr, true end
        end
      elseif key == "1" then
        local bok, berr = game:build_ship("corvette")
        if not bok then state.notice, state.notice_err = berr, true end
      elseif key == "2" then
        local bok, berr = game:build_ship("frigate")
        if not bok then state.notice, state.notice_err = berr, true end
      elseif key == "3" then
        local bok, berr = game:build_ship("mortar")
        if not bok then state.notice, state.notice_err = berr, true end
      elseif key == "e" then
        local eok, eerr = game:end_turn()
        if not eok then state.notice, state.notice_err = eerr, true end
      elseif key == "u" then
        local uok, msg = game:undo()
        state.notice, state.notice_err = msg, not uok
      elseif key == "r" then
        local rok, msg = game:redo()
        state.notice, state.notice_err = msg, not rok
      elseif key == "t" then
        state.theme = themes.next(state.theme)
        cfg.theme = state.theme
        save_config(cfg)
        state.notice = "Theme switched to " .. themes.get(state.theme).name
      elseif key == "s" then
        local wok, werr = fs.write_file(save_path, game:serialize())
        if wok then
          state.notice = "Saved game to " .. save_path
        else
          state.notice, state.notice_err = "Save failed: " .. tostring(werr), true
        end
      elseif key == "l" then
        local raw, rerr = fs.read_file(save_path)
        if not raw then
          state.notice, state.notice_err = "No save file found at " .. save_path, true
        else
          local loaded, derr = Game.deserialize(raw)
          if loaded then
            game = loaded
            state.notice = "Loaded saved game!"
          else
            state.notice, state.notice_err = derr, true
          end
        end
      elseif key == "n" then
        game = Game.new({ seed = os.time() })
        state.notice = "Started a new campaign!"
      end
    end
  end)

  cleanup()
  if not ok then
    io.stderr:write("Error: " .. tostring(err) .. "\n")
    return 1
  end
  return 0
end

os.exit(main(arg))
