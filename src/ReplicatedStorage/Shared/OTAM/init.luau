-- @Author: VerdommeMan, see https://github.com/VerdommeMan/OT-AM for more information
-- @Version: 1.0.0

local RunService = game:GetService('RunService')
local Players = game:GetService('Players')

local Shapes = {
	AreaV2 = require(script.AreaV2),
	AreaV7 = require(script.AreaV7),
}

local ObjectTracker = require(script.ObjectTracker)

local IS_CLIENT: boolean = RunService:IsClient()

type OTAM = {
	Settings: {
		Heartbeat: number,
		FolderName: string,
		FrontCenterPosition: boolean,
		AutoAddPlayersCharacter: boolean,
		TrackedObjects: any,
		Part: any,
	},
}

local OTAM = {
	Settings = {
		Heartbeat = 5,
		FolderName = 'Areas',
		FrontCenterPosition = false,
		AutoAddPlayersCharacter = true,
		TrackedObjects = {},
		Part = {
			Transparency = 0.7,
			Color = Color3.fromRGB(255, 85, 255),
			CastShadow = false,
			CanCollide = false,
			Anchored = true,
			Material = Enum.Material.Neon,
		},
	},

	_playerEvents = {},
}

local AreasFolder: Folder? = workspace:FindFirstChild(OTAM.Settings.FolderName)
if not AreasFolder then
	AreasFolder = Instance.new('Folder')
	AreasFolder.Name = OTAM.Settings.FolderName
	AreasFolder.Parent = workspace
end

local settings = OTAM.Settings

local function canUseAreaV2(cframe: CFrame): boolean
	local cX: number, cY: number, cZ: number = cframe:ToEulerAnglesYXZ()
	return math.round(math.deg(cX)) % 90 == 0 and math.round(math.deg(cY)) % 90 == 0 and math.round(math.deg(cZ)) % 90 == 0
end

local function checkIfAutoDetermineWhichArea(object: Instance | CFrame): boolean
	local objectType: string = typeof(object)

	if objectType == 'Instance' then
		return canUseAreaV2(object.CFrame)
	elseif objectType == 'CFrame' then
		return canUseAreaV2(object)
	end

	return false
end

local Area = {}
Area.__index = Area

local AREAS_CACHE: { [string]: any } = {}

function Area.new(name: string, ...)
	local args: { [number]: any, n: number } = table.pack(...)

	assert(args.n == 0 or not AREAS_CACHE[name], 'Wrong given parameters or that name already exists!')

	local lastArg: any = args[args.n]

	local self = setmetatable({
		InArea = {},
		_enter = Instance.new('BindableEvent'),
		_leave = Instance.new('BindableEvent'),
		_name = name,
	}, Area)

	self.OnEnter = self._enter.Event
	self.OnLeave = self._leave.Event

	if typeof(lastArg) == 'string' and Shapes[lastArg] then
		self.Area = Shapes[lastArg].new(table.unpack(args, 1, (args.n - 1)))
	else
		self.Area = checkIfAutoDetermineWhichArea(args[1]) and Shapes.AreaV2.new(...) or Shapes.AreaV7.new(...)
	end

	AREAS_CACHE[name] = self

	return self
end

function Area:GetObjects()
	local keys: { any } = {}

	for key in pairs(self.InArea) do
		table.insert(keys, OTAM.Settings.TrackedObjects[key])
	end

	return keys
end

function Area:UpdateVisible(bool: boolean)
	local areaPart: Instance = self._areaPart
	if not bool and areaPart then
		areaPart:Destroy()
	elseif bool and not areaPart then
		areaPart = Instance.new('Part')
		areaPart.Name = self._name

		for prop, value in pairs(OTAM.Settings.Part) do
			areaPart[prop] = value
		end

		local areaCFrame: CFrame, areaSize: Vector3 = self.Area:GetCF_Size()

		areaPart.CFrame = areaCFrame
		areaPart.Size = areaSize

		self._areaPart = areaPart

		areaPart.Parent = AreasFolder
	end
end

function Area:Destroy()
	AREAS_CACHE[self._name] = nil
	
	self._enter:Destroy()
	self._leave:Destroy()

	self:UpdateVisible(false)

	setmetatable(self, nil)
end

OTAM.new = Area.new

function OTAM:RemoveArea(identifier: string)
	local area = AREAS_CACHE[identifier]

	if area then
		area:Destroy()
	end
end

function OTAM:GetArea(identifier: string)
	return AREAS_CACHE[identifier]
end

function OTAM:AddTrackedObject(object: Instance, objectKey: string?, size: Vector3?)
	if settings.TrackedObjects[objectKey or object] then
		error('ObjectKey / object already exists as key, it must be unique')
	else
		self:SetTrackedObject(object, objectKey, size)
	end
end

function OTAM:SetTrackedObject(object: Instance, objectKey: string?, size: Vector3?)
	settings.TrackedObjects[objectKey or object] = ObjectTracker.new(object, size)
end

function OTAM:RemoveTrackedObject(objectKey: string)
	settings.TrackedObjects[objectKey] = nil
end

function OTAM:SetAutoAddCharacter(bool: boolean)
	if bool == not settings.AutoAddPlayersCharacter then
		if bool then
			self:_addPlayerCharacterEvents()
		else
			self:_removePlayerCharacterEvents()
		end

		settings.AutoAddPlayersCharacter = bool
	else
		warn('AutoAddCharacter is already in this state')
	end
end

function OTAM:GetAreas(objectKey: string)
	local areas = {}

	for _, area in pairs(AREAS_CACHE) do
		if area.TrackedObjectKeys[objectKey] then
			table.insert(areas, area)
		end
	end

	return areas
end

function OTAM:_addCharacterEvents(player: Player)
	local playerEvents = self._playerEvents

	table.insert(playerEvents, player.CharacterAdded:Connect(function(character: Instance)
		RunService.Stepped:Wait()
		OTAM:AddTrackedObject(character, player)
	end))

	table.insert(playerEvents, player.CharacterRemoving:Connect(function()
		OTAM:RemoveTrackedObject(player)
	end))

	local character: Model? = player.Character
	if character then
		OTAM:AddTrackedObject(character, player)
	end
end

function OTAM:_addPlayerCharacterEvents()
	if IS_CLIENT then
		self:_addCharacterEvents(Players.LocalPlayer)
	else
		table.insert(self._playerEvents, Players.PlayerAdded:Connect(function(player: Player)
			self:_addCharacterEvents(player)
		end))
		
		for _, player in ipairs(Players:GetPlayers()) do
			self:_addCharacterEvents(player)
		end
	end
end

function OTAM:_removePlayerCharacterEvents()
	local playerEvents = self._playerEvents

	for index, event in ipairs(playerEvents) do
		playerEvents[index] = nil
		event:Disconnect()
	end

	for _, player in ipairs(Players:GetPlayers()) do
		self:RemoveTrackedObject(player)
	end
end

local function updateCoreLoop()
	local frontCenterPosition: boolean? = settings.FrontCenterPosition
	for key, to in pairs(settings.TrackedObjects) do
		coroutine.wrap(function()
			for _, areaObject in pairs(AREAS_CACHE) do
				local contains = areaObject.Area:IsInArea(frontCenterPosition and to:GetFCP() or to.Object.Position)
				local inArea = areaObject.InArea
				local isInArea = inArea[key]

				if not isInArea and contains then
					inArea[key] = true
					areaObject._enter:Fire(key)

					break
				elseif isInArea and not contains then
					inArea[key] = nil
					areaObject._leave:Fire(key)
					
					break
				end
			end
		end)()
	end
end

OTAM:_addPlayerCharacterEvents()

local sumDt: number = 0
OTAM._runServiceConnection = RunService.Heartbeat:Connect(function(step: number)
	sumDt += step

	if sumDt >= 1 / settings.Heartbeat then
		sumDt = 0
		updateCoreLoop()
	end
end)

return OTAM
