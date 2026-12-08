---@class StateSitting : State
StateSitting = setmetatable({}, { __index = State })
StateSitting.__index = StateSitting

function StateSitting:enter()
    local player = self.character.animation_player
    player:play(player.animation.SITTING_IDLE)
end

return StateSitting
