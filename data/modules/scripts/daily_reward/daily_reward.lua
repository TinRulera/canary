DailyRewardSystem = {
	Developer = "Westwol, Marcosvf132",
	Version = "1.3",
	lastUpdate = "12/10/2020 - 20:30",
	ToDo = "Move this system to CPP",
}

local ServerPackets = {
	ShowDialog = 0xED, -- universal
	DailyRewardCollectionState = 0xDE, -- undone
	OpenRewardWall = 0xE2, -- Done
	CloseRewardWall = 0xE3, -- is it necessary?
	DailyRewardBasic = 0xE4, -- Done
	DailyRewardHistory = 0xE5, -- Done
	-- RestingAreaState = 0xA9 -- Moved to cpp
}

local ClientPackets = {
	OpenRewardWall = 0xD8,
	OpenRewardHistory = 0xD9,
	SelectReward = 0xDA,
	CollectionResource = 0x14,
	JokerResource = 0x15,
}

--[[-- Constants
Please do not edit any of the next constants:
	]]

--[[ Overall ]]
--
local DAILY_REWARD_COUNT = 7
local REWARD_FROM_SHRINE = 0
local REWARD_FROM_PANEL = 1

--[[ Bonuses ]]
--
local DAILY_REWARD_NONE = 1
local DAILY_REWARD_HP_REGENERATION = 2
local DAILY_REWARD_MP_REGENERATION = 3
local DAILY_REWARD_STAMINA_REGENERATION = 4
local DAILY_REWARD_DOUBLE_HP_REGENERATION = 5
local DAILY_REWARD_DOUBLE_MP_REGENERATION = 6
local DAILY_REWARD_SOUL_REGENERATION = 7

--[[ Reward Types ]]
--

-- Server Types
local DAILY_REWARD_STATUS_FREE = 0
local DAILY_REWARD_STATUS_PREMIUM = 1

local DailyRewardItems = {
	[0] = { 266, 268 }, -- God/no vocation character
	[VOCATION.BASE_ID.PALADIN] = { 266, 236, 268, 237, 7642, 23374, 3203, 3161, 3178, 3153, 3197, 3149, 3164, 3200, 3192, 3188, 3190, 3189, 3191, 3158, 3152, 3180, 3173, 3176, 3195, 3175, 3155, 3202 },
	[VOCATION.BASE_ID.DRUID] = { 266, 268, 237, 238, 23373, 3203, 3161, 3178, 3153, 3197, 3149, 3164, 3200, 3192, 3188, 3190, 3189, 3156, 3191, 3158, 3152, 3180, 3173, 3176, 3195, 3175, 3155, 3202 },
	[VOCATION.BASE_ID.SORCERER] = { 266, 268, 237, 238, 23373, 3203, 3161, 3178, 3153, 3197, 3149, 3164, 3200, 3192, 3188, 3190, 3189, 3191, 3158, 3152, 3180, 3173, 3176, 3195, 3175, 3155, 3202 },
	[VOCATION.BASE_ID.KNIGHT] = { 266, 236, 239, 7643, 23375, 268, 3203, 3161, 3178, 3153, 3197, 3149, 3164, 3200, 3192, 3188, 3190, 3189, 3191, 3158, 3152, 3180, 3173, 3176, 3195, 3175, 3155, 3202 },
	[VOCATION.BASE_ID.MONK] = { 266, 236, 268, 237, 7642, 23374, 3203, 3161, 3178, 3153, 3197, 3149, 3164, 3200, 3192, 3188, 3190, 3189, 3191, 3158, 3152, 3180, 3173, 3176, 3195, 3175, 3155, 3202 },
}

DailyReward = {
	testMode = false,
	serverTimeThreshold = (24 * 60 * 60), -- Counting down 24hours from last server save

	storages = {
		-- Player
		currentDayStreak = 14897,
		nextRewardTime = 14899,
		collectionTokens = 14901,
		staminaBonus = 14902,
		jokerTokens = 14903,
		-- Global
		lastServerSave = 14110,
		avoidDouble = 13412,
		notifyReset = 13413,
		avoidDoubleJoker = 13414,
	},

	strikeBonuses = {
		-- day
		[1] = { text = "No bonus for first day" },
		[2] = { text = "Hit Point Regeneration" },
		[3] = { text = "Mana Regeneration" },
		[4] = { text = "Stamina Regeneration" },
		[5] = { text = "Double Hit Point Regeneration" },
		[6] = { text = "Double Mana Regeneration" },
		[7] = { text = "Soul Points Regeneration" },
	},

	rewards = {
		{ type = 4, freeAccount = 2, premiumAccount = 4 },
		{ type = 2, freeAccount = 1, premiumAccount = 2 },
		{ type = 1, freeAccount = 1, premiumAccount = 1 },
		{ type = 3, freeAccount = 10, premiumAccount = 25 },
		{ type = 4, freeAccount = 3, premiumAccount = 6 },
		{ type = 2, freeAccount = 1, premiumAccount = 2 },
		{ type = 3, freeAccount = 20, premiumAccount = 50 },
	},
	shrines = {},
}

function onRecvbyte(player, msg, byte)
	if byte == ClientPackets.OpenRewardWall then
		DailyReward.loadDailyReward(player:getId(), REWARD_FROM_PANEL)
	elseif byte == ClientPackets.OpenRewardHistory then
		player:sendRewardHistory()
	elseif byte == ClientPackets.SelectReward then
		player:selectDailyReward(msg)
	end
end

-- Core functions
DailyReward.insertHistory = function(playerId, dayStreak, description)
	return db.query(string.format("INSERT INTO `daily_reward_history`(`player_id`, `daystreak`, `timestamp`, `description`) VALUES (%s, %s, %s, %s)", playerId, dayStreak, os.time(), db.escapeString(description)))
end

DailyReward.retrieveHistoryEntries = function(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	local entries = {}
	local resultId = db.storeQuery("SELECT * FROM `daily_reward_history` WHERE `player_id` = " .. player:getGuid() .. " ORDER BY `timestamp` DESC LIMIT 15;")
	if resultId then
		repeat
			local entry = {
				description = Result.getString(resultId, "description"),
				timestamp = Result.getNumber(resultId, "timestamp"),
				daystreak = Result.getNumber(resultId, "daystreak"),
			}
			table.insert(entries, entry)
		until not Result.next(resultId)
		Result.free(resultId)
	end
	return entries
end

DailyReward.loadDailyReward = function(playerId, target)
	local player = Player(playerId)
	if not player then
		return false
	end

	if target == REWARD_FROM_SHRINE then -- if you receive 0 (shrine) send 1
		target = 1
	else
		target = 0 -- if you receive 1 (panel) send 0
	end

	player:sendCollectionResource(ClientPackets.JokerResource, player:getJokerTokens())
	player:sendCollectionResource(ClientPackets.CollectionResource, player:getCollectionTokens())
	player:sendDailyReward()
	player:sendOpenRewardWall(target)
	player:sendDailyRewardCollectionState(DailyReward.isRewardTaken(player:getId()) and DAILY_REWARD_COLLECTED or DAILY_REWARD_NOTCOLLECTED)
	return true
end

DailyReward.pickedReward = function(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end

	-- Reset day streak to 0 when reaches last reward
	if player:getDayStreak() ~= 6 then
		player:setDayStreak(player:getDayStreak() + 1)
	else
		player:setDayStreak(0)
	end

	player:setStreakLevel(player:getStreakLevel() + 1)
	player:setStorageValue(DailyReward.storages.avoidDouble, GetDailyRewardLastServerSave())
	player:setDailyRewardClaimedServerSave(GetDailyRewardServerSaveCount())
	player:setDailyReward(DAILY_REWARD_COLLECTED)
	player:setNextRewardTime(GetDailyRewardLastServerSave() + DailyReward.serverTimeThreshold)
	player:getPosition():sendMagicEffect(CONST_ME_FIREWORK_YELLOW)
	return true
end

DailyReward.isShrine = function(target)
	if target ~= 0 then
		return false
	end
	return true
end

DailyReward.isRewardTaken = function(playerId)
	local player = Player(playerId)
	if not player then
		return false
	end
	local playerStorage = player:getStorageValue(DailyReward.storages.avoidDouble)
	if playerStorage == GetDailyRewardLastServerSave() then
		return true
	end
	return false
end

-- Returns how many claim windows (periods between two server saves) passed without a claim.
DailyReward.getMissedDays = function(player, lastServerSave)
	local claimedServerSave = player:getDailyRewardClaimedServerSave()
	local serverSaveCount = GetDailyRewardServerSaveCount()
	if claimedServerSave then
		return math.max(0, serverSaveCount - claimedServerSave - 1)
	end

	-- A legacy claim predates the counter: all completed windows since its
	-- introduction were missed, except the window before the first server save.
	local missedServerSaves = math.max(0, serverSaveCount - 1)
	-- Keep the elapsed-time fallback for older gaps, but do not let rounding or
	-- a changed save time erase windows already recorded by the counter.
	local nextRewardTime = player:getNextRewardTime()
	if nextRewardTime >= lastServerSave then
		return missedServerSaves
	end
	return math.max(missedServerSaves, math.floor((lastServerSave - nextRewardTime) / DailyReward.serverTimeThreshold + 0.5))
end

-- The current window is the one the player must claim in to keep the streak.
DailyReward.settleMissedDays = function(player, lastServerSave)
	player:setDailyRewardClaimedServerSave(GetDailyRewardServerSaveCount() - 1)
	player:setNextRewardTime(lastServerSave)
end

DailyReward.init = function(playerId)
	local player = Player(playerId)

	if not player then
		return false
	end

	if player:getJokerTokens() < 3 and tonumber(os.date("%m")) ~= player:getStorageValue(DailyReward.storages.avoidDoubleJoker) then
		player:setStorageValue(DailyReward.storages.avoidDoubleJoker, tonumber(os.date("%m")))
		player:setJokerTokens(player:getJokerTokens() + 1)
	end

	local lastServerSave = GetDailyRewardLastServerSave()
	if not player:getDailyRewardClaimedServerSave() and player:getNextRewardTime() == 0 then
		-- Never claimed: start tracking from the current window so a configured start streak is kept until it is missed
		DailyReward.settleMissedDays(player, lastServerSave)
	end

	local missedDays = DailyReward.getMissedDays(player, lastServerSave)
	if missedDays > 0 and player:getStorageValue(DailyReward.storages.notifyReset) ~= lastServerSave then
		player:setStorageValue(DailyReward.storages.notifyReset, lastServerSave)
		if player:getJokerTokens() >= missedDays then
			player:setJokerTokens(player:getJokerTokens() - missedDays)
			player:sendTextMessage(MESSAGE_LOGIN, "You lost " .. missedDays .. " joker tokens to prevent losing your streak.")
		else
			player:setStreakLevel(0)
			if player:getLastLoginSaved() > 0 then -- message wont appear at first character login
				player:setJokerTokens(0)
				player:sendTextMessage(MESSAGE_LOGIN, "You just lost your daily reward streak.")
			end
		end
		DailyReward.settleMissedDays(player, lastServerSave)
	end

	-- Daily reward golden icon
	if DailyReward.isRewardTaken(player:getId()) then
		player:sendDailyRewardCollectionState(DAILY_REWARD_COLLECTED)
		player:setDailyReward(DAILY_REWARD_COLLECTED)
	else
		player:sendDailyRewardCollectionState(DAILY_REWARD_NOTCOLLECTED)
		player:setDailyReward(DAILY_REWARD_NOTCOLLECTED)
	end
	player:loadDailyRewardBonuses()
end

DailyReward.processReward = function(playerId, target)
	DailyReward.pickedReward(playerId)
	DailyReward.loadDailyReward(playerId, target)
	local player = Player(playerId)
	if player then
		player:loadDailyRewardBonuses()
	end
	return true
end

function Player.sendOpenRewardWall(self, shrine)
	if self:getClient().version < 1200 then
		return true
	end

	local msg = NetworkMessage()
	msg:addByte(ServerPackets.OpenRewardWall) -- initial packet
	msg:addByte(shrine) -- isPlayer taking bonus from reward shrine (1) - taking it from a instant bonus reward (0)
	if DailyReward.testMode or not (DailyReward.isRewardTaken(self:getId())) then
		msg:addU32(0)
	else
		msg:addU32(GetDailyRewardLastServerSave() + DailyReward.serverTimeThreshold)
	end
	msg:addByte(self:getDayStreak()) -- current reward? day = 0, day 1, ... this should be resetted to 0 every week imo
	local streak = self:getStreakLevel()
	if DailyReward.isRewardTaken(self:getId()) and not DailyReward.testMode then
		msg:addByte(2)
		msg:addString("You have already collected today's reward.")
		msg:addByte(0)
	else
		msg:addByte(0)
		msg:addByte(streak > 0 and 2 or 4)
		if streak > 0 then
			msg:addU32(GetDailyRewardLastServerSave() + DailyReward.serverTimeThreshold)
			msg:addU16(0)
		end
	end
	msg:addU16(self:getStreakLevel()) -- day strike
	msg:sendToPlayer(self)
end

function Player.sendCollectionResource(self, byte, value)
	if self:getClient().version < 1200 then
		return true
	end

	-- TODO: Migrate to protocolgame.cpp
	local msg = NetworkMessage()
	msg:addByte(0xEE) -- resource byte
	msg:addByte(byte)
	msg:addU64(value)
	msg:sendToPlayer(self)
end

function Player.selectDailyReward(self, msg)
	local playerId = self:getId()

	if DailyReward.isRewardTaken(playerId) and not DailyReward.testMode then
		self:sendError("You have already collected your daily reward.")
		return false
	end

	if msg:getUnreadBytes() ~= 2 then return false end
	local target = msg:getByte()
	if target > 1 or msg:getByte() ~= 0 then return false end
	local shrine = DailyReward.shrines[playerId]
	DailyReward.shrines[playerId] = nil
	if target == 0 then
		local pos = self:getPosition()
		if not shrine or shrine.guid ~= self:getGuid() or shrine.expires < os.time()
			or pos.z ~= shrine.pos.z or pos:getDistance(shrine.pos) > 1
			or not Tile(shrine.pos) or not Tile(shrine.pos):getItemById(shrine.id) then
			self:sendError("Open a nearby reward shrine first.")
			return false
		end
	end
	local usesToken = not DailyReward.isShrine(target)
	if usesToken and self:getCollectionTokens() < 1 then
		self:sendError("You do not have enough collection tokens to proceed.")
		return false
	end

	local dailyTable = DailyReward.rewards[self:getDayStreak() + 1]
	if not dailyTable then
		self:sendError("Something went wrong and we cannot process this request.")
		return false
	end

	local rewardCount = dailyTable.freeAccount
	if (configManager.getBoolean(configKeys.VIP_SYSTEM_ENABLED) and self:isVip()) or self:isPremium() then
		rewardCount = dailyTable.premiumAccount
	end

	local dailyRewardMessage = false

	if dailyTable.type == 1 then
		local inbox = self:getStoreInbox()
		local scroll = inbox and inbox:getSize() < inbox:getCapacity() and inbox:addItem(25718, 1)
		if not scroll then
			self:sendError("Please make room in your store inbox.")
			return false
		end
		scroll:setAttribute(ITEM_ATTRIBUTE_STORE, systemTime())
		scroll:setCustomAttribute("reward-expiry", os.time() + 7 * 86400)
		dailyRewardMessage = "Temporary temple scroll."
	elseif dailyTable.type == 2 then
		self:addPreyCards(rewardCount)
		dailyRewardMessage = rewardCount .. " Prey Wildcards."
	elseif dailyTable.type == 3 then
		self:kv():set("reward-minutes", 30)
		self:kv():set("reward-percent", rewardCount)
		dailyRewardMessage = rewardCount .. "% XP boost for 30 minutes."
	elseif dailyTable.type == 4 then
		local balance = (self:kv():get("cosmetic-tokens") or 0) + rewardCount
		self:kv():set("cosmetic-tokens", balance)
		dailyRewardMessage = rewardCount .. " Cosmetic Tokens."
	end

	if dailyRewardMessage and usesToken then
		self:setCollectionTokens(self:getCollectionTokens() - 1)
	end

	if dailyRewardMessage then
		if Taskboard and Taskboard.isEnabled() and Taskboard.isTaskboardEligible(self) then
			local state = Taskboard.state.load(self)
			state.bounty.dailyRerolls = math.min(state.general.doubleReroll and 20 or 10, state.bounty.dailyRerolls + 1)
			Taskboard.state.save(self, state)
			Taskboard.wire.sendBalances(self, state)
		end
		-- Registering history
		DailyReward.insertHistory(self:getGuid(), self:getDayStreak(), "Claimed reward no. \z
			" .. self:getDayStreak() + 1 .. ". " .. dailyRewardMessage)
		DailyReward.processReward(playerId, target)
	end

	return true
end

function Player.sendError(self, error)
	local msg = NetworkMessage()
	msg:addByte(ServerPackets.ShowDialog)
	msg:addByte(0x14)
	msg:addString(error, "Player.sendError - error")
	msg:sendToPlayer(self)
end

function Player.sendDailyRewardCollectionState(self, state)
	if self:getClient().version < 1200 then
		return true
	end

	local msg = NetworkMessage()
	msg:addByte(ServerPackets.DailyRewardCollectionState)
	msg:addByte(state)
	msg:sendToPlayer(self)
end

function Player.sendRewardHistory(self)
	if self:getClient().version < 1200 then
		return true
	end

	local msg = NetworkMessage()
	msg:addByte(ServerPackets.DailyRewardHistory)

	local entries = DailyReward.retrieveHistoryEntries(self:getId())
	if #entries == 0 then
		self:sendError("You don't have any entries yet.")
		return false
	end

	msg:addByte(#entries)
	for k, entry in ipairs(entries) do
		msg:addU32(entry.timestamp)
		msg:addByte(0) -- (self:isPremium() and 0 or 0)
		msg:addString(entry.description, "Player.sendRewardHistory - entry.description")
		msg:addU16(entry.daystreak + 1)
	end
	msg:sendToPlayer(self)
end

function Player.sendDailyReward(self)
	if self:getClient().version < 1200 then return end
	local msg = NetworkMessage()
	msg:addByte(ServerPackets.DailyRewardBasic)
	msg:addByte(#DailyReward.rewards)
	for _, reward in ipairs(DailyReward.rewards) do
		for _, amount in ipairs({ reward.freeAccount, reward.premiumAccount }) do
			msg:addByte(1)
			msg:addByte(reward.type)
			if reward.type == 1 then
				msg:addU16(25718)
				msg:addString(ItemType(25718):getName())
			end
			if reward.type == 3 then
				msg:addU16(30)
				msg:addU16(amount)
			else
				msg:addByte(amount)
			end
		end
	end
	msg:addByte(#DailyReward.rewards)
	for day = 1, #DailyReward.rewards do msg:addU32(day) end
	msg:addU16(self:getStreakLevel())
	msg:sendToPlayer(self)
end
