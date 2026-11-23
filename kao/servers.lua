local api = require("api")
local clock = require("clock")
local store = require("store")

local M = {}

local cache = { list = nil, default_id = nil, fetched_at = 0, loading = false }
local REFRESH_AFTER_SECONDS = 120

function M.list()
  return cache.list
end

function M.default_id()
  return cache.default_id
end

function M.find(query)
  if not cache.list then return nil end
  local index = tonumber(query)
  if index then return cache.list[index] end
  local lowered = tostring(query):lower()
  for _, server in ipairs(cache.list) do
    if server.name:lower() == lowered then return server end
  end
  for _, server in ipairs(cache.list) do
    if server.name:lower():find(lowered, 1, true) then return server end
  end
  return nil
end

function M.default_server()
  if not cache.list then return nil end
  for _, server in ipairs(cache.list) do
    if server.id == cache.default_id then return server end
  end
  return nil
end

-- cb(ok, message) after the list is refreshed. A 401 means the link was revoked on usekao.com.
function M.refresh(cb)
  cb = cb or function() end
  if not store.session() then return cb(false, "Not linked. Type /kao link first.") end
  if cache.loading then return cb(false, "Still loading your servers.") end
  cache.loading = true
  api.request(c2.HTTPMethod.Get, "/api/extension/servers", {}, function(status, body, err)
    cache.loading = false
    if status == 401 then
      store.save_session(nil)
      cache.list = nil
      return cb(false, "Your Kao link has ended. Type /kao link to link again.")
    end
    if status ~= 200 or type(body) ~= "table" or type(body.servers) ~= "table" then
      return cb(false, api.error_message(status, body, err))
    end
    local list = {}
    for _, server in ipairs(body.servers) do
      if type(server) == "table" and type(server.id) == "string" and type(server.name) == "string" then
        table.insert(list, { id = server.id, name = server.name, can_add = server.canAdd == true, slots = server.slots })
      end
    end
    cache.list = list
    cache.default_id = type(body.defaultServerId) == "string" and body.defaultServerId or nil
    cache.fetched_at = clock.now() or 0
    cb(true, nil)
  end)
end

function M.refresh_if_stale()
  local now = clock.now()
  if not now or now - cache.fetched_at >= REFRESH_AFTER_SECONDS then M.refresh() end
end

function M.clear()
  cache.list = nil
  cache.default_id = nil
  cache.fetched_at = 0
end

function M.set_default(server, cb)
  api.request(c2.HTTPMethod.Patch, "/api/extension/me", { body = { defaultServerId = server.id } }, function(status, body, err)
    if status == 200 then
      cache.default_id = server.id
      return cb(true)
    end
    cb(false, api.error_message(status, body, err))
  end)
end

return M
