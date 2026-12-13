--!strict
local RunService = game:GetService('RunService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')

local Knit = require(ReplicatedStorage.Packages.Knit)

local SIDE: string = if RunService:IsClient() then 'Client' else 'Server'
local START: number = os.clock()

Knit.Modules = script.Parent:WaitForChild('Modules')
Knit.Components = script.Parent:FindFirstChild('Components')
Knit.Shared = ReplicatedStorage.Shared
Knit.Packages = ReplicatedStorage.Packages

local initCount, startCount = 0, 0

function Knit.InitFinished(module: { Name: string })
	initCount += 1
	print(string.format('[%s][%.1fms]: Initializing...', module.Name, (os.clock() - START) * 1000))
end

function Knit.StartFinished(module: { Name: string })
	startCount += 1
	local ms: number = (os.clock() - START) * 1000

	print(string.format('[%s][%.1fms]: Initialized!', module.Name, ms))

	if initCount > 0 and startCount == initCount then
		print(string.format('[%.1fms]: %s fully initialized!', ms, SIDE))
	end
end

Knit.AddControllers(script.Parent:WaitForChild('Controllers') :: Folder)

Knit.Start():catch(function(err)
	warn(string.format('[%s] Startup error:', SIDE), err)
end)