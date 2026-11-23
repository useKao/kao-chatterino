local api = require("api")
local chat = require("chat")
local store = require("store")

local M = {}

local active = nil
local on_linked = function() end

function M.set_on_linked(callback)
  on_linked = callback
end

function M.is_linking()
  return active ~= nil
end

local function finish(text, channel)
  active = nil
  if text then chat.say(channel, text) end
end

local function poll(state)
  if active ~= state then return end
  if state.elapsed >= state.expires_in then
    finish("That link code expired. Type /kao link to get a new one.", state.channel)
    return
  end
  api.request(c2.HTTPMethod.Post, "/api/extension/device/token", {
    auth = false,
    body = { deviceCode = state.device_code },
  }, function(status, body, err)
    if active ~= state then return end
    local result = type(body) == "table" and body.status or nil
    if result == "approved" and type(body.token) == "string" then
      store.save_session({ token = body.token, expiresAt = body.expiresAt, scopes = body.scopes })
      finish(nil)
      chat.say(state.channel, "Linked to Kao. Right-click a 7TV emote and choose Add to Discord (Kao).")
      on_linked(state.channel)
      return
    end
    if result == "access_denied" then return finish("Linking was cancelled on usekao.com.", state.channel) end
    if result == "expired_token" then
      return finish("That link code expired. Type /kao link to get a new one.", state.channel)
    end
    if result == "invalid_grant" then
      return finish("That link code was already used. Type /kao link to start again.", state.channel)
    end
    if result == "slow_down" then state.interval = state.interval + 5 end
    state.elapsed = state.elapsed + state.interval
    if status == nil then
      state.failures = state.failures + 1
      if state.failures >= 6 then
        return finish(api.error_message(status, body, err) .. " Linking stopped.", state.channel)
      end
    end
    c2.later(function() poll(state) end, state.interval * 1000)
  end)
end

function M.start(channel)
  if active then
    chat.say(channel, "Already waiting for you to approve the code " .. active.user_code .. " on usekao.com.")
    return
  end
  local state = { channel = channel }
  active = state
  api.request(c2.HTTPMethod.Post, "/api/extension/device/start", {
    auth = false,
    body = { client = "chatterino", clientVersion = api.VERSION },
  }, function(status, body, err)
    if active ~= state then return end
    if status ~= 200 or type(body) ~= "table" or type(body.deviceCode) ~= "string" then
      return finish(api.error_message(status, body, err), channel)
    end
    state.device_code = body.deviceCode
    state.user_code = body.userCode
    state.interval = tonumber(body.interval) or 5
    state.expires_in = tonumber(body.expiresIn) or 600
    state.elapsed = state.interval
    state.failures = 0
    chat.say_parts(channel, {
      "Open",
      { text = body.verificationUriComplete, url = body.verificationUriComplete },
      "and approve the code " .. body.userCode .. ". Only approve if usekao.com shows this same code.",
    })
    c2.later(function() poll(state) end, state.interval * 1000)
  end)
end

function M.cancel()
  active = nil
end

function M.unlink(channel)
  local session = store.session()
  if not session then
    chat.say(channel, "Not linked.")
    return
  end
  api.request(c2.HTTPMethod.Delete, "/api/extension/sessions/current", {}, function(status)
    store.save_session(nil)
    if status and status >= 200 and status < 300 then
      chat.say(channel, "Unlinked from Kao.")
    else
      chat.say(channel, "Removed the link from Chatterino. To be sure it's gone, check Settings → Browser extension on usekao.com.")
    end
  end)
end

return M
