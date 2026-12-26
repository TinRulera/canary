-- Run from repository root with Lua 5.1+ or texlua. No live database required.
CORE_DIRECTORY = "data"
local function read(path)
	local file = assert(io.open(path))
	local data = file:read("*a")
	file:close()
	return data
end
local items = read("data/items/items.xml")
local catalog = {}
for id, name in items:gmatch('<item id="(%d+)"[^>]- name="([^"]+)"') do
	catalog[name] = tonumber(id)
end
local constants = read("src/lua/functions/core/game/lua_enums.cpp") .. read("src/utils/utils_definitions.hpp") .. read("src/creatures/creatures_definitions.hpp")
local function loadDirectory(path, count)
	local files = assert(io.popen('find "' .. path .. '" -type f -name "*.lua"'))
	for file in files:lines() do
		for name in read(file):gmatch("%u[%u_]+") do
			if name:match("^CONST_") or name:match("^COMBAT_") or name:match("^RARITY_") or name:match("^BESTY_") then
				assert(constants:find(name, 1, true) or name:match("^RARITY_"), name)
				_G[name] = name
			end
		end
		local before = count()
		dofile(file)
		assert(count() == before + 1, file)
	end
	assert(files:close())
end

-- Official staticdata 15.40.caad4a, race and outfit IDs.
local clientIds = {
	["Banner's Nemesis"] = { 2902, 1992 },
	["Ratasha"] = { 2868, 1997 },
	["Rathena"] = { 2869, 1997 },
	["Rathilda"] = { 2867, 1997 },
	["The Greedking"] = { 2871, 2001 },
	["Giant Rat"] = { 2896, 1993 },
	["Greater Greed"] = { 2901, 2000 },
	["Greed Elemental"] = { 2899, 1998 },
	["Greedcarrier Rat"] = { 2897, 1994 },
	["Greedweaver"] = { 2900, 1999 },
	["Hoarder Rat"] = { 2898, 1995 },
	["Omega Bastion"] = { 2884, 1989 },
	["Omega Battler"] = { 2885, 1990 },
	["Omega Bulwark"] = { 2883, 1988 },
	["Omega Cinderflayer"] = { 2887, 1989 },
	["Omega Moonbreaker"] = { 2886, 1988 },
	["Omega Rampart"] = { 2888, 1990 },
}

local function test(pack, modern)
	local monsters, npcs, handlers, races = {}, {}, {}, {}
	local total, hunts, bosses, actors, people = 0, 0, 0, 0, 0
	Game = {}
	function Game.isLookTypeRegistered(id)
		return id > 0 and (modern or id < 1988)
	end
	function Game.createMonsterType(name)
		return { register = function(_, m)
			assert(not monsters[name], name)
			monsters[name] = m
			total = total + 1
			assert(Game.isLookTypeRegistered(m.outfit.lookType))
			assert(m.health > 0 and m.health == m.maxHealth)
			local race = m.raceId or (m.bosstiary and m.bosstiary.bossRaceId)
			if race then
				assert(not races[race] and m.experience > 0)
				local ids = assert(clientIds[name], name)
				assert(race == ids[1] and (not modern or m.outfit.lookType == ids[2]), name)
				races[race] = name
			end
			if m.Bestiary then
				hunts = hunts + 1
				assert(m.flags.isPreyable and m.Bestiary.SecondUnlock < m.Bestiary.toKill)
				assert(#m.elements == 7 and #m.attacks >= 2)
			elseif m.bosstiary then
				bosses = bosses + 1
				assert(m.flags.rewardBoss and m.bosstiary.bossRace)
			else
				actors = actors + 1
				assert(m.experience == 0 and #m.loot == 0)
			end
			for _, entry in ipairs(m.loot) do
				assert(entry.chance > 0 and entry.chance <= 100000, name)
				assert((entry.minCount or 1) <= (entry.maxCount or 1), name)
				assert(items:find('id="' .. entry.id .. '"', 1, true))
			end
			for _, attack in ipairs(m.attacks) do
				if attack.name == "speed" then
					assert(attack.speedChange < 0 and attack.duration > 0)
				else
					assert(attack.maxDamage < 0 and attack.minDamage >= attack.maxDamage, name)
				end
				if attack.name == "combat" then assert(attack.effect and attack.type) end
			end
		end }
	end
	function Game.createNpcType(name)
		assert(not npcs[name])
		local npc = {}
		function npc:register(config)
			assert(config.name == name and Game.isLookTypeRegistered(config.outfit.lookType))
			people = people + 1
			npcs[name] = self
		end
		return npc
	end
	KeywordHandler = { new = function() return {} end }
	FocusModule = KeywordHandler
	NpcHandler = { new = function()
		return {
			setMessage = function(self, _, message) self.greeting = message end,
			getTopic = function(self) return self.topic or 0 end,
			setTopic = function(self, _, topic) self.topic = topic end,
			setCallback = function(self, _, cb) self.cb = cb end,
			addModule = function(self, _, name) handlers[name] = self end,
			checkInteraction = function() return true end,
			say = function(self, text) self.reply = text end,
		}
	end }
	MsgContains = function(msg, keyword) return msg == keyword end
	Player = function(p) return p end
	local kv = { ["bounty-points"] = 71, ["daily-rerolls"] = 4, ["cosmetic-tokens"] = 23 }
	function kv:scoped() return self end
	function kv:get(key) return self[key] end
	function kv:set(key, value) self[key] = value end
	local player = { getId = function() return 7 end, kv = function() return kv end,
		addItem = function(self, id) self.received = id return true end }
	function ItemType(item)
		local id = assert(catalog[item], "Missing item: " .. item)
		return { getId = function() return modern and id or 0 end }
	end
	loadDirectory(pack .. "/monster/winter_update_2026", function() return total end)
	loadDirectory(pack .. "/npc/winter_update_2026", function() return people end)
	assert(#monsters["Giant Rat"].loot == (modern and 11 or 7))
	if modern then
		local drops = {}
		for name, monster in pairs(monsters) do
			if monster.Bestiary then
				assert(catalog[name:lower() .. " soul core"], name)
			end
			for _, entry in ipairs(monster.loot) do
				drops[entry.id] = true
			end
		end
		for _, id in ipairs({ 55335, 55336, 55337, 55411, 55632, 55634, 55635, 55636, 55637, 55638, 55639, 55640, 55641, 55642, 55643, 55644, 55652, 55653, 55654, 55825, 55894, 55895, 55896 }) do
			assert(drops[id], id)
		end
	end
	for _, name in ipairs({ "Omega Cinderflayer", "Omega Moonbreaker", "Omega Rampart" }) do
		assert(monsters[name].events[1] == "RedGulletCinders" and #monsters[name].loot == 0)
	end
	for name, m in pairs(monsters) do
		for _, summon in ipairs(m.summon and m.summon.summons or {}) do
			assert(monsters[summon.name], name)
		end
	end
	for name, npc in pairs(npcs) do
		local handler = assert(handlers[name])
		if name == "Ash Sentry" then
			kv["blood-cinders"] = 3500
			handler.cb(npc, player, 1, "rending")
			handler.cb(npc, player, 1, "yes")
			assert(not player.received and kv["blood-cinders"] == 3500)
			handler.cb(npc, player, 1, "warding")
			handler.cb(npc, player, 1, "yes")
			assert(player.received == 55555 and kv["blood-cinders"] == 0)
		end
		local words = { "job", "tasks", "rewards" }
		for word in assert(handler.greeting):gmatch("{([^}]+)}") do
			if word ~= "bye" then words[#words + 1] = word end
		end
		for _, word in ipairs(words) do
			handler.reply = nil
			assert(handler.cb(npc, player, 1, word) and handler.reply)
			if word == "tasks" then assert(handler.reply:find("71 bounty")) end
			if word == "rewards" then assert(handler.reply:find("23 Cosmetic")) end
		end
	end
	assert(total == 31 and hunts == 12 and bosses == 5 and actors == 14 and people == 20)
	assert(monsters["Giant Rat"].outfit.lookType == (modern and 1993 or 305))
	print(pack, modern and "1540" or "fallback", total, people)
end
for _, pack in ipairs({ "data-otservbr-global", "data-canary" }) do
	test(pack, false)
	test(pack, true)
end

-- Exercise the timer used by the XP event without loading other event callbacks.
local script = read("data/events/scripts/player.lua")
local timer = assert(script:match("(local function useStaminaXpBoost.-)local function useConcoctionTime"))
local run = assert((loadstring or load)(timer .. "\nreturn useStaminaXpBoost"))()
local minutes, seconds, percent = 2, 60, 50
local p = {
	getId = function() return 1 end,
	getXpBoostTime = function() return seconds end,
	setXpBoostTime = function(_, value) seconds = value end,
	setXpBoostPercent = function(_, value) percent = value end,
	kv = function() return {
		get = function(_, key) assert(key == "reward-minutes") return minutes end,
		set = function(_, key, value) assert(key == "reward-minutes") minutes = value end,
	} end,
}
NextUseXpStamina = { [1] = os.time() - 1 }
run(p)
assert(minutes == 1 and seconds == 0 and percent == 0)
run(p)
assert(minutes == 1)
NextUseXpStamina[1] = os.time() - 1
run(p)
assert(minutes == 0 and seconds == 0)
print("OK: independent XP timers")
local event
function CreatureEvent(name)
	assert(name == "RedGulletCinders")
	return { register = function(self) event = self end }
end
dofile("data/scripts/creaturescripts/monster/red_gullet_cinders.lua")
local zone, stamina, master = "outside", 841, nil
local kv = {
	get = function(self, key) return self[key] end,
	set = function(self, key, value) self[key] = value end,
}
local hunter = {
	isPlayer = function() return true end,
	getStamina = function() return stamina end,
	kv = function() return kv end,
	sendTextMessage = function() end,
}
local summon = { isPlayer = function() return false end, getMaster = function() return hunter end }
local victim = {
	getMaster = function() return master end,
	getPosition = function(self) return self end,
	getZones = function() return { { getName = function() return zone end } } end,
}
assert(event.onDeath(victim, nil, hunter))
zone, stamina = "red-gullet", 840
assert(event.onDeath(victim, nil, hunter))
stamina, master = 841, hunter
assert(event.onDeath(victim, nil, hunter))
assert(not kv["blood-cinders"])
master = nil
assert(event.onDeath(victim, nil, nil, summon))
assert(kv["blood-cinders"] == 1 and kv["red-gullet-charges"] == 1)
kv["red-gullet-charges"] = 249
assert(event.onDeath(victim, nil, hunter, hunter))
assert(event.onDeath(victim, nil, hunter, hunter))
assert(kv["blood-cinders"] == 17 and kv["red-gullet-charges"] == 250)
print("OK: Red Gullet zone, stamina, player and summon attribution, charge cap")
