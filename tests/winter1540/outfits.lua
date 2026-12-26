-- Run from repository root with texlua.
HIRELING_SKILLS = setmetatable({}, { __index = function() return { 1 } end })
HIRELING_OUTFITS = HIRELING_SKILLS
Player = {}
CORE_DIRECTORY = "data"
PLAYERSEX_MALE = 1
PLAYERSEX_FEMALE = 0
configKeys = {}
configManager = { getBoolean = function() return false end }
GameStore = { States = {}, OfferTypes = {} }
GameStore.Categories = { dofile("data/modules/scripts/gamestore/catalog/cosmetics_outfits.lua") }
local file = assert(io.open("data/libs/gamestore/purchases.lua"))
local purchase = assert(file:read("*a"):match("(local function processOutfitPurchase.-)local function processMountPurchase"))
file:close()
GameStore.processOutfitPurchase = assert(load(purchase .. "\nreturn processOutfitPurchase"))()
local offer
for _, category in ipairs(GameStore.Categories) do
	for _, entry in ipairs(category.offers or {}) do
		if entry.id == 54029 then
			assert(not offer and category.name == "Outfits")
			offer = entry
		end
	end
end
assert(offer.price == 870 and offer.addon == 3)
local action, reward = {}, {}
function Action() return action end
function action:id(a, b) assert(a == 55776 and b == 55775) end
function action:register() end
function CreatureEvent(name) assert(name == "OmegaKnightReward") return reward end
function reward:register() end
dofile("data/scripts/actions/other/omega_knight_addons.lua")
dofile("data/scripts/creaturescripts/monster/omega_knight_reward.lua")
local p = {}
function p:getId() return 7 end
function p:isPlayer() return true end
function p:isPremium() return true end
function p:getSex() return self.sex end
function p:getPosition() return self end
function p:sendMagicEffect() end
function p:sendCancelMessage() end
function p:hasOutfit(id, mask)
	local current = self.looks[id]
	return current ~= nil and (mask == 0 or current == mask or current == 3)
end
function p:addOutfit(id, mask)
	self.looks[id] = (self.looks[id] or 0) | (mask or 0)
	return true
end
p.addOutfitAddon = p.addOutfit
function Creature(id) assert(id == 7) return p end
local boss = { getMaster = function() end, getDamageMap = function() return { [7] = {} } end }
local item = { getId = function(self) return self.id end }
function item:remove(n) self.used = self.used + n return true end
for sex = 0, 1 do
	p.sex, p.looks = sex, {}
	item.id, item.used = 55776, 0
	action.onUse(p, item)
	assert(item.used == 0)
	reward.onDeath(boss)
	for _, id in ipairs({ 55776 - sex, 55775 + sex }) do
		item.id = id
		action.onUse(p, item)
		action.onUse(p, item)
	end
	assert(item.used == 2 and p.looks[2026] == 3 and p.looks[2027] == 3)
	GameStore.processOutfitPurchase(p, offer.sexId, offer.addon)
	assert(p.looks[2029] == 3 and p.looks[2030] == 3)
	assert(not pcall(GameStore.processOutfitPurchase, p, offer.sexId, offer.addon))
end

Game = { isLookTypeRegistered = function() return true end }
function Game.createNpcType()
	return { register = function() end, addDialogOptions = function() end }
end
KeywordHandler = { new = function() return {} end }
FocusModule = KeywordHandler
Player = function(player) return player end
MsgContains = function(message, word) return message == word end
local handler = {}
NpcHandler = { new = function() return handler end }
function handler:checkInteraction() return true end
function handler:setCallback(_, cb) self.cb = cb end
function handler:setTopic(_, topic) self.topic = topic end
function handler:getTopic() return self.topic end
function handler:setMessage() end
function handler:addModule() end
function handler:say() end
function p:kv() return self end
function p:get(key) return self[key] end
function p:set(key, value) self[key] = value end
function p:addItem(id, count, drop)
	assert(id == 55775 and count == 1 and not drop)
	return self.space
end
for _, pack in ipairs({ "data-otservbr-global", "data-canary" }) do
	assert(loadfile(pack .. "/monster/winter_update_2026/bosses/banners_nemesis.lua"))
	dofile(pack .. "/npc/winter_update_2026/ash_sentry.lua")
	local function buy()
		assert(handler.cb({}, p, 1, "seal"))
		assert(handler.cb({}, p, 1, "yes"))
	end
	p.space, p["blood-cinders"] = true, 119999
	buy()
	assert(p["blood-cinders"] == 119999)
	p.space, p["blood-cinders"] = false, 120005
	buy()
	assert(p["blood-cinders"] == 120005)
	p.space = true
	buy()
	assert(p["blood-cinders"] == 5)
end
print("15.40 outfits passed")
