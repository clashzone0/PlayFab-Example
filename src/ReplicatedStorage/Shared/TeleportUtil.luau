--!strict
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local TeleportService = game:GetService('TeleportService')

local Knit = require(ReplicatedStorage.Packages.Knit)
local LuaUtil = require(Knit.Shared.LuaUtil)
local Promise = require(Knit.Packages.Promise)
local QueueMeta = require(Knit.Shared.Enums.QueueMeta)

local MAX_TELEPORT_RETRIES: number = 5

export type TeleportPartyArgs = {
	teleportData: any?,
	teleportOptions: TeleportOptions?,
}

local TeleportUtil = {
	MAX_TELEPORT_RETRIES = MAX_TELEPORT_RETRIES,
}

local teleportOnce = LuaUtil.async(function(placeId: number, players: { Player }, options: TeleportOptions?)
	return TeleportService:TeleportAsync(placeId, players, options)
end)

function TeleportUtil.generateTeleportData(party: any)
	if not LuaUtil.instanceof(party, Party) then
		local fallbackLeaderId = if type(party) == 'table' and party.leader then party.leader.UserId else nil
		return {
			party = {
				leaderUserId = fallbackLeaderId,
				partySize = 1,
			},
		}
	end

	local leader = party:getLeader()
	local players = party:getPlayers()

	return {
		party = {
			leaderUserId = if leader then leader.UserId else nil,
			partySize = if type(players) == 'table' then #players else 1,
		},
	}
end

function TeleportUtil.getGamePlaceIdForQueueType(queueType: string): number
	local meta = QueueMeta[queueType]
	local placeId = if meta then meta.placeId else nil
	if type(placeId) == 'number' and placeId ~= 0 then
		return placeId
	end
	return game.PlaceId
end

TeleportUtil.teleportRetry = LuaUtil.async(function(placeId: number, players: { Player }, options: TeleportOptions?)
	if #players == 0 then
		return nil
	end

	local ok, result = pcall(function()
		return Promise.retry(function()
			return teleportOnce(placeId, players, options)
		end, TeleportUtil.MAX_TELEPORT_RETRIES):expect()
	end)

	if not ok then
		warn('[TeleportUtil] Teleport failed:', result)
		return nil
	end

	return result
end)

function TeleportUtil.teleportPartyToPlace(placeId: number, party: any, args: TeleportPartyArgs?)
	local data = if args and args.teleportData ~= nil then args.teleportData else TeleportUtil.generateTeleportData(party)
	local options = if args and args.teleportOptions ~= nil then args.teleportOptions else Instance.new('TeleportOptions')

	options:SetTeleportData(data)
	return TeleportUtil.teleportRetry(placeId, party:getPlayers(), options)
end

return table.freeze(TeleportUtil)