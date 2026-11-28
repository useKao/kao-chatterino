local json = require("chatterino.json")
local add = require("add")
local chat = require("chat")
local emote = require("emote")
local link = require("link")
local resolve = require("resolve")
local servers = require("servers")
local store = require("store")

local M = {}

-- Emotes on the clicked element that Kao can add: from to_json() where it exists, otherwise from
-- the tooltip (resolved by name only after a server is picked, because the menu is synchronous).
function M.emotes_for(element)
  if not element then return {} end
  local has_to_json, raw = pcall(function() return element:to_json() end)
  if has_to_json and type(raw) == "string" then
    local ok, parsed = pcall(json.parse, raw)
    local found = {}
    for _, e in ipairs(ok and emote.from_element_json(parsed) or {}) do
      if emote.SUPPORTED[e.provider] then table.insert(found, e) end
    end
    return found
  end
  local ok_type, element_type = pcall(function() return element.type end)
  if not ok_type or (element_type ~= "emote" and element_type ~= "layered-emote") then return {} end
  local ok_tooltip, tooltip = pcall(function() return element.tooltip end)
  local guess = ok_tooltip and emote.from_tooltip(tooltip) or nil
  if guess and emote.SUPPORTED[guess.provider] then
    return { { provider = guess.provider, name = guess.name, global = guess.global, personal = guess.personal, needs_resolve = true } }
  end
  return {}
end

local function add_resolved(channel, e, server)
  if not e.needs_resolve then return add.add(channel, e, server) end
  local lookup = e.provider == "FFZ" and resolve.ffz_id or resolve.seventv_id
  if e.personal then
    lookup = function(name, _, _, cb) resolve.seventv_personal_id(name, e.sender_id, cb) end
  end
  lookup(e.name, channel, e.global, function(id)
    if not id then
      chat.say(channel, "Couldn't find " .. e.name .. " on " .. e.provider .. ". Copy the emote link and use /kao add <link> instead.")
      return
    end
    add.add(channel, { provider = e.provider, id = id, name = e.name }, server)
  end)
end

local function fill_server_menu(sub, channel, e)
  if not store.session() then
    sub:add_action(link.is_linking() and "Waiting for approval on usekao.com…" or "Link Kao…", function()
      link.start(channel)
    end)
    return
  end
  local list = servers.list()
  if not list then
    sub:add_action("Loading your servers… try again in a moment", function()
      servers.refresh(function(ok, message)
        if not ok then chat.say(channel, message) end
      end)
    end)
    servers.refresh()
    return
  end
  servers.refresh_if_stale()
  local any = false
  for _, server in ipairs(list) do
    if server.can_add then
      any = true
      local label = server.name
      if server.id == servers.default_id() then label = label .. " (default)" end
      sub:add_action(label, function() add_resolved(channel, e, server) end)
    end
  end
  if not any then
    sub:add_action("No server Kao can add to. Open usekao.com", function()
      chat.say_parts(channel, { "Set up a server at", { text = "usekao.com/add", url = store.base_url() .. "/add" } })
    end)
  end
end

function M.on_context_menu(ctx)
  local ok, found = pcall(M.emotes_for, ctx.message_element)
  if not ok or #found == 0 then return end
  local has_sender, sender_id = pcall(function() return ctx.message.user_id end)
  for _, e in ipairs(found) do
    if has_sender then e.sender_id = sender_id end
    local title = #found > 1 and ("Add " .. e.name .. " to Discord (Kao)") or "Add to Discord (Kao)"
    fill_server_menu(ctx.menu:add_menu(title), ctx.channel, e)
  end
end

return M
