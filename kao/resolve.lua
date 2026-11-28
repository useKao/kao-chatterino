-- For builds without MessageElement:to_json (Moltorino 15.5.2): find an emote's ID by name in the
-- channel's 7TV or FFZ sets, or the global ones, the same sets Chatterino itself loads.
local api = require("api")

local M = {}

local function find_in_set(set, name)
  if type(set) ~= "table" or type(set.emotes) ~= "table" then return nil end
  for _, item in ipairs(set.emotes) do
    if type(item) == "table" and item.name == name and type(item.id) == "string" then return item.id end
  end
  return nil
end

-- cb(id_or_nil)
function M.seventv_id(name, channel, global, cb)
  if global then
    api.request(c2.HTTPMethod.Get, "https://7tv.io/v3/emote-sets/global", { auth = false }, function(status, body)
      cb(status == 200 and find_in_set(body, name) or nil)
    end)
    return
  end
  local ok, twitch_id = pcall(function() return channel:get_twitch_id() end)
  if not ok or type(twitch_id) ~= "string" or twitch_id == "" then return cb(nil) end
  api.request(c2.HTTPMethod.Get, "https://7tv.io/v3/users/twitch/" .. twitch_id, { auth = false }, function(status, body)
    cb(status == 200 and type(body) == "table" and find_in_set(body.emote_set, name) or nil)
  end)
end

local PERSONAL_SET_FLAG = 4

-- A 7TV personal emote belongs to the chatter who sent it, not the channel: look in their personal
-- set. cb(id_or_nil)
function M.seventv_personal_id(name, sender_twitch_id, cb)
  if type(sender_twitch_id) ~= "string" or sender_twitch_id == "" then return cb(nil) end
  api.request(c2.HTTPMethod.Get, "https://7tv.io/v3/users/twitch/" .. sender_twitch_id, { auth = false }, function(status, body)
    local sets = status == 200 and type(body) == "table" and type(body.user) == "table" and body.user.emote_sets
    local personal = nil
    for _, set in ipairs(type(sets) == "table" and sets or {}) do
      if type(set) == "table" and type(set.flags) == "number" and (set.flags & PERSONAL_SET_FLAG) ~= 0 and type(set.id) == "string" then
        personal = set.id
        break
      end
    end
    if not personal then return cb(nil) end
    api.request(c2.HTTPMethod.Get, "https://7tv.io/v3/emote-sets/" .. personal, { auth = false }, function(set_status, set_body)
      cb(set_status == 200 and find_in_set(set_body, name) or nil)
    end)
  end)
end

local function find_in_ffz_sets(body, name)
  if type(body) ~= "table" or type(body.sets) ~= "table" then return nil end
  for _, set in pairs(body.sets) do
    if type(set) == "table" and type(set.emoticons) == "table" then
      for _, item in ipairs(set.emoticons) do
        if type(item) == "table" and item.name == name and item.id then return tostring(item.id) end
      end
    end
  end
  return nil
end

-- cb(id_or_nil)
function M.ffz_id(name, channel, global, cb)
  local url = "https://api.frankerfacez.com/v1/set/global"
  if not global then
    local ok, twitch_id = pcall(function() return channel:get_twitch_id() end)
    if not ok or type(twitch_id) ~= "string" or twitch_id == "" then return cb(nil) end
    url = "https://api.frankerfacez.com/v1/room/id/" .. twitch_id
  end
  api.request(c2.HTTPMethod.Get, url, { auth = false }, function(status, body)
    cb(status == 200 and find_in_ffz_sets(body, name) or nil)
  end)
end

-- For /kao add <name>: the channel's 7TV, then its FFZ, then the global sets, in that order.
-- cb(emote_or_nil) with { provider, id, name }.
function M.by_name(name, channel, cb)
  local steps = {
    { "7TV", M.seventv_id, false },
    { "FFZ", M.ffz_id, false },
    { "7TV", M.seventv_id, true },
    { "FFZ", M.ffz_id, true },
  }
  local function try(i)
    local step = steps[i]
    if not step then return cb(nil) end
    step[2](name, channel, step[3], function(id)
      if id then return cb({ provider = step[1], id = id, name = name }) end
      try(i + 1)
    end)
  end
  try(1)
end

return M
