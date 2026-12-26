local dailyRewardShrine = Action()

function dailyRewardShrine.onUse(player, item, fromPosition, itemEx, toPosition)
	DailyReward.shrines[player:getId()] = { guid = player:getGuid(), id = item:getId(), pos = item:getPosition(), expires = os.time() + 60 }
	DailyReward.loadDailyReward(player:getId(), 0)
	return true
end

dailyRewardShrine:id(25720, 25721, 25722, 25723, 25802, 25803)
dailyRewardShrine:register()
