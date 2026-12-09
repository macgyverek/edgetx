-- ModelHQ 0.7: SD-card widget for EdgeTX 2.12.6 with LVGL.
-- Uses the LVGL file decoder, not Bitmap.open() for display.
-- Native = exact 1:1, centered and clipped; otherwise fit with LVGL scaling.

local options = {
  { "Native", BOOL, 0 },
  { "Name", BOOL, 1 },
  { "Color", COLOR, lcd.RGB(0x222222) },
  { "Icon", BOOL, 1 },
  { "Line", BOOL, 1 },
  { "Accent", COLOR, lcd.RGB(0xCF3030) }
}

local PADDING, HEADER_HEIGHT = 10, 26

-- Aircraft from EdgeTX mask_model_setup (GPL-2.0); gear excluded using SVG outline.
local modelSettingsIcon = {
  {10,6,1,34},
  {11,6,1,136},
  {12,6,1,119},
  {10,7,1,85},
  {11,7,1,238},
  {12,7,1,221},
  {8,8,1,51},
  {9,8,1,85},
  {10,8,1,170},
  {11,8,1,255},
  {12,8,1,238},
  {13,8,1,136},
  {14,8,1,68},
  {6,9,1,85},
  {7,9,1,170},
  {8,9,1,221},
  {9,9,6,255},
  {15,9,1,221},
  {16,9,1,170},
  {17,9,1,85},
  {6,10,1,153},
  {7,10,10,255},
  {17,10,1,153},
  {6,11,1,153},
  {7,11,10,255},
  {17,11,1,153},
  {6,12,1,51},
  {7,12,3,85},
  {10,12,1,153},
  {11,12,2,238},
  {13,12,1,119},
  {14,12,3,85},
  {17,12,1,51},
  {10,13,1,102},
  {11,13,1,238},
  {12,13,1,221},
  {10,14,1,119},
  {11,14,1,238},
  {12,14,1,221},
  {9,15,1,136},
  {10,15,1,221},
  {11,15,2,255},
  {13,15,1,221},
  {14,15,1,119},
  {9,16,1,170},
  {10,16,4,255},
  {14,16,1,136},
  {9,17,1,102},
  {10,17,4,153},
  {14,17,1,85},
}

local function enabled(value)
  return value == true or value == 1
end

local function be32(s, offset)
  local a, b, c, d = string.byte(s, offset, offset + 3)
  return ((a * 256 + b) * 256 + c) * 256 + d
end

local function dimensions(path)
  -- Read only the PNG header: no second decoded image in Lua memory.
  local file = io.open(path, "r")
  if not file then return 0, 0 end
  local header = io.read(file, 24)
  io.close(file)
  if header and #header == 24 and
      string.sub(header, 1, 8) == "\137PNG\13\10\26\10" and
      string.sub(header, 13, 16) == "IHDR" then
    local w, h = be32(header, 17), be32(header, 21)
    if w > 0 and h > 0 and w <= 4096 and h <= 4096 then
      return w, h
    end
    return 0, 0
  end
  -- Other supported formats: probe dimensions only; never draw this bitmap.
  local bitmap = Bitmap.open(path)
  local w, h = Bitmap.getSize(bitmap)
  return w or 0, h or 0
end

local function imagePath(name)
  if not name or name == "" then return "" end
  if string.sub(name, 1, 1) == "/" then return name end
  return "/IMAGES/" .. name
end

local function rebuild(widget)
  lvgl.clear()
  local w, h = widget.zone.w, widget.zone.h
  if w <= 0 or h <= 0 then return end
  local opts = widget.options
  local color = opts.Color or COLOR_THEME_SECONDARY1
  local accent = opts.Accent or color
  local inset = math.min(PADDING, math.floor((math.min(w, h) - 1) / 2))
  local innerW, innerH = w - inset * 2, h - inset * 2
  local top = 0
  if enabled(opts.Name) and innerH >= 50 then
    top = HEADER_HEIGHT
    local fontHeight = 20
    local titleX = inset + 2
    local icon = enabled(opts.Icon) and innerW >= 70
    if icon then
      local iconX, iconY = inset, inset + 1
      for _, run in ipairs(modelSettingsIcon) do
        lvgl.hline({ x = iconX + run[1], y = iconY + run[2],
          w = run[3], h = 1, color = accent, opacity = run[4] })
      end
      titleX = iconX + 28
    end
    lvgl.label({ x = titleX, y = inset + math.max(0, math.floor((top - 2 - fontHeight) / 2)),
      w = math.max(1, w - inset - titleX - 2), h = fontHeight,
      text = widget.modelName, font = STDSIZE, color = color,
      align = icon and LEFT or CENTER })
    if enabled(opts.Line) then
      lvgl.hline({ x = titleX, y = inset + top - 2,
        w = math.max(1, w - inset - titleX - 2), h = 1, color = accent })
    end
  end
  local areaH = innerH - top
  if widget.imageW == 0 or widget.imageH == 0 then
    lvgl.label({ x = inset, y = inset + top + math.max(0, math.floor((areaH - 20) / 2)),
      w = innerW, h = math.min(20, areaH), font = SMLSIZE, color = color,
      align = CENTER, text = widget.path == "" and "No model image" or "Image unavailable" })
    return
  end
  -- A separate container clips a large native image below the title.
  local frame = lvgl.box({ x = inset, y = inset + top, w = innerW, h = areaH,
    borderPad = 0, scrollBar = false, scrollDir = lvgl.SCROLL_OFF })
  local iw, ih = innerW, areaH
  if enabled(widget.options.Native) then
    iw, ih = widget.imageW, widget.imageH
  end
  lvgl.image(frame, { x = math.floor((innerW - iw) / 2),
    y = math.floor((areaH - ih) / 2), w = iw, h = ih,
    file = widget.path, fill = false })
end

local function create(zone, opts)
  return { zone = zone, options = opts, dirty = true, nextCheck = 0,
    path = nil, modelName = "", imageW = 0, imageH = 0 }
end

local function update(widget, opts)
  widget.options = opts
  widget.dirty = true
end

local function refresh(widget)
  local now = getTime()
  -- Poll model metadata once per second, never reload a file each frame.
  if widget.dirty or now >= widget.nextCheck or now < widget.nextCheck - 100 then
    widget.nextCheck = now + 100
    local info = model.getInfo() or {}
    local path = imagePath(info.bitmap)
    local name = info.name or ""
    if path ~= widget.path then
      widget.path = path
      widget.imageW, widget.imageH = 0, 0
      if path ~= "" then
        widget.imageW, widget.imageH = dimensions(path)
      end
      widget.dirty = true
    end
    if name ~= widget.modelName then
      widget.modelName = name
      widget.dirty = true
    end
  end
  if widget.width ~= widget.zone.w or widget.height ~= widget.zone.h then
    widget.width, widget.height = widget.zone.w, widget.zone.h
    widget.dirty = true
  end
  if widget.dirty then
    rebuild(widget)
    widget.dirty = false
  end
end

return { name = "ModelHQ", options = options, useLvgl = true,
  create = create, update = update, refresh = refresh }
