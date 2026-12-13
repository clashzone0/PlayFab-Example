--!strict
export type QueueState = "NONE" | "JOINING_QUEUE" | "IN_QUEUE" | "MATCH_FOUND"

return table.freeze({
	NONE = "NONE" :: "NONE",
	JOINING_QUEUE = "JOINING_QUEUE" :: "JOINING_QUEUE",
	IN_QUEUE = "IN_QUEUE" :: "IN_QUEUE",
	MATCH_FOUND = "MATCH_FOUND" :: "MATCH_FOUND",
})