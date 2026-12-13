local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local QueueMeta = require(Knit.Shared.Enums.QueueMeta)
local QueueState = require(Knit.Shared.Enums.QueueState)
local OfflinePlayerUtil = require(Knit.Shared.OfflinePlayerUtil)
local PartyRole = require(Knit.Shared.Enums.PartyRole)
local TableUtil = require(Knit.Util.TableUtil)

local PartyService = Knit.GetService("PartyService")

local Party = {}
Party.__index = Party

Party.MAX_SIZE = 16

function Party.new(leader)
	local self = setmetatable({
		leader = leader,
		invitedPlayerUserIds = {},
		queueState = QueueState.NONE,
		members = {}
	}, Party)
	return self
end

function Party.getLeader(self)
	return self.leader
end

function Party.getMembers(self)
	return self.members
end

function Party.getPlayers(self)
	local players = { self:getLeader() }
	local members = self:getMembers()

	table.move(members, 1, #members, #players + 1, players)
	return players
end

function Party.getPlayerRole(self, plr)
	if self.leader == plr then
		return PartyRole.LEADER
	end
	if table.find(self.members, plr) ~= nil then
		return PartyRole.MEMBER
	end
	return PartyRole.NONE
end

function Party.invitePlayer(self, plr, player)
	if self.invitedPlayerUserIds[plr.UserId] == nil then
		self.invitedPlayerUserIds[plr.UserId] = true

		PartyService.Client.Invite:Fire(plr, {
			invite = {
				fromPlayer = player, 
				time = os.time()
			}
		})
	end
end

function Party.isInvited(self, plr)
	return self.invitedPlayerUserIds[plr.UserId] ~= nil
end

function Party.addPlayer(self, plr)
	if table.find(self.members, plr) == nil then
		table.insert(self.members, plr)
	end
end

function Party.removePlayer(self, plr)
	table.remove(self.members, table.find(self.members, plr) or 0)
end

function Party.cancelInvite(self, plr)
	self.invitedPlayerUserIds[plr] = nil
end

function Party.getDto(self)
	local party = {
		leader = OfflinePlayerUtil.getOfflinePlayer(self.leader)
	}

	local members = self.members

	local function create(user)
		return OfflinePlayerUtil.getOfflinePlayer(user)
	end

	local filter = table.create(#members)
	for k, v in ipairs(members) do
		filter[k] = create(v)
	end

	local queueData = nil
	if self.queueData then
		local data = {}
		for k, v in pairs(self.queueData) do
			data[k] = v
		end
		data.ticketId = ""
		queueData = data
	end

	party.queueData =  queueData
	party.members = filter
	party.queueState = self.queueState
	party.outgoingInviteUserIds = TableUtil.Keys(self.invitedPlayerUserIds)
	return party
end

function Party.sendPartyInfoEvent(self)
	local partyInfo = {
		party = self:getDto()
	}

	for _, plr in ipairs(self:getPlayers()) do
		PartyService.Client.Info:Fire(plr, partyInfo)
	end
end

function Party.getQueueData(self)
	return self.queueData
end

function Party.setQueueData(self, queueData)
	self.queueData = queueData
end

function Party.getQueueState(self)
	return self.queueState
end

function Party.setQueueState(self, queueState)
	self.queueState = queueState
end

function Party.getSkillRating(self, queueType)
	local queueMeta = QueueMeta[queueType]
	if not queueMeta.skillResolver then
		return 0
	end
	--TODO skills queue rule / check on play fab dashboard
	return queueMeta.skillResolver(self:getPlayers())
end

return Party