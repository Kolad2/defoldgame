local State = require("scripts.character.state.state")

---@class StateStanding : State
local StateStanding = setmetatable({}, { __index = State })
StateStanding.__index = StateStanding

function StateStanding:enter()
    local player = self.character.animation_player
    player:play(player.animation.STAND)
end

return StateStanding
