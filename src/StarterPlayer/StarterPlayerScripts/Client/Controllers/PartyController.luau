--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")

local Knit = require(ReplicatedStorage.Packages.Knit)

local Signal = require(Knit.Util.Signal)
local QueueState = require(Knit.Shared.Enums.QueueState)
local PartyRole = require(Knit.Shared.Enums.PartyRole)

local LocalPlayer = Players.LocalPlayer

export type PlayerInfo = { name: string, userId: number, displayName: string }
export type PartyState = {
	leader: PlayerInfo,
	members: { PlayerInfo },
	queueState: number,
	queueData: { queueType: string }?,
	outgoingInviteUserIds: { number },
}

local PartyService: any

local initialState: PartyState = {
	leader = { name = LocalPlayer.Name, userId = LocalPlayer.UserId, displayName = LocalPlayer.DisplayName },
	members = {},
	queueState = QueueState.NONE,
	queueData = nil,
	outgoingInviteUserIds = {},
}

local PartyController = Knit.CreateController({
	Name = "PartyController",
	State = initialState,
	IncomingInvites = {} :: { any },
	
	Changed = Signal.new(),
	InviteReceived = Signal.new(),
})

function PartyController.isLeader(): boolean
	return PartyController.State.leader.userId == LocalPlayer.UserId
end

function PartyController.getPlayers(): { PlayerInfo }
	local state = PartyController.State
	local list = table.clone(state.members)
	table.insert(list, 1, state.leader)
	return list
end

function PartyController.getRole(userId: number): number
	if PartyController.State.leader.userId == userId then
		return PartyRole.LEADER
	end
	for _, member in PartyController.State.members do
		if member.userId == userId then
			return PartyRole.MEMBER
		end
	end
	return PartyRole.NONE
end

function PartyController.invitePlayer(player: Player)
	PartyService.Invite:Fire({ player = player })
end

function PartyController.removePlayer(player: Player)
	PartyService.Remove:Fire({ player = player })
end

function PartyController.leaveParty()
	PartyService.Leave:Fire()
end

function PartyController.joinParty(userId: number): boolean
	local leader = Players:GetPlayerByUserId(userId)
	if not leader then
		return false
	end
	
	PartyService.Join:Fire({ leader = leader })
	return true
end

function PartyController:KnitStart()
	PartyService.Invite:Connect(function(data: any)
		table.insert(self.IncomingInvites, data.invite)
		self.InviteReceived:Fire(data.invite)
	end)

	PartyService.Info:Connect(function(data: any)
		local oldState = self.State
		self.State = data.party
		self.Changed:Fire(self.State, oldState)
	end)

	PartyService.Info:Fire()
	PartyService.Connect:Fire(TeleportService:GetLocalPlayerTeleportData() or {})

	Knit.StartFinished(self)
end

function PartyController:KnitInit()
	PartyService = Knit.GetService("PartyService")
	
	Knit.InitFinished(self)
end

return PartyController