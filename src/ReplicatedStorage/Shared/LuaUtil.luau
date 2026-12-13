--!strict
--!optimize 2
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage.Packages.Knit)
local Promise = require(Knit.Packages.Promise)

local PromiseStatus = Promise.Status
local pcall = pcall
local xpcall = xpcall
local select = select
local table_unpack = table.unpack
local table_pack = table.pack
local debug_traceback = debug.traceback
local task_spawn = task.spawn
local getmetatable = getmetatable
local type = type
local error = error

local LuaUtil = {
	TRY_RETURN = 1,
	TRY_BREAK = 2,
	TRY_CONTINUE = 3,
}

function LuaUtil.async(callback: (...any) -> ...any)
	return function(...: any)
		local argCount = select("#", ...)
		if argCount == 0 then
			return Promise.new(function(resolve, reject)
				task_spawn(function()
					local ok, result = pcall(callback)
					if ok then
						resolve(result)
					else
						reject(result)
					end
				end)
			end)
		end

		local args = table_pack(...)
		return Promise.new(function(resolve, reject)
			task_spawn(function()
				local ok, result = pcall(callback, table_unpack(args, 1, argCount))
				if ok then
					resolve(result)
				else
					reject(result)
				end
			end)
		end)
	end
end

function LuaUtil.await(promise: any): any
	if not Promise.is(promise) then
		return promise
	end

	local status, response = promise:awaitStatus()
	if status == PromiseStatus.Resolved then
		return response
	elseif status == PromiseStatus.Rejected then
		error(response, 2)
	end

	error("The awaited Promise was cancelled", 2)
end

function LuaUtil.try(
	action: () -> (any, any),
	handlerError: ((err: any, trace: string) -> (any, any))?,
	handlerEnd: (() -> (any, any))?
): (any, any)
	local capturedError: any = nil
	local capturedTrace: string? = nil

	local success, result, detailsError = xpcall(action, function(msg)
		capturedError = msg
		if handlerError then
			capturedTrace = debug_traceback(nil, 2)
		end
	end)

	if not success and handlerError then
		local newResult, newDetails = handlerError(capturedError, capturedTrace :: string)
		if newResult ~= nil then
			result = newResult
			detailsError = newDetails
		end
	end

	if handlerEnd then
		local newResult, newDetails = handlerEnd()
		if newResult ~= nil then
			result = newResult
			detailsError = newDetails
		end
	end

	return result, detailsError
end

function LuaUtil.instanceof(body: any, classObj: any): boolean
	if type(classObj) == "table" and type(classObj.instanceof) == "function" then
		return classObj.instanceof(body)
	end

	if type(body) == "table" then
		local current = getmetatable(body)
		while current ~= nil do
			if current == classObj then
				return true
			end
			local meta = getmetatable(current)
			current = if meta then meta.__index else nil
		end
	end

	return false
end

return LuaUtil