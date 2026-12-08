---@class StateWalking : State
StateWalking = setmetatable({}, { __index = State })
StateWalking.__index = StateWalking

function StateWalking:enter()
    local player = self.character.animation_player
    player:play(player.animation.WALK)
end

return StateWalking
