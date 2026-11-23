local json = require("chatterino.json")
local store = require("store")

local M = {}

M.VERSION = "0.1.0"

local key_counter = 0

local function idempotency_key()
  key_counter = key_counter + 1
  return string.format("kao-chatterino-%x-%x-%x", math.random(0, 0x7fffffff), math.random(0, 0x7fffffff), key_counter)
end

local function decode(data)
  if type(data) ~= "string" or data == "" then return nil end
  local ok, value = pcall(json.parse, data)
  if ok and type(value) == "table" then return value end
  return nil
end

-- cb(status, body, err): status is nil when the request never got an answer.
function M.request(method, path, opts, cb)
  opts = opts or {}
  local url = path:find("^https?://") and path or (store.base_url() .. path)
  local req = c2.HTTPRequest.create(method, url)
  req:set_timeout(opts.timeout or 15000)
  req:set_header("Accept", "application/json")
  if opts.auth ~= false then
    local session = store.session()
    if session then req:set_header("Authorization", "Bearer " .. session.token) end
  end
  if opts.body ~= nil then
    req:set_header("Content-Type", "application/json")
    req:set_payload(json.stringify(opts.body))
  end
  if opts.idempotent then req:set_header("Idempotency-Key", idempotency_key()) end
  req:on_success(function(res) cb(res:status(), decode(res:data()), nil) end)
  req:on_error(function(res) cb(res:status(), decode(res:data()), res:error()) end)
  req:execute()
end

-- Kao's own refusal text when there is one, otherwise a short generic line.
function M.error_message(status, body, err)
  if type(body) == "table" then
    if type(body.error) == "string" and body.error ~= "" then return body.error end
    if type(body.import) == "table" and type(body.import.failure) == "table" then
      return body.import.failure.message
    end
  end
  if status == nil then return "Couldn't reach Kao (" .. tostring(err or "no answer") .. ")." end
  if status == 401 or status == 403 then return "Kao didn't accept the link. Type /kao link to link again." end
  if status == 429 then return "Kao is rate limiting you. Try again in a minute." end
  return "Kao answered with an error (" .. tostring(status) .. ")."
end

return M
