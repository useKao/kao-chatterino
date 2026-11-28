-- Pure helpers: which emotes Kao can add, and how to read them from Chatterino.
local M = {}

M.SUPPORTED = { ["7TV"] = true, FFZ = true }

function M.provider_from_home(home)
  if type(home) ~= "string" then return nil end
  if home:find("^https?://7tv%.app/") then return "7TV" end
  if home:find("^https?://[%w%.]*frankerfacez%.com/") then return "FFZ" end
  if home:find("^https?://[%w%.]*betterttv%.com/") then return "BTTV" end
  return nil
end

local function id_from_home(provider, home)
  if provider == "7TV" then return home:match("/emotes/([%w]+)") end
  if provider == "FFZ" then return home:match("/emoticon/(%d+)") end
  if provider == "BTTV" then return home:match("/emotes/([%w]+)") end
  return nil
end

local function from_emote_object(obj)
  if type(obj) ~= "table" then return nil end
  local provider = M.provider_from_home(obj.homePage)
  if not provider then return nil end
  local id = id_from_home(provider, obj.homePage) or obj.id
  if type(id) ~= "string" or id == "" then return nil end
  return { provider = provider, id = id, name = obj.name or id }
end

-- Every emote in a parsed MessageElement:to_json(): one for a normal emote, several for a
-- zero-width stack. Twitch emotes have no homePage and are skipped.
function M.from_element_json(parsed)
  if type(parsed) ~= "table" then return {} end
  local found = {}
  local single = from_emote_object(parsed.emote)
  if single then table.insert(found, single) end
  if type(parsed.emotes) == "table" then
    for _, layer in ipairs(parsed.emotes) do
      local e = from_emote_object(layer.emote)
      if e then table.insert(found, e) end
    end
  end
  return found
end

-- A pasted 7tv.app / frankerfacez.com / betterttv.com emote page link, or a 7TV CDN link.
function M.from_link(text)
  if type(text) ~= "string" then return nil end
  local id = text:match("^https?://7tv%.app/emotes/(%w+)") or text:match("^https?://cdn%.7tv%.app/emote/(%w+)")
  if id then return { provider = "7TV", id = id, name = nil } end
  id = text:match("^https?://[%w%.]*frankerfacez%.com/emoticon/(%d+)")
  if id then return { provider = "FFZ", id = id, name = nil } end
  id = text:match("^https?://[%w%.]*betterttv%.com/emotes/(%w+)")
  if id then return { provider = "BTTV", id = id, name = nil } end
  return nil
end

local function unescape_html(text)
  return (text:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&#39;", "'"):gsub("&amp;", "&"))
end

-- Builds without to_json (Moltorino 15.5.2) only expose the tooltip, with the HTML-escaped name
-- first and the kind on a later line: "Name<br>Channel 7TV Emote<br>By: someone",
-- "Name<br>Global 7TV Emote", or for an aliased 7TV emote
-- "Alias<br>Alias of Original<br>Channel 7TV Emote<br>By: someone".
function M.from_tooltip(tooltip)
  if type(tooltip) ~= "string" then return nil end
  local lines = {}
  for line in (tooltip .. "<br>"):gmatch("(.-)<br>") do table.insert(lines, line) end
  if #lines < 2 or lines[1] == "" then return nil end
  for i = 2, #lines do
    local scope, provider = lines[i]:match("^(%a+) (%w+) Emote$")
    if provider == "BetterTTV" then provider = "BTTV" end
    if provider == "7TV" or provider == "FFZ" or provider == "BTTV" then
      return { name = unescape_html(lines[1]), provider = provider, global = scope == "Global", personal = scope == "Personal" }
    end
  end
  return nil
end

-- Kao's channel field only takes [A-Za-z0-9_.-]{1,64}.
function M.channel_name(name)
  if type(name) ~= "string" then return nil end
  local cleaned = name:gsub("^#", "")
  if #cleaned >= 1 and #cleaned <= 64 and not cleaned:find("[^%w_%.%-]") then return cleaned end
  return nil
end

return M
