local ObjectTracker = {}

local BaseObjectTracker = {}
BaseObjectTracker.__index = BaseObjectTracker

function BaseObjectTracker.new(object: Instance, size: Vector3?): ObjectTracker
	local self = setmetatable({
		Object = object,
		Size = size,
	}, BaseObjectTracker)

	return self
end

function BaseObjectTracker:GetFCP(): Vector3
	local cframe: CFrame = self.Object.CFrame
	local size: Vector3 = self.Size

	if size then
		return cframe.Position + cframe.LookVector * size.Z / 2
	else
		return cframe.Position
	end
end

local Constructors = {}
function Constructors.Create(object: Instance, size: Vector3?): ObjectTracker
	return BaseObjectTracker.new(object, size)
end

function Constructors:CreateFromModel(model: Model): ObjectTracker
	local primaryPart: BasePart? = model.PrimaryPart
	if not primaryPart then
		model:GetPropertyChangedSignal('PrimaryPart'):Wait()

		primaryPart = model.PrimaryPart
	end

	return self.Create(primaryPart, primaryPart.Size)
end

function Constructors:CreateFromTool(tool: Tool): ObjectTracker
	local handle: Instance = tool:FindFirstChild('Handle')

	return self.Create(handle, handle.Size)
end

local function hasProp(object: Instance, propertie: string, propertietype: string): boolean
	local suc, res = pcall(function()
		return typeof(object[propertie]) == propertietype
	end)

	return suc and res
end

local function hasSize(object: Instance): boolean
	return hasProp(object, 'Size', 'Vector3')
end

local function hasCFrame(object: Instance): boolean
	return hasProp(object, 'CFrame', 'CFrame')
end

local function hasPosition(object: Instance): boolean
	return hasProp(object, 'Position', 'Vector3')
end

function ObjectTracker.new(object: Model | BasePart | Tool, size: Vector3?): ObjectTracker
	assert(
		(object and typeof(object) == 'Instance') and not size or typeof(size) == 'Vector3',
		'Wrong arguments giving to ObjectTracker Constructor'
	)

	if object:IsA('Model') then
		return Constructors:CreateFromModel(object)
	elseif object:IsA('Tool') and object:FindFirstChild('Handle') then
		return Constructors:CreateFromTool(object)
	elseif hasCFrame(object) then
		if hasSize(object) then
			return Constructors.Create(object, object.Size)
		elseif size then
			return Constructors.Create(object, size)
		else
			return Constructors.Create(object)
		end
	elseif hasPosition(object) then
		return Constructors.Create(object, nil)
	else
		error('That type of instance is not supported')
	end
end

type ObjectTracker = typeof(BaseObjectTracker.new(Instance.new('Part'), Vector3.new()))

return ObjectTracker
