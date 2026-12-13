--!strict
local QueueType = require(script.Parent.QueueType)

export type QueueMeta = {
	placeId: number,
	queueSize: { max: number },
	skillResolver: (({ Player }) -> number)?,
}

local function createQueue(placeId: number, maxSize: number): QueueMeta
	return table.freeze({
		placeId = placeId,
		queueSize = table.freeze({ max = maxSize }),
	})
end

local queues: { [string]: QueueMeta } = {
	[QueueType.GAME_TO1] = createQueue(111360368326377, 1), -- 1v1
	[QueueType.GAME_TO2] = createQueue(95565530062202, 2), -- 2v2
	[QueueType.GAME_TO4] = createQueue(129610727629013, 4), -- 4v4
}

return table.freeze(queues)