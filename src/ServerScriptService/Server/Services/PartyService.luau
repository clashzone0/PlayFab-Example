--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local RbxObservers = require(Knit.Shared.RbxObservers)
local OfflinePlayerUtil = require(Knit.Shared.OfflinePlayerUtil)
local PartyRole = require(Knit.Shared.Enums.PartyRole)

local WAITING_EXPIRY_SECONDS = 30

local QueueService
local MatchmakingService
local Party

local PartyService = Knit.CreateService({
	Name = "PartyService",
	Client = {
		Info = Knit.CreateSignal(),
		Join = Knit.CreateSignal(),
		Leave = Knit.CreateSignal(),
		Invite = Knit.CreateSignal(),
		Remove = Knit.CreateSignal(),
		Connect = Knit.CreateSignal(),
	},
})

local function getPlayerArgument(params: any, key: string): Player?
	local value = if type(params) == "table" then params[key] else nil
	if typeof(value) == "Instance" and value:IsA("Player") then
		return value
	end
	return nil
end

function PartyService:getParties()
	return self.parties
end

function PartyService:getPartyForPlayer(player: Player)
	return self.partyByPlayer[player]
end

function PartyService:createParty(player: Player)
	local party = Party.new(player)
	table.insert(self.parties, party)
	self.partyByPlayer[player] = party
	return party
end

function PartyService:disbandParty(party: any)
	local index = table.find(self.parties, party)
	if not index then
		return
	end
	table.remove(self.parties, index)

	for _, member in table.clone(party:getMembers()) do
		self:createParty(member):sendPartyInfoEvent()
	end
end

function PartyService:removePlayerFromParty(player: Player, party: any)
	QueueService.leaveQueue(party)

	if self.partyByPlayer[player] == party then
		self.partyByPlayer[player] = nil
	end

	if party:getLeader() == player then
		self:disbandParty(party)
	else
		party:removePlayer(player)
		party:cancelInvite(player.UserId)
		party:sendPartyInfoEvent()
	end
end

function PartyService:joinParty(player: Player, targetParty: any)
	local currentParty = self:getPartyForPlayer(player)
	if currentParty == targetParty or #targetParty:getPlayers() >= Party.MAX_SIZE then
		return
	end

	if currentParty then
		self:removePlayerFromParty(player, currentParty)
	end

	QueueService.leaveQueue(targetParty)
	targetParty:addPlayer(player)
	targetParty:cancelInvite(player.UserId)
	
	self.partyByPlayer[player] = targetParty
	targetParty:sendPartyInfoEvent()
end

function PartyService:onPlayerAdded(player: Player)
	local party = self:createParty(player)
	party:sendPartyInfoEvent()

	for userId, waiting in self.waitingPlayers do
		if waiting.leaderUserId ~= player.UserId then
			continue
		end

		self.waitingPlayers[userId] = nil
		local waitingPlayer = Players:GetPlayerByUserId(userId)
		
		if waitingPlayer and os.clock() - waiting.time <= WAITING_EXPIRY_SECONDS then
			self:joinParty(waitingPlayer, party)
		end
	end
end

function PartyService:onPlayerRemoving(player: Player)
	self.waitingPlayers[player.UserId] = nil

	local party = self:getPartyForPlayer(player)
	if party then
		self:removePlayerFromParty(player, party)
	end

	for _, other in self.parties do
		if other:isInvited(player) then
			other:cancelInvite(player.UserId)
			other:sendPartyInfoEvent()
		end
	end
end

function PartyService:KnitStart()
	RbxObservers.observePlayer(function(player: Player): (() -> ())?
		self:onPlayerAdded(player)

		return function()
			self:onPlayerRemoving(player)
		end
	end)

	MatchmakingService.registerPartyProducer(function()
		return self:getParties()
	end)

	self.Client.Connect:Connect(function(player: Player, params: any)
		if player:GetAttribute("LobbyConnected") then
			return
		end
		player:SetAttribute("LobbyConnected", true)

		local data = if type(params) == "table" then params.party else nil
		local leaderUserId = if type(data) == "table" then data.leaderUserId else nil
		if type(leaderUserId) ~= "number" or leaderUserId == player.UserId then
			return
		end

		local leader = Players:GetPlayerByUserId(leaderUserId)
		local party = leader and self:getPartyForPlayer(leader)
		
		if party and party:getLeader() == leader then
			self:joinParty(player, party)
		else
			self.waitingPlayers[player.UserId] = { leaderUserId = leaderUserId, time = os.clock() }
		end
	end)

	self.Client.Invite:Connect(function(player: Player, params: any)
		local target = getPlayerArgument(params, "player")
		local party = self:getPartyForPlayer(player)
		
		if not target or not party or party:getPlayerRole(player) ~= PartyRole.LEADER then
			return
		end
		
		if table.find(party:getPlayers(), target) then
			return
		end

		party:invitePlayer(target, OfflinePlayerUtil.getOfflinePlayer(player))
		party:sendPartyInfoEvent()
	end)

	self.Client.Remove:Connect(function(player: Player, params: any)
		local target = getPlayerArgument(params, "player")
		local party = self:getPartyForPlayer(player)
		
		if not target or not party or party:getPlayerRole(player) ~= PartyRole.LEADER then
			return
		end
		
		if not table.find(party:getMembers(), target) then
			return
		end

		self:removePlayerFromParty(target, party)
		self:createParty(target):sendPartyInfoEvent()
	end)

	self.Client.Join:Connect(function(player: Player, params: any)
		local leader = getPlayerArgument(params, "leader")
		local party = leader and self:getPartyForPlayer(leader)
		
		if party and party:isInvited(player) then
			self:joinParty(player, party)
		end
	end)

	self.Client.Leave:Connect(function(player: Player)
		local party = self:getPartyForPlayer(player)
		if not party or #party:getPlayers() == 1 then
			return
		end

		self:removePlayerFromParty(player, party)
		self:createParty(player):sendPartyInfoEvent()
	end)

	self.Client.Info:Connect(function(player: Player)
		local party = self:getPartyForPlayer(player)
		if party then
			self.Client.Info:Fire(player, { party = party:getDto() })
		end
	end)

	Knit.StartFinished(self)
end

function PartyService:KnitInit()
	Party = require(Knit.Components.Party)
	QueueService = Knit.GetService("QueueService")
	MatchmakingService = Knit.GetService("MatchmakingService")

	self.parties = {} :: { any }
	self.partyByPlayer = {} :: { [Player]: any }
	self.waitingPlayers = {} :: { [number]: { leaderUserId: number, time: number } }

	Knit.InitFinished(self)
end

return PartyService