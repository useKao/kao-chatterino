local api = require("api")
local chat = require("chat")
local emote = require("emote")

local M = {}

local POLL_MS = 1500
local MAX_POLLS = 40
local last_add = nil

local UNSUPPORTED = {
  BTTV = "BTTV emotes can't be added yet.",
  FFZ = "FFZ emotes can't be added yet.",
}

local function emote_label(e, view)
  if type(view) == "table" and type(view.emote) == "table" and view.emote.name then return view.emote.name end
  return e.name or e.id
end

local function server_label(server, view)
  if type(view) == "table" and type(view.server) == "table" and view.server.name then return view.server.name end
  return server.name
end

local function report(channel, e, server, view)
  local name, where = emote_label(e, view), server_label(server, view)
  if view.state == "added" then
    chat.say_parts(channel, { "Added " .. name .. " to " .. where .. ".", { text = "Undo", command = "/kao undo" } })
    return true
  end
  if view.state == "failed" then
    local failure = type(view.failure) == "table" and view.failure.message or "Kao couldn't add this emote."
    chat.say(channel, name .. " wasn't added: " .. failure)
    return true
  end
  if view.state == "undone" then
    chat.say(channel, name .. " was removed from " .. where .. ".")
    return true
  end
  return false
end

local function follow(channel, e, server, id, polls)
  api.request(c2.HTTPMethod.Get, "/api/extension/imports/" .. id, {}, function(status, body)
    local view = type(body) == "table" and body.import or nil
    if status == 200 and type(view) == "table" and report(channel, e, server, view) then return end
    if polls >= MAX_POLLS then
      chat.say(channel, "Still working on " .. emote_label(e, view) .. ". Check Activity on usekao.com for the result.")
      return
    end
    c2.later(function() follow(channel, e, server, id, polls + 1) end, POLL_MS)
  end)
end

-- e = { provider, id, name }, server = { id, name }.
function M.add(channel, e, server)
  if not emote.SUPPORTED[e.provider] then
    chat.say(channel, UNSUPPORTED[e.provider] or "Kao can't add this emote.")
    return
  end
  local channel_name = nil
  if channel then
    local ok, name = pcall(function() return channel:get_name() end)
    if ok then channel_name = emote.channel_name(name) end
  end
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
  }, function(status, body, err)
    local view = type(body) == "table" and body.import or nil
    if (status ~= 202 and status ~= 200) or type(view) ~= "table" or type(view.id) ~= "string" then
      chat.say(channel, emote_label(e, view) .. " wasn't added: " .. api.error_message(status, body, err))
      return
    end
    last_add = { id = view.id, emote = e, server = server }
    if report(channel, e, server, view) then return end
    local queued = type(view.queue) == "table" and view.queue.message
    chat.say(channel, "Adding " .. emote_label(e, view) .. " to " .. server_label(server, view) .. (queued and (". " .. queued) or "…"))
    c2.later(function() follow(channel, e, server, view.id, 1) end, POLL_MS)
  end)
end

function M.undo(channel)
  if not last_add then
    chat.say(channel, "Nothing to undo.")
    return
  end
  local target = last_add
  api.request(c2.HTTPMethod.Delete, "/api/extension/imports/" .. target.id, {}, function(status, body, err)
    local view = type(body) == "table" and body.import or nil
    if status == 200 and type(view) == "table" and view.state == "undone" then
      last_add = nil
      chat.say(channel, emote_label(target.emote, view) .. " was removed from " .. server_label(target.server, view) .. ".")
      return
    end
    local failure = type(view) == "table" and type(view.undo) == "table" and type(view.undo.failure) == "table"
      and view.undo.failure.message
    chat.say(channel, "Couldn't undo: " .. (failure or api.error_message(status, body, err)))
  end)
end

return M
