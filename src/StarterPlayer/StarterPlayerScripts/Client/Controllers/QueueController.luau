--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local QueueState = require(Knit.Shared.Enums.QueueState)

local QueueService
local PartyController
local SoundController

local SOUND_BY_STATE = {
	[QueueState.JOINING_QUEUE] = "QueueJoin",
	[QueueState.MATCH_FOUND] = "Matched",
	[QueueState.NONE] = "QueueLeave",
}

local QueueController = Knit.CreateController({
	Name = "QueueController",
})

function QueueController.joinQueue(queueType: string)
	if PartyController.isLeader() then
		QueueService.Join:Fire({ queueType = queueType })
	end
end

function QueueController.leaveQueue()
	QueueService.Leave:Fire()
end

function QueueController:KnitStart()
	PartyController.Changed:Connect(function(state, oldState)
		if state.queueState == oldState.queueState then
			return
		end
		
		local soundName = SOUND_BY_STATE[state.queueState]
		if soundName then
			SoundController:Play(soundName)
		end
	end)

	Knit.StartFinished(self)
end

function QueueController:KnitInit()
	PartyController = Knit.GetController("PartyController")
	SoundController = Knit.GetController("SoundController")
	QueueService = Knit.GetService("QueueService")

	Knit.InitFinished(self)
end

return QueueController