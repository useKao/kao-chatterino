-- Chatterino's Lua sandbox has no os library. c2.DateTime gives wall-clock seconds where it
-- exists; older builds get nil and callers fall back to counting their own timer intervals.
local M = {}

function M.now()
  if not c2.DateTime or not c2.DateTime.current_utc then return nil end
  local ok, seconds = pcall(function() return c2.DateTime.current_utc():to_unix_seconds() end)
  return ok and seconds or nil
end

return M
