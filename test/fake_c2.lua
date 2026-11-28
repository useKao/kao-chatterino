-- A stand-in for Chatterino's c2 API, enough for the plugin modules. HTTP answers come from
-- fake.responses, keyed "METHOD path", consumed in order; timers run only when the test says so.
local json = require("chatterino.json")

local fake = { requests = {}, responses = {}, timers = {}, commands = {}, menu_hook = nil, logs = {} }

local function enum(names)
  local t = {}
  for _, name in ipairs(names) do t[name] = name end
  return t
end

c2 = {
  HTTPMethod = { Get = "GET", Post = "POST", Put = "PUT", Delete = "DELETE", Patch = "PATCH" },
  LinkType = enum({ "Url", "UserAction", "InsertText" }),
  LogLevel = enum({ "Debug", "Info", "Warning", "Critical" }),
  MessageFlag = { System = 1, Highlighted = 4 },
  MessageElementFlag = { EmoteImage = 8 },
}

c2.Image = {
  from_url = function(url, scale) return { url = url, scale = scale } end,
}

-- The Mentions tab; tests that want it set fake.mentions.
c2.Channel = {
  by_name = function(name)
    if name == "/mentions" then return fake.mentions end
    return nil
  end,
}

function c2.log(_, ...)
  table.insert(fake.logs, table.concat({ ... }, " "))
end

function c2.later(cb, ms)
  table.insert(fake.timers, { cb = cb, ms = ms })
end

function c2.register_command(name, handler)
  fake.commands[name] = handler
end

c2.Message = {
  new = function(init) return { init = init } end,
}

c2.windows = {
  on_channelview_context_menu_requested = function(_, cb) fake.menu_hook = cb end,
}

local Request = {}
Request.__index = Request

c2.HTTPRequest = {
  create = function(method, url)
    return setmetatable({ method = method, url = url, headers = {} }, Request)
  end,
}

function Request:set_timeout(ms) self.timeout = ms end
function Request:set_header(name, value) self.headers[name] = value end
function Request:set_payload(data) self.payload = data end
function Request:on_success(cb) self.success = cb end
function Request:on_error(cb) self.error_cb = cb end
function Request:execute()
  local path = self.url:gsub("^https?://[^/]+", "")
  local key = self.method .. " " .. path
  self.body = self.payload and json.parse(self.payload) or nil
  table.insert(fake.requests, self)
  local queue = fake.responses[key]
  local answer = queue and table.remove(queue, 1)
  if not answer then
    self.error_cb({ status = function() return nil end, data = function() return "" end, error = function() return "no fake response for " .. key end })
    return
  end
  local res = {
    status = function() return answer.status end,
    data = function() return answer.body and json.stringify(answer.body) or "" end,
    error = function() return answer.error end,
  }
  if answer.status >= 200 and answer.status < 300 then self.success(res) else self.error_cb(res) end
end

function fake.respond(key, status, body)
  fake.responses[key] = fake.responses[key] or {}
  table.insert(fake.responses[key], { status = status, body = body })
end

function fake.run_timers()
  local pending = fake.timers
  fake.timers = {}
  for _, timer in ipairs(pending) do timer.cb() end
  return #pending
end

function fake.last_request(key)
  for i = #fake.requests, 1, -1 do
    local r = fake.requests[i]
    if (r.method .. " " .. r.url:gsub("^https?://[^/]+", "")) == key then return r end
  end
  return nil
end

function fake.channel(name, twitch_id)
  local ch = { name = name, twitch_id = twitch_id, messages = {} }
  function ch:get_name() return self.name end
  function ch:get_twitch_id() return self.twitch_id end
  function ch:is_valid() return true end
  function ch:add_system_message(text) table.insert(self.messages, text) end
  ch.objects = {}
  local function render(self, message)
    local words = {}
    for _, el in ipairs(message.init.elements) do
      if el.type == "image" then
        table.insert(words, "[" .. el.image.url .. "]")
      else
        table.insert(words, el.text)
      end
      if el.link then self.last_link = el.link end
    end
    return table.concat(words, " ")
  end
  function ch:add_message(message)
    table.insert(self.messages, render(self, message))
    self.objects[#self.messages] = message
  end
  function ch:find_message_by_id(id)
    for i = #self.messages, 1, -1 do
      local m = self.objects[i]
      if m and m.init.id == id then return m end
    end
    return nil
  end
  function ch:replace_message(old, new)
    for i = #self.messages, 1, -1 do
      if self.objects[i] == old then
        self.messages[i] = render(self, new)
        self.objects[i] = new
        return
      end
    end
  end
  -- Simulates the chat dropping old lines from its buffer.
  function ch:drop_all()
    self.messages, self.objects = {}, {}
  end
  function ch:last_object() return self.objects[#self.messages] end
  function ch:last() return self.messages[#self.messages] end
  return ch
end

function fake.menu()
  local m = { items = {}, menus = {} }
  function m:add_action(text, cb) table.insert(self.items, { text = text, cb = cb }) end
  function m:add_menu(title)
    local sub = fake.menu()
    sub.title = title
    table.insert(self.menus, sub)
    return sub
  end
  function m:add_separator() end
  return m
end

function fake.element(to_json_table, fields)
  local el = fields or {}
  if to_json_table then
    function el:to_json() return json.stringify(to_json_table) end
  end
  return el
end

function fake.reset()
  fake.requests, fake.responses, fake.timers, fake.logs = {}, {}, {}, {}
  fake.mentions = nil
end

return fake
