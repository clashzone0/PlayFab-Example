-- basically my own datatype
local Area = {}
Area.__index = Area

local Constructors = {}
function Constructors.Create(minVector3: Vector3, maxVector3: Vector3)
	return setmetatable({
		MinV = minVector3,
		MaxV = maxVector3,
	}, Area)
end

-- credit for conversion https://devforum.roblox.com/t/part-to-region3-help/251348/5
function Constructors:CF_Size(cframe: CFrame, size: Vector3)
	local sx, sy, sz = size.X, size.Y, size.Z

	local x, y, z, R00, R01, R02, R10, R11, R12, R20, R21, R22 = cframe:GetComponents()

	local wsx: number = 0.5 * (math.abs(R00) * sx + math.abs(R01) * sy + math.abs(R02) * sz)
	local wsy: number = 0.5 * (math.abs(R10) * sx + math.abs(R11) * sy + math.abs(R12) * sz)
	local wsz: number = 0.5 * (math.abs(R20) * sx + math.abs(R21) * sy + math.abs(R22) * sz)

	local minx: number = x - wsx
	local miny: number = y - wsy
	local minz: number = z - wsz

	local maxx: number = x + wsx
	local maxy: number = y + wsy
	local maxz: number = z + wsz

	local minv, maxv = Vector3.new(minx, miny, minz), Vector3.new(maxx, maxy, maxz)

	return self.Create(minv, maxv)
end

function Constructors:Part(part: BasePart)
	return self:CF_Size(part.CFrame, part.Size)
end

function Area.new(...)
	local args = table.pack(...)
	local n: number = args.n

	local firstArgType: string = typeof(args[1])

	if n == 1 and firstArgType == 'Instance' then
		return Constructors:Part(...)
	elseif n == 2 and firstArgType == 'CFrame' and typeof(args[2]) == 'Vector3' then
		return Constructors:CF_Size(...)
	elseif n == 2 and firstArgType == 'Vector3' and typeof(args[2]) == 'Vector3' then
		return Constructors.Create(...)
	else
		error('Incorrect given parameters')
	end
end

function Area:IsInArea(position: Vector3): boolean
	local posX: number, posY: number, posZ: number = position.X, position.Y, position.Z
	local min: Vector3 = self.MinV
	local max: Vector3 = self.MaxV

	return min.X <= posX and posX <= max.X and min.Y <= posY and posY <= max.Y and min.Z <= posZ and posZ <= max.Z
end

function Area:GetCF_Size(): (CFrame, Vector3)
	local region: Region3? = self._region

	if region then
		return region.CFrame, region.Size
	end

	region = Region3.new(self.MinV, self.MaxV)
	self._region = region

	return region.CFrame, region.Size
end

return Area
