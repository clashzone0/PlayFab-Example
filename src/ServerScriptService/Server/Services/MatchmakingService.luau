--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Knit = require(ReplicatedStorage.Packages.Knit)

local LuaUtil = require(Knit.Shared.LuaUtil)
local MatchState = require(Knit.Shared.Enums.MatchState)
local PlayFabMultiplayer = require(Knit.Modules.PlayFab.PlayFabMultiplayer)
local QueueState = require(Knit.Shared.Enums.QueueState)
local Timer = require(Knit.Packages.Timer)

-- PlayFab allows 10 GetMatchmakingTicket calls per minute
local POLL_INTERVAL_SECONDS = 6
local TICKET_TIMEOUT_SECONDS = 120

local PlayFabService: any

local MatchmakingService = Knit.CreateService({
	Name = "MatchmakingService",
	matchFoundObservers = {},
	ticketCanceledObservers = {},
	partyProducer = function(): { any }
		return {}
	end,
})

local function createPlayerPayload(session: any, skill: number)
	return {
		Entity = session.Entity,
		Attributes = { DataObject = { skill = skill } },
	}
end

local function notify(observers: { (...any) -> () }, ...: any)
	for _, observer in observers do
		task.spawn(observer, ...)
	end
end

function MatchmakingService.registerMatchFoundObserver(observer: (any, string) -> ())
	table.insert(MatchmakingService.matchFoundObservers, observer)
end

function MatchmakingService.registerTicketCanceledObserver(observer: (any, string) -> ())
	table.insert(MatchmakingService.ticketCanceledObservers, observer)
end

function MatchmakingService.registerPartyProducer(producer: () -> { any })
	MatchmakingService.partyProducer = producer
end

function MatchmakingService:bulkCancelMatchmakingTickets(sessions: { any }, queueType: string)
	for _, session in sessions do
		local ok, err = pcall(function()
			PlayFabMultiplayer:CancelAllMatchmakingTicketsForPlayer(session.EntityToken, {
				QueueName = queueType,
			}):expect()
		end)
		
		if not ok then
			warn("[MatchmakingService] Failed to cancel tickets:", err)
		end
	end
end

function MatchmakingService:cancelTicket(session: any, ticketId: string, queueType: string)
	local ok, err = pcall(function()
		PlayFabMultiplayer:CancelMatchmakingTicket(session.EntityToken, {
			TicketId = ticketId,
			QueueName = queueType,
		}):expect()
	end)
	if not ok then
		warn("[MatchmakingService] Failed to cancel ticket:", err)
	end
end

MatchmakingService.createMatchmakingTicketForParty = LuaUtil.async(function(party: any, queueType: string)
	local leaderSession = PlayFabService.getPlayerSession(party:getLeader()):expect()
	assert(leaderSession, "Leader has no session")

	local members = table.clone(party:getMembers())
	local sessions = PlayFabService:bulkGetPlayerSessions(members)
	assert(#sessions == #members, "Missing member session")

	local skill = party:getSkillRating(queueType)
	local entities = {}
	for _, session in sessions do
		table.insert(entities, session.Entity)
	end

	local ticket = PlayFabMultiplayer:CreateMatchmakingTicket(leaderSession.EntityToken, {
		Creator = createPlayerPayload(leaderSession, skill),
		GiveUpAfterSeconds = TICKET_TIMEOUT_SECONDS,
		QueueName = queueType,
		MembersToMatchWith = entities,
	}):expect()

	local joins = {}
	for _, session in sessions do
		table.insert(joins, PlayFabMultiplayer:JoinMatchmakingTicket(session.EntityToken, {
			TicketId = ticket.TicketId,
			QueueName = queueType,
			Member = createPlayerPayload(session, skill),
		}))
	end

	for _, join in joins do
		local ok, err = pcall(function()
			join:expect()
		end)
		if not ok then
			MatchmakingService:cancelTicket(leaderSession, ticket.TicketId, queueType)
			error(err)
		end
	end

	return ticket
end)

MatchmakingService.pollQueueStatusForParty = LuaUtil.async(function(party: any)
	local queueData = party:getQueueData()
	if not queueData then
		return
	end

	local session = PlayFabService.getPlayerSession(party:getLeader()):expect()
	if not session then
		return
	end

	local ticket = PlayFabMultiplayer:GetMatchmakingTicket(session.EntityToken, {
		TicketId = queueData.ticketId,
		QueueName = queueData.queueType,
		EscapeObject = true,
	}):expect()

	if party:getQueueData() ~= queueData or party:getQueueState() ~= QueueState.IN_QUEUE then
		return
	end

	if ticket.Status == MatchState.MATCHED then
		notify(MatchmakingService.matchFoundObservers, party, ticket.MatchId)
	elseif ticket.Status == MatchState.CANCELED then
		notify(MatchmakingService.ticketCanceledObservers, party, ticket.CancellationReason)
	end
end)

local function pollParties()
	local now = os.clock()
	
	for _, party in MatchmakingService.partyProducer() do
		local queueData = party:getQueueData()
		if party:getQueueState() == QueueState.IN_QUEUE and queueData then
			if now - queueData.lastPollTime >= POLL_INTERVAL_SECONDS then
				queueData.lastPollTime = now
				task.spawn(MatchmakingService.pollQueueStatusForParty, party)
			end
		end
	end
end

function MatchmakingService:KnitStart()
	Timer.Simple(1, pollParties, true, RunService.Heartbeat, os.clock)

	Knit.StartFinished(self)
end

function MatchmakingService:KnitInit()
	PlayFabService = Knit.GetService("PlayFabService")

	Knit.InitFinished(self)
end

return MatchmakingService