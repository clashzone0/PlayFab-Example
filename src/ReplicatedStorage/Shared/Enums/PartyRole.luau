--!strict
export type PartyRole = "LEADER" | "MEMBER" | "NONE"

return table.freeze({
	LEADER = "LEADER" :: "LEADER",
	MEMBER = "MEMBER" :: "MEMBER",
	NONE = "NONE" :: "NONE",
})