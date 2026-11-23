local commands = require("commands")
local link = require("link")
local menu = require("menu")
local servers = require("servers")
local store = require("store")

c2.register_command("/kao", commands.run)

link.set_on_linked(function() servers.refresh() end)

if c2.windows and c2.windows.on_channelview_context_menu_requested then
  c2.windows:on_channelview_context_menu_requested(menu.on_context_menu)
else
  c2.log(c2.LogLevel.Info, "Kao: this Chatterino has no right-click hook for plugins; use /kao add <link>.")
end

if store.session() then servers.refresh() end
