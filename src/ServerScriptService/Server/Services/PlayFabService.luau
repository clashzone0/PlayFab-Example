--!strict
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage.Packages.Knit)

local Promise = require(Knit.Packages.Promise)
local RbxObservers = require(Knit.Shared.RbxObservers)
local PlayFab = require(Knit.Modules.PlayFab)
local LuaUtil = require(Knit.Shared.LuaUtil)

local PlayFabClient = PlayFab.PlayFabClient

local MAX_LOGIN_ATTEMPTS = 6
local MAX_RETRY_DELAY_SECONDS = 10
local SESSION_TIMEOUT_SECONDS = 30
local SESSION_CHECK_INTERVAL = 0.2

local PlayFabService = Knit.CreateService({
	Name = "PlayFabService",
	Client = {},
})

local function extractSession(loginResult: any, player: Player)
	local tokenBlock = loginResult.EntityToken
	assert(tokenBlock and tokenBlock.Entity, "Missing Entity")
	assert(tokenBlock.EntityToken, "Missing EntityToken")
	assert(loginResult.SessionTicket, "Missing SessionTicket")
	assert(loginResult.PlayFabId, "Missing PlayFabId")

	return {
		Player = player,
		Entity = tokenBlock.Entity,
		EntityToken = tokenBlock.EntityToken,
		SessionTicket = loginResult.SessionTicket,
		PlayFabId = loginResult.PlayFabId,
	}
end

local function getRetryDelay(err: any): number
	if type(err) == "table" and type(err.Body) == "string" then
		local ok, body = pcall(HttpService.JSONDecode, HttpService, err.Body)
		if ok and type(body) == "table" and type(body.retryAfterSeconds) == "number" then
			return math.clamp(body.retryAfterSeconds, 1, MAX_RETRY_DELAY_SECONDS)
		end
	end
	return 1
end

local function updateDisplayName(player: Player, session: any, loginResult: any)
	local expected = tostring(player.UserId)
	local payload = loginResult.InfoResultPayload
	local profile = payload and payload.PlayerProfile
	if profile and profile.DisplayName == expected then
		return
	end

	Promise.retry(function()
		return PlayFabClient:UpdateUserTitleDisplayName(session.SessionTicket, {
			DisplayName = expected,
		})
	end, 3):catch(function(err)
		warn(`[PlayFabService] Failed to update DisplayName for {player.Name}:`, err)
	end)
end

function PlayFabService:bulkGetPlayerSessions(players: { Player })
	local sessions = {}
	for _, player in players do
		local session = self.playerSessions[player]
		if session then
			table.insert(sessions, session)
		end
	end
	return sessions
end

PlayFabService.getPlayerSession = LuaUtil.async(function(player: Player)
	local deadline = os.clock() + SESSION_TIMEOUT_SECONDS
	while not PlayFabService.playerSessions[player] and player.Parent == Players and os.clock() < deadline do
		task.wait(SESSION_CHECK_INTERVAL)
	end
	return PlayFabService.playerSessions[player]
end)

function PlayFabService:login(player: Player)
	for attempt = 1, MAX_LOGIN_ATTEMPTS do
		local ok, result = PlayFabClient:LoginWithCustomID({
			CreateAccount = true,
			CustomId = tostring(player.UserId),
			CustomTags = { version = tostring(game.PlaceVersion) },
			InfoRequestParameters = { GetPlayerProfile = true },
		}):await()

		if player.Parent ~= Players then
			return
		end

		if ok then
			local valid, session = pcall(extractSession, result, player)
			if valid then
				self.playerSessions[player] = session
				updateDisplayName(player, session, result)
				return
			end
			result = session
		end

		warn(`[PlayFabService] Login attempt {attempt} failed for {player.Name}:`, result)

		if attempt < MAX_LOGIN_ATTEMPTS then
			task.wait(getRetryDelay(result))
			if player.Parent ~= Players then
				return
			end
		end
	end

	player:Kick("Could not connect to matchmaking. Please rejoin.")
end

function PlayFabService:KnitStart()
	RbxObservers.observePlayer(function(player: Player): (() -> ())?
		task.spawn(self.login, self, player)

		return function()
			self.playerSessions[player] = nil
		end
	end)

	Knit.StartFinished(self)
end

function PlayFabService:KnitInit()
	self.playerSessions = {} :: { [Player]: any }

	Knit.InitFinished(self)
end

return PlayFabService