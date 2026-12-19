-- Sandboxed Lua modding / plugin loader
-- Part of tidebreak (GPL-3.0)

local fs    = require("src.util.fs")
local ships = require("src.engine.ships")

local mod_loader = {}

local function make_sandbox(mod_name, loaded_mods)
  local env = {
    math = math,
    string = string,
    table = table,
    pairs = pairs,
    ipairs = ipairs,
    tonumber = tonumber,
    tostring = tostring,
    type = type,
    api = {
      register_ship = function(def)
        return ships.register(def)
      end,
      mod_name = mod_name,
      log = function(msg)
        loaded_mods.messages[#loaded_mods.messages + 1] =
          string.format("[%s] %s", mod_name, tostring(msg))
      end,
    },
  }
  return env
end

function mod_loader.load_dir(dir)
  local result = { loaded = {}, errors = {}, messages = {} }
  local files = fs.list_lua_files(dir)
  for _, path in ipairs(files) do
    local mod_name = path:match("([^/\\]+)%.lua$") or path
    local env = make_sandbox(mod_name, result)
    local chunk, err = loadfile(path, "t", env)
    if not chunk then
      result.errors[#result.errors + 1] = string.format("%s: %s", mod_name, tostring(err))
    else
      local ok, rerr = pcall(chunk)
      if not ok then
        result.errors[#result.errors + 1] = string.format("%s: %s", mod_name, tostring(rerr))
      else
        result.loaded[#result.loaded + 1] = mod_name
      end
    end
  end
  return result
end

return mod_loader
