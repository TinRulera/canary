local mapName, areas = "another-world", {}
configKeys = { MAP_NAME = 1 }
configManager = { getString = function(key)
	assert(key == configKeys.MAP_NAME)
	return mapName
end }
function Zone(name)
	assert(name == "red-gullet")
	return { addArea = function(_, a, b)
		assert(a.z == b.z and not areas[a.z] and a.x <= b.x and a.y <= b.y)
		areas[a.z] = {a, b}
	end }
end
local file = "data-otservbr-global/scripts/globalevents/winter_1540.lua"
dofile(file)
assert(not next(areas))
mapName = "otservbr"
local callbacks, boundary, login = {}, {}, {}
function EventCallback() return callbacks end
function ZoneEvent() return boundary end
function CreatureEvent() return login end
function callbacks:register() end
boundary.register, login.register = callbacks.register, callbacks.register
function addEvent(fn, delay, id) assert(delay == 100) fn(id) end
local ringId, level, inside, active = 55237, 300, true, nil
local player = {}
function Player(id) assert(id == 8) return player end
function player:getId() return 8 end
function player:isPlayer() return true end
function player:getLevel() return level end
function player:getSlotItem() return { getId = function() return ringId end } end
function player:getZones() return inside and { { getName = function() return "red-gullet" end } } or {} end
function player:removeCondition(_, _, id) if active == id then active = nil end end
function player:addCondition(condition) active = condition.id end
function Condition(_, _, id) return { id = id, setParameter = function() end } end
for name in io.open(file):read("*a"):gmatch("CONDITION_PARAM_[A-Z_]+") do _G[name] = name end
CONST_SLOT_RING = 9
dofile(file)
assert(not areas[6])
for z = 7, 10 do assert(areas[z]) end
print("OK: Red Gullet floors registered only for otservbr")
for _, id in ipairs({ 55237, 55243, 55245, 55556 }) do
	ringId = id
	assert(login.onLogin(player) and active == id)
	boundary.afterLeave(nil, player)
	assert(not active)
	inside = false
	callbacks.playerOnInventoryUpdate(player, player:getSlotItem(), 9, true)
	assert(not active)
	inside = true
	boundary.afterEnter(nil, player)
	assert(active == id)
	callbacks.playerOnInventoryUpdate(player, player:getSlotItem(), 9, false)
	assert(not active)
	level = 299
	login.onLogin(player)
	assert(not active)
	level = 300
end
print("OK: four ring conditions, login, level, equipment and zone boundaries")
