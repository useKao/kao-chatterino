-- Run from an empty working directory: the plugin reads and writes its data files there.
local here = arg[0]:match("^(.*)/[^/]+$") or "."
package.path = here .. "/../kao/?.lua;" .. here .. "/?.lua;" .. package.path
package.preload["chatterino.json"] = function() return dofile(here .. "/json.lua") end

local fake = require("fake_c2")
-- Chatterino plugins run without the os library; keep what the harness needs, hide the rest.
local os_remove, os_exit = os.remove, os.exit
os = nil
local PLUGIN_MODULES = { "init", "api", "clock", "chat", "emote", "link", "servers", "store", "add", "resolve", "menu", "commands", "status" }

local function boot(files)
  for _, name in ipairs(PLUGIN_MODULES) do package.loaded[name] = nil end
  fake.reset()
  fake.commands, fake.menu_hook = {}, nil
  os_remove("session.json")
  os_remove("settings.json")
  for name, content in pairs(files or {}) do
    local f = assert(io.open(name, "w"))
    f:write(content)
    f:close()
  end
  require("init")
end

local function linked(extra)
  local files = { ["session.json"] = '{"token":"kao_ext_test"}' }
  for k, v in pairs(extra or {}) do files[k] = v end
  return files
end

local SERVERS = {
  servers = {
    { id = "111", name = "Main", canAdd = true },
    { id = "222", name = "Full", canAdd = false },
    { id = "333", name = "Second", canAdd = true },
  },
  defaultServerId = "333",
}

local SEVENTV = {
  type = "EmoteElement",
  emote = { id = "01GB4FWTR8000DGEZ8VYY59RBN", name = "FeelsWeirdMan", homePage = "https://7tv.app/emotes/01GB4FWTR8000DGEZ8VYY59RBN" },
}
local FFZ = { type = "EmoteElement", emote = { name = "Hmm", homePage = "https://www.frankerfacez.com/emoticon/592863-Hmm" } }
local BTTV = { type = "EmoteElement", emote = { id = "5803757f3d506fea7ee35267", name = "FeelsOkayMan", homePage = "https://betterttv.com/emotes/5803757f3d506fea7ee35267" } }
local TWITCH = { type = "EmoteElement", emote = { name = "Kappa", images = {} } }
local LAYERED = {
  type = "LayeredEmoteElement",
  emotes = {
    { emote = { id = "01GQFT1WF80002Q9KS8SKQMHHY", name = "buh", homePage = "https://7tv.app/emotes/01GQFT1WF80002Q9KS8SKQMHHY" } },
    { emote = { id = "5803757f3d506fea7ee35267", name = "cvMask", homePage = "https://betterttv.com/emotes/5803757f3d506fea7ee35267" } },
    { emote = { id = "01FHV5RFB80005Q2VTPSMHZ2D1", name = "Explosion", homePage = "https://7tv.app/emotes/01FHV5RFB80005Q2VTPSMHZ2D1" } },
  },
}

local tests, failures = {}, 0
local function test(name, fn) table.insert(tests, { name = name, fn = fn }) end
local function eq(actual, expected, label)
  if actual ~= expected then
    error(string.format("%s: expected %q, got %q", label or "value", tostring(expected), tostring(actual)), 2)
  end
end
local function contains(text, needle, label)
  if type(text) ~= "string" or not text:find(needle, 1, true) then
    error(string.format("%s: %q does not contain %q", label or "text", tostring(text), needle), 2)
  end
end

test("reads 7TV, FFZ, BTTV and zero-width stacks from to_json", function()
  boot()
  local emote = require("emote")
  local one = emote.from_element_json(SEVENTV)
  eq(#one, 1)
  eq(one[1].provider, "7TV")
  eq(one[1].id, "01GB4FWTR8000DGEZ8VYY59RBN")
  local ffz = emote.from_element_json(FFZ)
  eq(ffz[1].provider, "FFZ")
  eq(ffz[1].id, "592863", "FFZ id comes from homePage")
  eq(emote.from_element_json(BTTV)[1].provider, "BTTV")
  eq(#emote.from_element_json(TWITCH), 0, "Twitch emotes have no homePage")
  local stack = emote.from_element_json(LAYERED)
  eq(#stack, 3)
  eq(stack[3].name, "Explosion")
end)

test("reads pasted emote links and Moltorino tooltips", function()
  boot()
  local emote = require("emote")
  eq(emote.from_link("https://7tv.app/emotes/01GB4FWTR8000DGEZ8VYY59RBN").id, "01GB4FWTR8000DGEZ8VYY59RBN")
  eq(emote.from_link("https://cdn.7tv.app/emote/01GB4FWTR8000DGEZ8VYY59RBN/4x.avif").provider, "7TV")
  eq(emote.from_link("https://www.frankerfacez.com/emoticon/592863-Hmm").id, "592863")
  eq(emote.from_link("https://example.com/emotes/1"), nil)
  local tip = emote.from_tooltip("FeelsOkayMan<br>Channel 7TV Emote<br>By: someone")
  eq(tip.name, "FeelsOkayMan")
  eq(tip.provider, "7TV")
  eq(tip.global, false)
  eq(emote.from_tooltip("buh<br>Global 7TV Emote").global, true)
  eq(emote.from_tooltip("Kappa<br>Twitch Emote"), nil)
  eq(emote.channel_name("#forsen"), "forsen")
  eq(emote.channel_name("/whispers"), nil)
end)

test("Moltorino tooltips for aliased, personal and escaped emotes", function()
  boot()
  local emote = require("emote")
  local aliased = emote.from_tooltip("OMEDAMN<br>Alias of omE<br>Channel 7TV Emote<br>By: someone")
  eq(aliased and aliased.name, "OMEDAMN", "the alias is the name in the channel's set")
  eq(aliased.provider, "7TV")
  eq(aliased.global, false)
  eq(emote.from_tooltip("Clap<br>Alias of Clap2<br>Global 7TV Emote<br>By: x").global, true)
  eq(emote.from_tooltip("classic<br>Personal 7TV Emote<br>By: x").provider, "7TV")
  eq(emote.from_tooltip("&lt;3&amp;<br>Channel FFZ Emote<br>By: x").name, "<3&")
  eq(emote.from_tooltip("Kappa<br>Twitch Emote"), nil)
end)

test("/kao link shows the approval link, polls, and saves the token once approved", function()
  boot()
  local ch = fake.channel("forsen")
  fake.respond("POST /api/extension/device/start", 200, {
    deviceCode = "kao_dev_x", userCode = "BCDF-GHJK", interval = 5, expiresIn = 600,
    verificationUri = "https://usekao.com/extension/device",
    verificationUriComplete = "https://usekao.com/extension/device?code=BCDF-GHJK",
  })
  fake.commands["/kao"]({ words = { "/kao", "link" }, channel = ch })
  local start = fake.last_request("POST /api/extension/device/start")
  eq(start.body.client, "chatterino")
  eq(start.headers.Authorization, nil, "starting a link sends no token")
  contains(ch:last(), "BCDF-GHJK")
  eq(ch.last_link.value, "https://usekao.com/extension/device?code=BCDF-GHJK")
  eq(fake.timers[1].ms, 5000)

  fake.respond("POST /api/extension/device/token", 200, { status = "authorization_pending" })
  fake.run_timers()
  eq(#fake.timers, 1, "keeps polling while pending")

  fake.respond("POST /api/extension/device/token", 200, { status = "slow_down" })
  fake.run_timers()
  eq(fake.timers[1].ms, 10000, "slow_down adds 5 seconds")

  fake.respond("POST /api/extension/device/token", 200, { status = "approved", token = "kao_ext_new", expiresAt = "2026-12-23T00:00:00.000Z" })
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  fake.run_timers()
  contains(ch:last(), "Linked to Kao")
  eq(require("store").session().token, "kao_ext_new")
  eq(fake.last_request("GET /api/extension/servers").headers.Authorization, "Bearer kao_ext_new")
  eq(#fake.timers, 0, "stops polling")
end)

test("a cancelled or expired link stops polling and says why", function()
  boot()
  local ch = fake.channel("forsen")
  fake.respond("POST /api/extension/device/start", 200, { deviceCode = "kao_dev_x", userCode = "BCDF-GHJK", interval = 5, expiresIn = 600, verificationUriComplete = "u" })
  fake.commands["/kao"]({ words = { "/kao", "link" }, channel = ch })
  fake.respond("POST /api/extension/device/token", 403, { status = "access_denied" })
  fake.run_timers()
  contains(ch:last(), "cancelled")
  eq(#fake.timers, 0)
  eq(require("store").session(), nil)
end)

test("right-click on a 7TV emote lists the servers Kao can add to", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("forsen")
  local menu = fake.menu()
  fake.menu_hook({ message_element = fake.element(SEVENTV), menu = menu, channel = ch })
  eq(#menu.menus, 1)
  eq(menu.menus[1].title, "Add to Discord (Kao)")
  local labels = {}
  for _, item in ipairs(menu.menus[1].items) do table.insert(labels, item.text) end
  eq(table.concat(labels, "|"), "Main|Second (default)", "only servers that can add, default marked")
end)

test("no menu item for BTTV or Twitch emotes, one per supported layer of a stack", function()
  boot(linked())
  for _, element in ipairs({ BTTV, TWITCH }) do
    local menu = fake.menu()
    fake.menu_hook({ message_element = fake.element(element), menu = menu, channel = fake.channel("x") })
    eq(#menu.menus, 0)
  end
  local menu = fake.menu()
  fake.menu_hook({ message_element = fake.element(LAYERED), menu = menu, channel = fake.channel("x") })
  eq(#menu.menus, 2)
  eq(menu.menus[2].title, "Add Explosion to Discord (Kao)")
end)

test("not linked: the menu offers Link Kao", function()
  boot()
  local menu = fake.menu()
  fake.menu_hook({ message_element = fake.element(SEVENTV), menu = menu, channel = fake.channel("x") })
  eq(menu.menus[1].items[1].text, "Link Kao…")
end)

test("picking a server quick adds the emote, follows it, and offers Undo", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("forsen")
  local menu = fake.menu()
  fake.menu_hook({ message_element = fake.element(SEVENTV), menu = menu, channel = ch })
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-1", state = "adding", emote = { name = "FeelsWeirdMan" }, server = { name = "Main" } } })
  menu.menus[1].items[1].cb()
  local post = fake.last_request("POST /api/extension/imports")
  eq(post.body.provider, "7TV")
  eq(post.body.emoteId, "01GB4FWTR8000DGEZ8VYY59RBN")
  eq(post.body.serverId, "111")
  eq(post.body.channel, "forsen")
  eq(post.body.entry, "context-menu")
  if not post.headers["Idempotency-Key"] then error("missing Idempotency-Key") end
  contains(ch:last(), "Adding [https://cdn.7tv.app/emote/01GB4FWTR8000DGEZ8VYY59RBN/1x.webp] FeelsWeirdMan to Main")

  fake.respond("GET /api/extension/imports/imp-1", 200, { import = { id = "imp-1", state = "added", emote = { name = "FeelsWeirdMan" }, server = { id = "111", name = "Main" } } })
  fake.run_timers()
  contains(ch:last(), "Added [https://cdn.7tv.app/emote/01GB4FWTR8000DGEZ8VYY59RBN/1x.webp] FeelsWeirdMan to Main")
  contains(ch:last(), "Undo")
  eq(ch.last_link.value, "https://usekao.com/dashboard/servers/111")

  fake.respond("DELETE /api/extension/imports/imp-1", 200, { undo = "undone", import = { id = "imp-1", state = "undone", emote = { name = "FeelsWeirdMan" }, server = { name = "Main" } } })
  fake.commands["/kao"]({ words = { "/kao", "undo", "imp-1" }, channel = ch })
  contains(ch:last(), "was removed from Main")
end)

test("one add is one line: it changes in place, turns green, and is copied to Mentions", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("xqc")
  fake.mentions = fake.channel("/mentions")
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-6", state = "queued", queue = { message = "Discord is pacing new emotes" } } })
  fake.commands["/kao"]({ words = { "/kao", "add", "https://7tv.app/emotes/01GB4FWTR8000DGEZ8VYY59RBN", "1" }, channel = ch })
  eq(#ch.messages, 1, "lines in chat")
  contains(ch:last(), "Discord is pacing new emotes")
  eq(ch:last_object().init.highlight_color, "#507C4DFF", "working colour")
  ch:add_system_message("someone else chatting")

  fake.respond("GET /api/extension/imports/imp-6", 200, { import = { id = "imp-6", state = "added", emote = { name = "FeelsWeirdMan" }, server = { id = "111", name = "Main" } } })
  fake.run_timers()
  eq(#ch.messages, 2, "the add line was replaced, not repeated")
  contains(ch.messages[1], "Added")
  eq(ch.objects[1].init.highlight_color, "#502ECC71", "added colour")
  eq(#fake.mentions.messages, 1, "lines in Mentions")
  contains(fake.mentions:last(), "Added")

  fake.run_timers()
  if ch.messages[1]:find("Undo", 1, true) then error("Undo should go once the 30 s window has passed") end
end)

test("a line the chat has already dropped is posted again with the result", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("xqc")
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-7", state = "adding" } })
  fake.commands["/kao"]({ words = { "/kao", "add", "https://7tv.app/emotes/01GB4FWTR8000DGEZ8VYY59RBN", "1" }, channel = ch })
  ch:drop_all()
  fake.respond("GET /api/extension/imports/imp-7", 200, { import = { id = "imp-7", state = "failed", failure = { message = "Main has no free slots", fixUrl = "https://usekao.com/dashboard/servers/111" } } })
  fake.run_timers()
  eq(#ch.messages, 1)
  contains(ch:last(), "wasn't added: Main has no free slots")
  eq(ch:last_object().init.highlight_color, "#50E74C3C", "failed colour")
  eq(ch.last_link.value, "https://usekao.com/dashboard/servers/111")
end)

test("/kao add finds an emote by name in the channel's sets", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("forsen", "22484632")
  fake.respond("GET /v3/users/twitch/22484632", 200, { emote_set = { emotes = {} } })
  fake.respond("GET /v1/room/id/22484632", 200, { sets = { ["1"] = { emoticons = { { id = 592863, name = "Hmm" } } } } })
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-8", state = "adding" } })
  fake.commands["/kao"]({ words = { "/kao", "add", "Hmm" }, channel = ch })
  local post = fake.last_request("POST /api/extension/imports")
  eq(post.body.provider, "FFZ")
  eq(post.body.emoteId, "592863")
end)

test("/kao recent lists the last adds with their outcome", function()
  boot(linked())
  local ch = fake.channel("forsen")
  fake.respond("GET /api/extension/imports?limit=5", 200, { imports = {
    { state = "added", emote = { name = "catJAM", previewUrl = "https://usekao.com/api/ingress/a" }, server = { name = "Main" } },
    { state = "failed", emote = { name = "Hmm" }, server = { name = "Main" }, failure = { message = "No free slots" } },
  } })
  fake.commands["/kao"]({ words = { "/kao", "recent" }, channel = ch })
  eq(#ch.messages, 3)
  contains(ch.messages[2], "✓ [https://usekao.com/api/ingress/a] catJAM → Main")
  contains(ch.messages[3], "✗ Hmm → Main: No free slots")
end)

test("a refused add shows Kao's reason", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("forsen")
  fake.respond("POST /api/extension/imports", 409, { error = "Main is out of static slots", code = "NO_SLOTS" })
  fake.commands["/kao"]({ words = { "/kao", "add", "https://7tv.app/emotes/01GB4FWTR8000DGEZ8VYY59RBN", "1" }, channel = ch })
  contains(ch:last(), "out of static slots")
end)

test("/kao add uses the default server when none is named", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-2", state = "queued", queue = { message = "Waiting for Discord" } } })
  local ch = fake.channel("forsen")
  fake.commands["/kao"]({ words = { "/kao", "add", "https://7tv.app/emotes/01GB4FWTR8000DGEZ8VYY59RBN" }, channel = ch })
  eq(fake.last_request("POST /api/extension/imports").body.serverId, "333")
  contains(ch:last(), "Waiting for Discord")
end)

test("a revoked link (401) clears the saved token", function()
  boot(linked())
  local ch = fake.channel("forsen")
  fake.respond("GET /api/extension/servers", 401, { error = "Invalid extension bearer token" })
  fake.commands["/kao"]({ words = { "/kao", "servers" }, channel = ch })
  contains(ch:last(), "link has ended")
  eq(require("store").session(), nil)
end)

test("FFZ emotes are added by the ID in their FrankerFaceZ link", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local menu = fake.menu()
  fake.menu_hook({ message_element = fake.element(FFZ), menu = menu, channel = fake.channel("sodapoppin") })
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-4", state = "adding" } })
  menu.menus[1].items[1].cb()
  local post = fake.last_request("POST /api/extension/imports")
  eq(post.body.provider, "FFZ")
  eq(post.body.emoteId, "592863")
end)

test("Moltorino fallback: resolves a tooltip-only FFZ emote in the channel's FFZ sets", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("sodapoppin", "26301881")
  local menu = fake.menu()
  local element = fake.element(nil, { type = "emote", tooltip = "Hmm<br>Channel FFZ Emote<br>By: VulpesHD" })
  fake.menu_hook({ message_element = element, menu = menu, channel = ch })
  fake.respond("GET /v1/room/id/26301881", 200, { sets = { ["1"] = { emoticons = { { id = 592863, name = "Hmm" } } } } })
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-5", state = "adding" } })
  menu.menus[1].items[1].cb()
  local post = fake.last_request("POST /api/extension/imports")
  eq(post.body.provider, "FFZ")
  eq(post.body.emoteId, "592863")
end)

test("Moltorino fallback: resolves a tooltip-only emote by name before adding", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local ch = fake.channel("forsen", "22484632")
  local menu = fake.menu()
  local element = fake.element(nil, { type = "emote", tooltip = "FeelsOkayMan<br>Channel 7TV Emote<br>By: someone" })
  fake.menu_hook({ message_element = element, menu = menu, channel = ch })
  eq(#menu.menus, 1)
  fake.respond("GET /v3/users/twitch/22484632", 200, { emote_set = { emotes = { { id = "01ABC", name = "FeelsOkayMan" } } } })
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-3", state = "adding" } })
  menu.menus[1].items[1].cb()
  eq(fake.last_request("POST /api/extension/imports").body.emoteId, "01ABC")
end)

test("Moltorino fallback: a personal 7TV emote is found in the sender's personal set", function()
  boot(linked())
  fake.respond("GET /api/extension/servers", 200, SERVERS)
  require("servers").refresh()
  local menu = fake.menu()
  local element = fake.element(nil, { type = "emote", tooltip = "classic<br>Personal 7TV Emote<br>By: someone" })
  fake.menu_hook({ message_element = element, message = { user_id = "71092938" }, menu = menu, channel = fake.channel("forsen", "22484632") })
  eq(#menu.menus, 1)
  fake.respond("GET /v3/users/twitch/71092938", 200, { user = { emote_sets = {
    { id = "chan", flags = 0 },
    { id = "pers", flags = 4 },
  } } })
  fake.respond("GET /v3/emote-sets/pers", 200, { emotes = { { id = "01PERSONAL", name = "classic" } } })
  fake.respond("POST /api/extension/imports", 202, { import = { id = "imp-9", state = "adding" } })
  menu.menus[1].items[1].cb()
  eq(fake.last_request("POST /api/extension/imports").body.emoteId, "01PERSONAL")
end)

for _, t in ipairs(tests) do
  local ok, err = pcall(t.fn)
  if ok then
    print("ok   " .. t.name)
  else
    failures = failures + 1
    print("FAIL " .. t.name .. "\n     " .. tostring(err))
  end
end
print(string.format("%d tests, %d failed", #tests, failures))
os_exit(failures == 0 and 0 or 1)
