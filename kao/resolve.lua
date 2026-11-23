-- For builds without MessageElement:to_json (Moltorino 15.5.2): find a 7TV emote's ID by name in
-- the channel's 7TV set or the global set, the same sets Chatterino itself loads.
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

return M
