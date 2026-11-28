local api = require("api")
local emote = require("emote")
local status = require("status")
local store = require("store")

local M = {}

local POLL_MS = 1500
local MAX_POLLS = 40
local KEEP_ADDS = 20
local UNDO_WINDOW_MS = 30000

local adds = {}
local order = {}

local UNSUPPORTED = {
  BTTV = "BTTV emotes can't be added yet.",
}

local function emote_label(e, view)
  if type(view) == "table" and type(view.emote) == "table" and view.emote.name then return view.emote.name end
  return e.name or e.id
end

local function server_label(server, view)
  if type(view) == "table" and type(view.server) == "table" and view.server.name then return view.server.name end
  return server.name
end

local function server_url(server, view)
  local id = type(view) == "table" and type(view.server) == "table" and view.server.id or server.id
  return store.base_url() .. "/dashboard/servers/" .. tostring(id)
end

local function remember(id, entry)
  if not adds[id] then table.insert(order, id) end
  adds[id] = entry
  while #order > KEEP_ADDS do adds[table.remove(order, 1)] = nil end
end

local function failure_parts(e, view, message)
  local parts = { "✗", { emote = e }, emote_label(e, view) .. " wasn't added: " .. message }
  local fix = type(view) == "table" and type(view.failure) == "table" and view.failure.fixUrl
  if type(fix) == "string" and fix ~= "" then table.insert(parts, { text = "Fix", url = fix }) end
  return parts
end

local function removed_parts(entry, view)
  return { "↩", { emote = entry.emote }, emote_label(entry.emote, view) .. " was removed from " .. server_label(entry.server, view) .. "." }
end

-- Draws the line for a finished add and returns true, or returns false while it's still running.
local function report(entry, view)
  local e, server = entry.emote, entry.server
  local name, where = emote_label(e, view), server_label(server, view)
  if view.state == "added" then
    local done = { "✓ Added", { emote = e }, name .. " to " .. where .. "." }
    local view_link = { text = "View", url = server_url(server, view) }
    local with_undo = { table.unpack(done) }
    table.insert(with_undo, { text = "Undo", command = "/kao undo " .. entry.id })
    table.insert(with_undo, view_link)
    table.insert(done, view_link)
    entry.state = "added"
    status.update(entry.line, "added", with_undo)
    -- Undo only works for 30 seconds, so the link goes once it would only fail.
    c2.later(function()
      if entry.state == "added" then status.update(entry.line, "added", done) end
    end, UNDO_WINDOW_MS)
    return true
  end
  if view.state == "failed" then
    local message = type(view.failure) == "table" and view.failure.message or "Kao couldn't add this emote."
    status.update(entry.line, "failed", failure_parts(e, view, message))
    return true
  end
  if view.state == "undone" then
    status.update(entry.line, "removed", removed_parts(entry, view))
    return true
  end
  return false
end

local function working_parts(e, server, view)
  local queued = type(view) == "table" and type(view.queue) == "table" and view.queue.message
  return { "Adding", { emote = e }, emote_label(e, view) .. " to " .. server_label(server, view) .. (queued and (" · " .. queued) or "…") }
end

local function follow(entry, polls, last_queue)
  api.request(c2.HTTPMethod.Get, "/api/extension/imports/" .. entry.id, {}, function(code, body)
    local view = type(body) == "table" and body.import or nil
    if code == 200 and type(view) == "table" then
      if report(entry, view) then return end
      local queue = type(view.queue) == "table" and view.queue.message or nil
      if queue ~= last_queue then status.update(entry.line, "working", working_parts(entry.emote, entry.server, view)) end
      last_queue = queue
    end
    if polls >= MAX_POLLS then
      status.update(entry.line, "working", {
        "Still working on",
        { emote = entry.emote },
        emote_label(entry.emote, view) .. ".",
        { text = "See Activity", url = store.base_url() .. "/dashboard/activity" },
      })
      return
    end
    c2.later(function() follow(entry, polls + 1, last_queue) end, POLL_MS)
  end)
end

-- e = { provider, id, name }, server = { id, name }.
function M.add(channel, e, server)
  if not emote.SUPPORTED[e.provider] then
    status.start(channel, "failed", { "✗", UNSUPPORTED[e.provider] or "Kao can't add this emote." })
    return
  end
  local channel_name = nil
  if channel then
    local ok, name = pcall(function() return channel:get_name() end)
    if ok then channel_name = emote.channel_name(name) end
  end
  local line = status.start(channel, "working", working_parts(e, server, nil))
  api.request(c2.HTTPMethod.Post, "/api/extension/imports", {
    idempotent = true,
    body = {
      provider = e.provider,
      emoteId = e.id,
      serverId = server.id,
      surface = "unknown",
      entry = "context-menu",
      channel = channel_name,
    },
  }, function(code, body, err)
    local view = type(body) == "table" and body.import or nil
    if (code ~= 202 and code ~= 200) or type(view) ~= "table" or type(view.id) ~= "string" then
      status.update(line, "failed", failure_parts(e, view, api.error_message(code, body, err)))
      return
    end
    local entry = { id = view.id, emote = e, server = server, line = line }
    remember(view.id, entry)
    M.last_id = view.id
    if report(entry, view) then return end
    status.update(line, "working", working_parts(e, server, view))
    local queue = type(view.queue) == "table" and view.queue.message or nil
    c2.later(function() follow(entry, 1, queue) end, POLL_MS)
  end)
end

-- Undoes the add with this id (from a line's Undo link), or the most recent add.
function M.undo(channel, id)
  local entry = adds[id or M.last_id or ""]
  if not entry then
    status.start(channel, "failed", { id and "That add is too old to undo here. Remove it in Activity on usekao.com." or "Nothing to undo." })
    return
  end
  api.request(c2.HTTPMethod.Delete, "/api/extension/imports/" .. entry.id, {}, function(code, body, err)
    local view = type(body) == "table" and body.import or nil
    if code == 200 and type(view) == "table" and view.state == "undone" then
      if M.last_id == entry.id then M.last_id = nil end
      entry.state = "undone"
      status.update(entry.line, "removed", removed_parts(entry, view))
      return
    end
    local failure = type(view) == "table" and type(view.undo) == "table" and type(view.undo.failure) == "table"
      and view.undo.failure.message
    status.start(channel, "failed", {
      "✗ Couldn't undo",
      { emote = entry.emote },
      emote_label(entry.emote, view) .. ": " .. (failure or api.error_message(code, body, err)),
    })
  end)
end

local STATE_TEXT = {
  added = "✓",
  failed = "✗",
  undone = "↩",
  adding = "…",
  queued = "…",
  checking = "…",
}

-- Prints the last few Quick adds from every linked browser and Chatterino, newest first.
function M.recent(channel, limit)
  api.request(c2.HTTPMethod.Get, "/api/extension/imports?limit=" .. tostring(limit), {}, function(code, body, err)
    local list = type(body) == "table" and body.imports or nil
    if code ~= 200 or type(list) ~= "table" then
      status.note(channel, { api.error_message(code, body, err) })
      return
    end
    if #list == 0 then
      status.note(channel, { "No adds yet. Right-click a 7TV or FFZ emote to add one." })
      return
    end
    status.note(channel, { "Your last " .. #list .. " adds:" })
    for _, view in ipairs(list) do
      local e = type(view.emote) == "table" and view.emote or {}
      local server = type(view.server) == "table" and view.server.name or "a server"
      local parts = { STATE_TEXT[view.state] or "·" }
      if type(e.previewUrl) == "string" then
        table.insert(parts, { emote = { name = e.name, image_url = e.previewUrl, image_scale = 0.5 } })
      end
      local detail = tostring(e.name or "emote") .. " → " .. server
      if view.state == "failed" and type(view.failure) == "table" and view.failure.message then
        detail = detail .. ": " .. view.failure.message
      elseif view.state == "undone" then
        detail = detail .. " (removed)"
      elseif view.state ~= "added" and type(view.queue) == "table" and view.queue.message then
        detail = detail .. ": " .. view.queue.message
      end
      table.insert(parts, detail)
      status.note(channel, parts)
    end
  end)
end

return M
