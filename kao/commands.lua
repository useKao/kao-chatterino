local add = require("add")
local api = require("api")
local chat = require("chat")
local emote = require("emote")
local link = require("link")
local resolve = require("resolve")
local servers = require("servers")
local store = require("store")

local M = {}

local HELP = {
  "/kao link: link Chatterino to your Kao account",
  "/kao servers: list your servers (numbers work in the commands below)",
  "/kao default <number or name>: choose the server used by /kao add",
  "/kao add <emote name or link> [server number or name]: add a 7TV or FFZ emote",
  "/kao undo: remove the last emote you added (within 30 seconds)",
  "/kao recent: your last 5 adds and how they went",
  "/kao status, /kao unlink",
}

local function with_servers(channel, run)
  if servers.list() then return run() end
  servers.refresh(function(ok, message)
    if not ok then return chat.say(channel, message) end
    run()
  end)
end

local function list_servers(channel)
  with_servers(channel, function()
    local lines = {}
    for index, server in ipairs(servers.list()) do
      local marks = {}
      if server.id == servers.default_id() then table.insert(marks, "default") end
      if not server.can_add then table.insert(marks, "can't add") end
      table.insert(lines, index .. ". " .. server.name .. (#marks > 0 and (" (" .. table.concat(marks, ", ") .. ")") or ""))
    end
    chat.say(channel, #lines > 0 and table.concat(lines, " · ") or "No servers yet. Set one up at usekao.com/add.")
  end)
end

local function require_link(channel)
  if store.session() then return true end
  chat.say(channel, "Not linked. Type /kao link first.")
  return false
end

function M.run(ctx)
  local words, channel = ctx.words, ctx.channel
  local sub = (words[2] or "help"):lower()
  if sub == "link" then
    if store.session() then return chat.say(channel, "Already linked. Type /kao unlink first to link another account.") end
    return link.start(channel)
  end
  if sub == "unlink" then
    servers.clear()
    return link.unlink(channel)
  end
  if sub == "status" then
    if link.is_linking() then return chat.say(channel, "Waiting for you to approve the code on usekao.com.") end
    if not store.session() then return chat.say(channel, "Not linked. Type /kao link.") end
    return api.request(c2.HTTPMethod.Get, "/api/extension/me", {}, function(status, body, err)
      if status == 200 and type(body) == "table" and type(body.user) == "table" then
        return chat.say(channel, "Linked to " .. tostring(body.user.name) .. " (plugin " .. api.VERSION .. ").")
      end
      if status == 401 then store.save_session(nil) end
      chat.say(channel, api.error_message(status, body, err))
    end)
  end
  if sub == "servers" then
    if require_link(channel) then list_servers(channel) end
    return
  end
  if sub == "default" then
    if not require_link(channel) then return end
    local query = table.concat(words, " ", 3)
    if query == "" then return chat.say(channel, "Usage: /kao default <number or name>") end
    return with_servers(channel, function()
      local server = servers.find(query)
      if not server then return chat.say(channel, "No server matches " .. query .. ". Try /kao servers.") end
      servers.set_default(server, function(ok, message)
        chat.say(channel, ok and (server.name .. " is now your default server.") or message)
      end)
    end)
  end
  if sub == "add" then
    if not require_link(channel) then return end
    local given = words[3]
    if not given or given == "" then return chat.say(channel, "Usage: /kao add <emote name or link> [server]") end
    local target = emote.from_link(given)
    local query = table.concat(words, " ", 4)
    return with_servers(channel, function()
      local server = query ~= "" and servers.find(query) or servers.default_server()
      if not server then
        return chat.say(channel, query ~= "" and ("No server matches " .. query .. ".") or "Pick a server: /kao add <emote> <number>, or set one with /kao default.")
      end
      if target then return add.add(channel, target, server) end
      resolve.by_name(given, channel, function(found)
        if not found then
          return chat.say(channel, "Couldn't find a 7TV or FFZ emote called " .. given .. " in this channel. Paste its link instead.")
        end
        add.add(channel, found, server)
      end)
    end)
  end
  if sub == "undo" then
    if require_link(channel) then add.undo(channel, words[3]) end
    return
  end
  if sub == "recent" then
    if require_link(channel) then add.recent(channel, 5) end
    return
  end
  chat.say(channel, table.concat(HELP, " · "))
end

return M
