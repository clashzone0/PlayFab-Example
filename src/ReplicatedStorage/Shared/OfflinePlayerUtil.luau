--!strict
export type OfflinePlayer = {
	name: string,
	userId: number,
	displayName: string,
}

local OfflinePlayerUtil = {}

function OfflinePlayerUtil.getOfflinePlayer(player: Player): OfflinePlayer
	return {
		name = player.Name,
		userId = player.UserId,
		displayName = player.DisplayName,
	}
end

return table.freeze(OfflinePlayerUtil)