local json = require("chatterino.json")

local M = {}

local function read(name)
  local ok, file = pcall(io.open, name, "r")
  if not ok or not file then return nil end
  local text = file:read("a")
  file:close()
  local parsed_ok, value = pcall(json.parse, text)
  if parsed_ok and type(value) == "table" then return value end
  return nil
end

local function write(name, value)
  local ok, file = pcall(io.open, name, "w")
  if not ok or not file then return false end
  file:write(json.stringify(value))
  file:close()
  return true
end

function M.settings()
  return read("settings.json") or {}
end

function M.save_settings(settings)
  return write("settings.json", settings)
end

function M.session()
  local s = read("session.json")
  if s and type(s.token) == "string" and s.token ~= "" then return s end
  return nil
end

function M.save_session(session)
  return write("session.json", session or {})
end

function M.base_url()
  local url = M.settings().base_url
  if type(url) == "string" and url:find("^https?://") then return (url:gsub("/+$", "")) end
  return "https://usekao.com"
end

return M
