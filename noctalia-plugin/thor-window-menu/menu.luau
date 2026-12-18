-- Focused-window action menu for niri on the Thor (top = DSI-2, bottom = DSI-1).

local TOP_OUTPUT = "DSI-2"
local BOTTOM_OUTPUT = "DSI-1"

local active = false
local generation = 0
local requestedId = nil
local targetId = nil
local targetOutput = nil

local function findWindow(windows, id)
  for _, win in ipairs(windows or {}) do
    if win.id == id then
      return win
    end
  end
  return nil
end

local function findWorkspace(workspaces, id)
  for _, ws in ipairs(workspaces or {}) do
    if ws.id == id then
      return ws
    end
  end
  return nil
end

local function focusedWorkspace(workspaces)
  for _, ws in ipairs(workspaces or {}) do
    if ws.is_focused then
      return ws
    end
  end
  return nil
end

-- niri's IPC does not expose an is_maximized_to_edges flag. A tiled window
-- maximized to edges fills its output exactly with no tile offset; a normal
-- tiled window keeps the configured gaps, and a floating window keeps its
-- floating offset.
local function isMaximized(win, output)
  if win == nil or win.is_floating then
    return false
  end
  local layout = win.layout
  local logical = output and output.logical
  if layout == nil or logical == nil then
    return false
  end
  local size = layout.tile_size
  local offset = layout.window_offset_in_tile
  if size == nil or offset == nil then
    return false
  end
  return math.abs(size[1] - logical.width) < 0.5
    and math.abs(size[2] - logical.height) < 0.5
    and math.abs(offset[1]) < 0.01
    and math.abs(offset[2]) < 0.01
end

local function displayName(outputName)
  if outputName == TOP_OUTPUT then
    return "Top screen"
  elseif outputName == BOTTOM_OUTPUT then
    return "Bottom screen"
  elseif outputName == "DP-1" then
    return "External display"
  end
  return outputName or "Unknown output"
end

local function renderEmpty(message)
  targetId = nil
  targetOutput = nil
  panel.render(ui.column({ gap = 8 }, {
    ui.label({ text = "Window menu", fontSize = 16, fontWeight = "bold" }),
    ui.label({ text = message, color = "on_surface/0.65" }),
  }))
end

local function actionButton(text, glyph, onClick)
  return ui.button({
    text = text,
    glyph = glyph,
    contentAlign = "start",
    controlSize = "lg",
    onClick = onClick,
  })
end

local function runAction(action, extra)
  local id = targetId
  if id == nil then
    return
  end
  local argv = { "niri", "msg", "action", action, "--id", tostring(id) }
  for _, arg in ipairs(extra or {}) do
    table.insert(argv, arg)
  end
  local ok = noctalia.runAsync(argv, function(result)
    if result.exitCode ~= 0 then
      noctalia.log("thor-window-menu: action failed: " .. (result.stderr or ""))
    end
  end)
  if not ok then
    noctalia.log("thor-window-menu: could not launch niri msg")
  end
  panel.close()
end

local function moveTo(outputName)
  runAction("move-window-to-monitor", { outputName })
end

local function sendToOtherScreen()
  if targetOutput == TOP_OUTPUT then
    moveTo(BOTTOM_OUTPUT)
  elseif targetOutput == BOTTOM_OUTPUT then
    moveTo(TOP_OUTPUT)
  end
end

function onSendTop()
  moveTo(TOP_OUTPUT)
end

function onSendBottom()
  moveTo(BOTTOM_OUTPUT)
end

function onToggleMax()
  runAction("maximize-window-to-edges")
end

function onCloseWindow()
  runAction("close-window")
end

local function renderMenu(windows, workspaces, outputs)
  local win = nil
  if requestedId ~= nil then
    win = findWindow(windows, requestedId)
  end
  if win == nil then
    -- The panel takes niri's focus when it opens; the focused workspace keeps
    -- its active_window_id, which is the fallback when no id was passed in.
    local ws = focusedWorkspace(workspaces)
    if ws ~= nil and ws.active_window_id ~= nil then
      win = findWindow(windows, ws.active_window_id)
    end
  end
  if win == nil then
    renderEmpty("No focused window")
    return
  end

  targetId = win.id
  local workspace = findWorkspace(workspaces, win.workspace_id)
  local outputName = workspace and workspace.output or nil
  targetOutput = outputName
  local output = outputName and outputs[outputName] or nil
  local maximized = isMaximized(win, output)

  local title = win.title
  if title == nil or title == "" then
    title = win.app_id or "Window"
  end

  local parts = {}
  if win.app_id ~= nil and win.app_id ~= "" then
    table.insert(parts, win.app_id)
  end
  if outputName ~= nil then
    table.insert(parts, displayName(outputName))
  end
  if maximized then
    table.insert(parts, "Maximized")
  elseif win.is_floating then
    table.insert(parts, "Floating")
  else
    table.insert(parts, "Windowed")
  end

  local children = {
    ui.label({ text = title, fontSize = 16, fontWeight = "bold", maxLines = 1 }),
    ui.label({ text = table.concat(parts, " / "), fontSize = 12, color = "on_surface/0.65", maxLines = 1 }),
    ui.separator({ spacing = 2 }),
  }

  if outputName == BOTTOM_OUTPUT then
    if outputs[TOP_OUTPUT] ~= nil then
      table.insert(children, actionButton("Send to top", "arrow-up", "onSendTop"))
    end
  elseif outputName == TOP_OUTPUT then
    if outputs[BOTTOM_OUTPUT] ~= nil then
      table.insert(children, actionButton("Send to bottom", "arrow-down", "onSendBottom"))
    end
  else
    if outputs[TOP_OUTPUT] ~= nil then
      table.insert(children, actionButton("Send to top", "arrow-up", "onSendTop"))
    end
    if outputs[BOTTOM_OUTPUT] ~= nil then
      table.insert(children, actionButton("Send to bottom", "arrow-down", "onSendBottom"))
    end
  end

  if maximized then
    table.insert(children, actionButton("Restore", "arrows-minimize", "onToggleMax"))
  else
    table.insert(children, actionButton("Maximize", "arrows-maximize", "onToggleMax"))
  end

  table.insert(children, ui.separator({ spacing = 2 }))
  table.insert(children, actionButton("Close window", "x", "onCloseWindow"))

  panel.render(ui.column({ gap = 8 }, children))
end

function onOpen(context)
  active = true
  generation = generation + 1
  local gen = generation
  requestedId = tonumber(context)
  if requestedId == nil and context ~= nil and context ~= "" then
    noctalia.log("thor-window-menu: ignoring non-numeric context: " .. tostring(context))
  end
  targetId = nil
  targetOutput = nil

  panel.render(ui.column({ gap = 8 }, {
    ui.label({ text = "Window menu", fontSize = 16, fontWeight = "bold" }),
    ui.label({ text = "Loading...", color = "on_surface/0.65" }),
  }))

  local windows, workspaces, outputs = nil, nil, nil
  local pending = 3
  local failed = false

  local function finish()
    if not active or gen ~= generation then
      return
    end
    pending = pending - 1
    if pending > 0 then
      return
    end
    if failed or windows == nil or workspaces == nil or outputs == nil then
      renderEmpty("Could not read window state from niri.")
      return
    end
    renderMenu(windows, workspaces, outputs)
  end

  local function ask(args, setter)
    local started = noctalia.runAsync(args, function(result)
      if not active or gen ~= generation then
        return
      end
      if result.exitCode ~= 0 then
        noctalia.log("thor-window-menu: " .. table.concat(args, " ") .. " failed: " .. (result.stderr or ""))
        failed = true
      else
        local value, err = noctalia.json.decode(result.stdout or "")
        if value == nil then
          noctalia.log("thor-window-menu: invalid JSON from niri: " .. tostring(err))
          failed = true
        else
          setter(value)
        end
      end
      finish()
    end)
    if not started then
      noctalia.log("thor-window-menu: could not launch " .. table.concat(args, " "))
      failed = true
      finish()
    end
  end

  ask({ "niri", "msg", "--json", "windows" }, function(value) windows = value end)
  ask({ "niri", "msg", "--json", "workspaces" }, function(value) workspaces = value end)
  ask({ "niri", "msg", "--json", "outputs" }, function(value) outputs = value end)
end

function onKey(chord, pressed)
  if not pressed or not active or targetId == nil then
    return
  end
  if chord == "Return" then
    onCloseWindow()
  elseif chord == "Up" then
    if targetOutput == TOP_OUTPUT or targetOutput == BOTTOM_OUTPUT then
      sendToOtherScreen()
    else
      moveTo(TOP_OUTPUT)
    end
  elseif chord == "Down" then
    if targetOutput == TOP_OUTPUT or targetOutput == BOTTOM_OUTPUT then
      sendToOtherScreen()
    else
      moveTo(BOTTOM_OUTPUT)
    end
  elseif chord == "Left" or chord == "Right" then
    onToggleMax()
  end
end

function onClose()
  active = false
  generation = generation + 1
  requestedId = nil
  targetId = nil
  targetOutput = nil
end
