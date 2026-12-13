--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local LuaUtil = require(Knit.Shared.LuaUtil)
local QueueMeta = require(Knit.Shared.Enums.QueueMeta)
local QueueState = require(Knit.Shared.Enums.QueueState)
local TeleportUtil = require(Knit.Shared.TeleportUtil)
local PartyRole = require(Knit.Shared.Enums.PartyRole)

local MATCH_FOUND_TIMEOUT_SECONDS = 30

local MatchmakingService: any
local PlayFabService: any
local PartyService: any

local QueueService = Knit.CreateService({
	Name = "QueueService",
	Client = {
		Join = Knit.CreateSignal(),
		Leave = Knit.CreateSignal(),
	},
})

local function setQueue(party: any, state: number, data: any)
	party:setQueueData(data)
	party:setQueueState(state)
	party:sendPartyInfoEvent()
end

-- A new token invalidates every yielding operation started before it
local function nextToken(party: any): number
	party.queueToken = (party.queueToken or 0) + 1
	return party.queueToken
end

local function collectSessions(players: { Player }): { any }
	local sessions = {}
	for _, player in players do
		local session = PlayFabService.getPlayerSession(player):expect()
		if session then
			table.insert(sessions, session)
		end
	end
	return sessions
end

QueueService.joinQueue = LuaUtil.async(function(party: any, queueType: string): boolean
	if party:getQueueState() ~= QueueState.NONE then
		return false
	end

	local token = nextToken(party)
	party.queueType = queueType
	setQueue(party, QueueState.JOINING_QUEUE, nil)

	local ok, err = pcall(function()
		local leader = party:getLeader()
		local players = party:getPlayers()
		
		local sessions = collectSessions(players)
		assert(#sessions == #players, "Missing player session")

		MatchmakingService:bulkCancelMatchmakingTickets(sessions, queueType)
		if party.queueToken ~= token then
			return
		end

		local ticket = MatchmakingService.createMatchmakingTicketForParty(party, queueType):expect()
		if party.queueToken ~= token then
			local session = PlayFabService.getPlayerSession(leader):expect()
			if session then
				MatchmakingService:cancelTicket(session, ticket.TicketId, queueType)
			end
			return
		end

		setQueue(party, QueueState.IN_QUEUE, {
			ticketId = ticket.TicketId,
			queueType = queueType,
			joinTime = os.time(),
			lastPollTime = 0,
		})
	end)

	if not ok then
		warn("[QueueService] Failed to join queue:", queueType, err)
		if party.queueToken == token then
			setQueue(party, QueueState.NONE, nil)
		end
	end

	return ok and party.queueToken == token
end)

function QueueService.leaveQueue(party: any)
	if party:getQueueState() == QueueState.NONE then
		return
	end

	local queueType = party.queueType
	local players = party:getPlayers()

	nextToken(party)
	setQueue(party, QueueState.NONE, nil)

	task.spawn(function()
		MatchmakingService:bulkCancelMatchmakingTickets(collectSessions(players), queueType)
	end)
end

local function requeue(party: any, token: number, queueType: string)
	if party.queueToken ~= token or not table.find(PartyService:getParties(), party) then
		return
	end

	QueueService.leaveQueue(party)
	QueueService.joinQueue(party, queueType)
end

QueueService.onMatchFoundForParty = LuaUtil.async(function(party: any, matchId: string)
	local queueData = party:getQueueData()
	if not queueData then
		return
	end

	local token = party.queueToken
	local queueType = queueData.queueType
	setQueue(party, QueueState.MATCH_FOUND, queueData)

	local leader = party:getLeader()
	local players = party:getPlayers()

	local options = Instance.new("TeleportOptions")
	-- Every lobby server sends the same match ID, so all parties land in the same reserved server
	options.ReservedServerId = matchId
	options:SetTeleportData({
		match = {
			matchId = matchId,
			queueType = queueType,
			teamLeaderUserId = leader.UserId,
		},
		party = {
			leaderUserId = leader.UserId,
			partySize = #players,
		},
	})

	task.delay(MATCH_FOUND_TIMEOUT_SECONDS, requeue, party, token, queueType)

	local placeId = TeleportUtil.getGamePlaceIdForQueueType(queueType)
	TeleportUtil.teleportRetry(placeId, players, options):expect()
end)

function QueueService:KnitStart()
	MatchmakingService.registerMatchFoundObserver(function(party: any, matchId: string)
		QueueService.onMatchFoundForParty(party, matchId)
	end)

	MatchmakingService.registerTicketCanceledObserver(function(party: any, reason: string)
		if reason == "Timeout" then
			requeue(party, party.queueToken, party.queueType)
		else
			QueueService.leaveQueue(party)
		end
	end)

	self.Client.Join:Connect(function(player: Player, params: any)
		local queueType = if type(params) == "table" then params.queueType else nil
		if type(queueType) ~= "string" then
			return
		end

		local meta = QueueMeta[queueType]
		local party = PartyService:getPartyForPlayer(player)
		
		if not meta or not party or party:getPlayerRole(player) ~= PartyRole.LEADER then
			return
		end
		if #party:getPlayers() > meta.queueSize.max then
			return
		end

		QueueService.joinQueue(party, queueType)
	end)

	self.Client.Leave:Connect(function(player: Player)
		local party = PartyService:getPartyForPlayer(player)
		if party and party:getPlayerRole(player) == PartyRole.LEADER then
			QueueService.leaveQueue(party)
		end
	end)

	Knit.StartFinished(self)
end

function QueueService:KnitInit()
	PartyService = Knit.GetService("PartyService")
	PlayFabService = Knit.GetService("PlayFabService")
	MatchmakingService = Knit.GetService("MatchmakingService")

	Knit.InitFinished(self)
end

return QueueService