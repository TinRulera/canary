-- Run from repository root with texlua.
local action, registered = {}, {}
function Action() return action end
function action:id(id) registered[id] = true end
function action:register() end
function table.contains() return false end
dofile("data/scripts/actions/items/usable_mount_items.lua")

local keys = { [55626] = 254, [55627] = 255, [55628] = 253 }
for key, mount in pairs(keys) do
	assert(registered[key])
	local premium, enabled, owned, removed = false, false, false, 0
	local player, item = {}, { itemid = key }
	function player:isPremium() return premium end
	function player:sendCancelMessage() assert(not premium) end
	function player:hasMount(id) assert(id == mount) return owned end
	function player:addMount(id)
		assert(id == mount and premium and not owned)
		owned = enabled
		return owned
	end
	function player:addAchievement() assert(owned) end
	function player:say() assert(owned) end
	function item:remove(n) removed = removed + n end
	action.onUse(player, item)
	premium = true
	action.onUse(player, item)
	assert(not owned and removed == 0)
	enabled = true
	assert(action.onUse(player, item) and owned and removed == 1)
	action.onUse(player, item)
	assert(removed == 1)
end

for _, pack in ipairs({ "data-canary", "data-otservbr-global" }) do
	local boss
	Game = {
		createMonsterType = function() return { register = function(_, monster) boss = monster end } end,
		isLookTypeRegistered = function() return true end,
	}
	function ItemType() return { getId = function() return 0 end } end
	dofile(pack .. "/monster/winter_update_2026/bosses/the_greedking.lua")
	local drops = {}
	for _, drop in ipairs(boss.loot) do
		if keys[drop.id] then
			assert(not drops[drop.id] and drop.chance > 0)
			drops[drop.id] = true
		end
	end
	for key in pairs(keys) do assert(drops[key]) end
end
print("OK: Ratmobile key redemption, failed grants, duplicates and both Greedking loot tables")
