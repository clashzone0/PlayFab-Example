--!strict
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local OTAM = require(Knit.Shared.OTAM)
local QueueState = require(Knit.Shared.Enums.QueueState)

local PartyController
local QueueController

local currentArea: string? = nil

local JoinController = Knit.CreateController({
	Name = "JoinController",
})

function JoinController:_leaveIfOutside()
	local state = PartyController.State
	local queueData = state.queueData
	
	if state.queueState == QueueState.IN_QUEUE and queueData and PartyController.isLeader() and currentArea ~= queueData.queueType then
		QueueController.leaveQueue()
	end
end

function JoinController:_configureArea(detector: Instance)
	if not detector:IsA("BasePart") then
		return
	end

	local queueType = detector.Name
	local area = OTAM.new(queueType, detector)

	area.OnEnter:Connect(function()
		currentArea = queueType
		
		if PartyController.State.queueState == QueueState.NONE then
			QueueController.joinQueue(queueType)
		end
	end)

	area.OnLeave:Connect(function()
		if currentArea == queueType then
			currentArea = nil
		end
		self:_leaveIfOutside()
	end)
end

function JoinController:KnitStart()
	local queues = Workspace:WaitForChild("Queues")

	queues.ChildAdded:Connect(function(child)
		self:_configureArea(child)
	end)

	-- StreamingEnabled can remove the part and add it back later
	queues.ChildRemoved:Connect(function(child)
		OTAM:RemoveArea(child.Name)
		if currentArea == child.Name then
			currentArea = nil
		end
	end)

	for _, child in queues:GetChildren() do
		self:_configureArea(child)
	end

	-- The leader may have left the area while the state was still JOINING_QUEUE
	PartyController.Changed:Connect(function()
		self:_leaveIfOutside()
	end)

	Knit.StartFinished(self)
end

function JoinController:KnitInit()
	PartyController = Knit.GetController("PartyController")
	QueueController = Knit.GetController("QueueController")
	
	Knit.InitFinished(self)
end

return JoinController