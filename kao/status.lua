-- One coloured line per add that changes in place, copied into the Mentions tab, so the result
-- can be found in a fast chat. Chatterino builds without the message API get plain lines instead.
local chat = require("chat")

local M = {}

local PREFIX = "Kao ·"
local MENTIONS = "/mentions"

-- Qt reads 8-digit colours as #AARRGGBB.
local COLORS = {
  working = "#507C4DFF",
  added = "#502ECC71",
  failed = "#50E74C3C",
  removed = "#40808080",
}

local counter = 0

local function rich_available()
  return c2.Message ~= nil and c2.LinkType ~= nil and c2.MessageFlag ~= nil and c2.MessageFlag.Highlighted ~= nil
end

local function valid(channel)
  if not channel then return false end
  local ok, result = pcall(function() return channel:is_valid() end)
  return not ok or result ~= false
end

local function channel_name(channel)
  local ok, name = pcall(function() return channel:get_name() end)
  return ok and name or nil
end

local function emote_image_url(e)
  if type(e) ~= "table" then return nil end
  if e.image_url then return e.image_url, e.image_scale or 1 end
  if not e.id then return nil end
  if e.provider == "7TV" then return "https://cdn.7tv.app/emote/" .. e.id .. "/1x.webp", 1 end
  if e.provider == "FFZ" then return "https://cdn.frankerfacez.com/emote/" .. e.id .. "/1", 1 end
  return nil
end

local function image_element(e)
  if not (c2.Image and c2.Image.from_url and c2.MessageElementFlag) then return nil end
  local url, scale = emote_image_url(e)
  if not url then return nil end
  local ok, image = pcall(c2.Image.from_url, url, scale)
  if not ok or not image then return nil end
  return { type = "image", image = image, flags = c2.MessageElementFlag.EmoteImage, tooltip = e.name }
end

local function plain_text(parts)
  local out = {}
  for _, part in ipairs(parts) do
    if type(part) == "string" then
      table.insert(out, part)
    elseif part.url then
      table.insert(out, part.url)
    elseif part.command then
      table.insert(out, "(type " .. part.command .. ")")
    end
  end
  return table.concat(out, " ")
end

-- parts: "text", { emote = e } (its image), { text = "label", url = "…" }, { text = "label", command = "/kao …" }
local function build(id, state, parts)
  local elements = { { type = "text", text = PREFIX, color = "system" } }
  for _, part in ipairs(parts) do
    if type(part) == "string" then
      table.insert(elements, { type = "text", text = part, color = "text" })
    elseif part.emote then
      local image = image_element(part.emote)
      if image then table.insert(elements, image) end
    elseif part.url then
      table.insert(elements, { type = "text", text = part.text, color = "link", link = { type = c2.LinkType.Url, value = part.url } })
    elseif part.command then
      table.insert(elements, { type = "text", text = part.text, color = "link", link = { type = c2.LinkType.UserAction, value = part.command } })
    end
  end
  local text = PREFIX .. " " .. plain_text(parts)
  local init = { flags = c2.MessageFlag.System, message_text = text, search_text = text, elements = elements }
  if id then init.id = id end
  if state and COLORS[state] then
    init.flags = c2.MessageFlag.System | c2.MessageFlag.Highlighted
    init.highlight_color = COLORS[state]
  end
  return c2.Message.new(init)
end

local function targets(channel)
  local list = {}
  if valid(channel) then table.insert(list, channel) end
  if c2.Channel and c2.Channel.by_name and channel_name(channel) ~= MENTIONS then
    local ok, mentions = pcall(c2.Channel.by_name, MENTIONS)
    if ok and mentions and valid(mentions) then table.insert(list, mentions) end
  end
  return list
end

-- Starts a status line in the channel and the Mentions tab; returns a handle for M.update.
function M.start(channel, state, parts)
  if not rich_available() then
    chat.say(channel, plain_text(parts))
    return { plain = true, channel = channel }
  end
  counter = counter + 1
  local line = { id = string.format("kao-status-%x-%d", math.random(0, 0x7fffffff), counter), channels = targets(channel) }
  if #line.channels == 0 then c2.log(c2.LogLevel.Info, PREFIX .. " " .. plain_text(parts)) end
  for _, target in ipairs(line.channels) do
    pcall(function() target:add_message(build(line.id, state, parts)) end)
  end
  return line
end

-- Rewrites the line where it still is; appends it again where the chat has already dropped it.
function M.update(line, state, parts)
  if line.plain then
    chat.say(line.channel, plain_text(parts))
    return
  end
  for _, target in ipairs(line.channels) do
    if valid(target) then
      local ok, found = pcall(function() return target:find_message_by_id(line.id) end)
      local replaced = ok and found and pcall(function() target:replace_message(found, build(line.id, state, parts)) end)
      if not replaced then pcall(function() target:add_message(build(line.id, state, parts)) end) end
    end
  end
end

-- A one-off line in the channel only (used by /kao recent).
function M.note(channel, parts)
  if not rich_available() then return chat.say(channel, plain_text(parts)) end
  if not valid(channel) then return end
  channel:add_message(build(nil, nil, parts))
end

return M
