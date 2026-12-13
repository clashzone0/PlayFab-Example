--!strict
export type QueueType = "game_to1" | "game_to2" | "game_to4"

return table.freeze({
	GAME_TO1 = "game_to1" :: "game_to1",
	GAME_TO2 = "game_to2" :: "game_to2",
	GAME_TO4 = "game_to4" :: "game_to4",
})