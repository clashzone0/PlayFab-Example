-- names comes from the fact im storing 7 vectors
local Area = {}
Area.__index = Area

local Constructors = {}
function Constructors.Create(corners, vectors)
	return setmetatable({
		P1 = corners[1],
		P2 = corners[2],
		P3 = corners[3],
		P4 = corners[4],
		u = vectors[1],
		v = vectors[2],
		w = vectors[3],
	}, Area)
end

function Constructors:CF_Size(cframe: CFrame, size: Vector3)
	local xSize, ySize, zSize = size.X, size.Y, size.Z

	local pos1: Vector3 = (cframe * CFrame.new(xSize / -2, ySize / -2, zSize / -2)).Position
	local pos2: Vector3 = (cframe * CFrame.new(xSize / 2, ySize / -2, zSize / -2)).Position
	local pos3: Vector3 = (cframe * CFrame.new(xSize / -2, ySize / 2, zSize / -2)).Position
	local pos4: Vector3 = (cframe * CFrame.new(xSize / -2, ySize / -2, zSize / 2)).Position

	local u: Vector3 = pos2 - pos1
	local v: Vector3 = pos3 - pos1
	local w: Vector3 = pos4 - pos1

	return self.Create({ pos1, pos2, pos3, pos4 }, { u, v, w })
end

function Constructors:Part(part: BasePart): any
	return self:CF_Size(part.CFrame, part.Size)
end

function Area.new(...)
	local args: { any } = table.pack(...)
	local n: number = args.n
	local argType: string = typeof(args[1])

	if n == 1 and argType == 'Instance' then
		return Constructors:Part(...)
	elseif n == 2 and argType == 'CFrame' and typeof(args[2]) == 'Vector3' then
		return Constructors:CF_Size(...)
	elseif n == 2 and argType == 'table' and #args[1] == 4 and typeof(args[2]) == 'table' and #args[2] == 3 then
		return Constructors:Default(...)
	else
		error('Incorrect given parameters')
	end
end

-- credit for the idea of checking an area https://math.stackexchange.com/questions/1472049/check-if-a-point-is-inside-a-rectangular-shaped-area-3d
function Area:IsInArea(position: Vector3): boolean
	local u: Vector3 = self.u
	local v: Vector3 = self.v
	local w: Vector3 = self.w

	local ux: Vector3 = u:Dot(position)
	local vx: Vector3 = v:Dot(position)
	local wx: Vector3 = w:Dot(position)

	local p1: Vector3 = self.P1
	local p2: Vector3 = self.P2
	local p3: Vector3 = self.P3
	local p4: Vector3 = self.P4

	local constraint1: boolean = u:Dot(p1) <= ux and ux <= u:Dot(p2)
	local constraint2: boolean = v:Dot(p1) <= vx and vx <= v:Dot(p3)
	local constraint3: boolean = w:Dot(p1) <= wx and wx <= w:Dot(p4)

	return constraint1 and constraint2 and constraint3
end

function Area:GetCF_Size(): (CFrame, Vector3)
	local cfSize: CFrame? = self._cfSize

	if cfSize then
		return cfSize, self._magnitudeVector
	end

	-- Guardar essa informação, para não ter que ficar calculando a todo momento.
	local u: Vector3 = self.u
	local v: Vector3 = self.v
	local w: Vector3 = self.w

	local p1: Vector3 = self.P1

	self._cfSize = CFrame.fromMatrix(p1 + u / 2 + v / 2 + w / 2, u, v, w)
	self._magnitudeVector = Vector3.new(u.Magnitude, v.Magnitude, w.Magnitude)

	return self._cfSize, self._magnitudeVector
end

return Area
