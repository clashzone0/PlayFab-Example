--!strict
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)

local SoundController = Knit.CreateController({
	Name = "SoundController",
	Sounds = {} :: { [string]: Sound },
})

function SoundController:Play(name: string)
	local template = self.Sounds[name]
	if not template then
		warn(`[SoundController] Sound not found: {name}`)
		return
	end

	local sound = template:Clone()
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

function SoundController:KnitStart()
	Knit.StartFinished(self)
end

function SoundController:KnitInit()
	for _, instance in SoundService:GetDescendants() do
		if instance:IsA("Sound") then
			self.Sounds[instance.Name] = instance
		end
	end

	Knit.InitFinished(self)
end

return SoundController