-- ANSI 24-bit color themes for tidebreak
-- Part of tidebreak (GPL-3.0)

local themes = {}

local function fg(r, g, b)
  return string.format("\27[38;2;%d;%d;%dm", r, g, b)
end

local function bg(r, g, b)
  return string.format("\27[48;2;%d;%d;%dm", r, g, b)
end

themes.reset = "\27[0m"
themes.bold  = "\27[1m"
themes.dim   = "\27[2m"

themes.list = {
  ocean = {
    name = "Ocean",
    water = fg(46, 134, 171) .. bg(11, 29, 44),
    shallow = fg(86, 180, 200) .. bg(19, 48, 66),
    rock = fg(160, 152, 138) .. bg(52, 49, 45),
    harbor = fg(245, 203, 92) .. bg(38, 49, 64),
    salvage = fg(255, 214, 102) .. bg(18, 42, 58),
    mine = fg(240, 84, 84) .. bg(38, 18, 24),
    player = fg(92, 240, 200) .. bg(18, 52, 68),
    enemy = fg(255, 98, 98) .. bg(58, 22, 28),
    cursor = bg(70, 110, 145) .. fg(255, 255, 255),
    move_hint = bg(22, 68, 88) .. fg(130, 220, 245),
    attack_hint = bg(88, 30, 38) .. fg(255, 140, 140),
    border = fg(66, 130, 160),
    title = fg(110, 220, 245) .. themes.bold,
    accent = fg(245, 203, 92),
    muted = fg(125, 150, 168),
    good = fg(100, 230, 165),
    bad = fg(255, 105, 105),
    text = fg(224, 236, 245),
  },
  brass = {
    name = "Brass & Slate",
    water = fg(90, 120, 135) .. bg(24, 28, 34),
    shallow = fg(125, 160, 170) .. bg(34, 42, 48),
    rock = fg(188, 162, 122) .. bg(56, 46, 36),
    harbor = fg(240, 180, 90) .. bg(48, 38, 28),
    salvage = fg(250, 210, 110) .. bg(38, 34, 28),
    mine = fg(235, 90, 70) .. bg(48, 22, 22),
    player = fg(110, 230, 180) .. bg(28, 48, 44),
    enemy = fg(255, 115, 95) .. bg(56, 26, 24),
    cursor = bg(140, 108, 62) .. fg(255, 250, 235),
    move_hint = bg(44, 62, 72) .. fg(180, 215, 225),
    attack_hint = bg(88, 36, 30) .. fg(255, 155, 135),
    border = fg(180, 145, 88),
    title = fg(245, 200, 115) .. themes.bold,
    accent = fg(115, 220, 195),
    muted = fg(145, 140, 132),
    good = fg(120, 230, 155),
    bad = fg(250, 105, 90),
    text = fg(235, 228, 215),
  },
  nord = {
    name = "Arctic Nord",
    water = fg(129, 161, 193) .. bg(36, 42, 54),
    shallow = fg(136, 192, 208) .. bg(46, 56, 70),
    rock = fg(175, 182, 195) .. bg(67, 76, 94),
    harbor = fg(235, 203, 139) .. bg(59, 66, 82),
    salvage = fg(235, 203, 139) .. bg(46, 52, 64),
    mine = fg(191, 97, 106) .. bg(58, 38, 44),
    player = fg(163, 190, 140) .. bg(46, 58, 52),
    enemy = fg(208, 135, 112) .. bg(62, 42, 42),
    cursor = bg(94, 129, 172) .. fg(236, 239, 244),
    move_hint = bg(59, 78, 98) .. fg(136, 192, 208),
    attack_hint = bg(88, 48, 56) .. fg(235, 160, 160),
    border = fg(94, 129, 172),
    title = fg(136, 192, 208) .. themes.bold,
    accent = fg(235, 203, 139),
    muted = fg(126, 138, 158),
    good = fg(163, 190, 140),
    bad = fg(191, 97, 106),
    text = fg(229, 233, 240),
  },
}

themes.order = { "ocean", "brass", "nord" }

function themes.get(name)
  return themes.list[name] or themes.list.ocean
end

function themes.next(name)
  for i, k in ipairs(themes.order) do
    if k == name then
      return themes.order[(i % #themes.order) + 1]
    end
  end
  return themes.order[1]
end

return themes
