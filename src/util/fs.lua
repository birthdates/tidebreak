-- Lightweight filesystem & persistence helpers
-- Part of tidebreak (GPL-3.0)

local fs = {}

function fs.exists(path)
  local f = io.open(path, "r")
  if f then
    f:close()
    return true
  end
  return false
end

function fs.read_file(path)
  local f, err = io.open(path, "r")
  if not f then
    return nil, err
  end
  local data = f:read("*a")
  f:close()
  return data, nil
end

function fs.write_file(path, content)
  local f, err = io.open(path, "w")
  if not f then
    return false, err
  end
  local ok, werr = f:write(content)
  f:close()
  if not ok then
    return false, werr
  end
  return true, nil
end

function fs.mkdir_p(dir)
  if package.config:sub(1, 1) == "\\" then
    os.execute('mkdir "' .. dir .. '" 2>nul')
  else
    os.execute('mkdir -p "' .. dir .. '" 2>/dev/null')
  end
end

function fs.list_lua_files(dir)
  local files = {}
  local cmd
  if package.config:sub(1, 1) == "\\" then
    cmd = 'dir /b "' .. dir .. '\\*.lua" 2>nul'
  else
    cmd = 'ls -1 "' .. dir .. '"/*.lua 2>/dev/null'
  end
  local p = io.popen(cmd)
  if not p then return files end
  for line in p:lines() do
    local trimmed = line:gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed ~= "" then
      files[#files + 1] = trimmed
    end
  end
  p:close()
  table.sort(files)
  return files
end

function fs.home_data_dir()
  local home = os.getenv("HOME") or os.getenv("USERPROFILE") or "."
  local dir = home .. "/.tidebreak"
  fs.mkdir_p(dir)
  return dir
end

return fs
