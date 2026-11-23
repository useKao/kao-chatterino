-- Everything the plugin says shows up as a system message in the channel it was used from.
local M = {}

local PREFIX = "Kao: "

local function rich_available()
  return c2.Message ~= nil and c2.LinkType ~= nil
end

local function valid(channel)
  if not channel then return false end
  local ok, result = pcall(function() return channel:is_valid() end)
  return not ok or result ~= false
end

function M.say(channel, text)
  if not valid(channel) then
    c2.log(c2.LogLevel.Info, PREFIX .. text)
    return
  end
  channel:add_system_message(PREFIX .. text)
end

-- parts: { "plain text", { text = "label", url = "https://…" }, { text = "label", command = "/kao undo" } }
function M.say_parts(channel, parts)
  if not valid(channel) then return end
  if not rich_available() then
    local plain = {}
    for _, part in ipairs(parts) do
      if type(part) == "string" then
        table.insert(plain, part)
      elseif part.url then
        table.insert(plain, part.url)
      elseif part.command then
        table.insert(plain, "(type " .. part.command .. ")")
      end
    end
    channel:add_system_message(PREFIX .. table.concat(plain, " "))
    return
  end
  local elements = { { type = "text", text = PREFIX, color = "system" } }
  for _, part in ipairs(parts) do
    if type(part) == "string" then
      table.insert(elements, { type = "text", text = part, color = "system" })
    elseif part.url then
      table.insert(elements, {
        type = "text",
        text = part.text,
        color = "link",
        link = { type = c2.LinkType.Url, value = part.url },
      })
    elseif part.command then
      table.insert(elements, {
        type = "text",
        text = part.text,
        color = "link",
        link = { type = c2.LinkType.UserAction, value = part.command },
      })
    end
  end
  channel:add_message(c2.Message.new({ flags = c2.MessageFlag.System, elements = elements }))
end

return M
