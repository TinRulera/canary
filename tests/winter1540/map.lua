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
dofile(file)
assert(not areas[6])
for z = 7, 10 do assert(areas[z]) end
print("OK: Red Gullet floors registered only for otservbr")
