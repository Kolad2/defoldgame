---
--- Created by Koladik
--- DateTime: 19.11.2026 18:53
---
---@class AnimationPlayer
---@field private model_url url
---@field private current_animation string|nil
local AnimationPlayer = {}
AnimationPlayer.__index = AnimationPlayer
AnimationPlayer.animation = {
    WALK = "Mixamo | Catwalk Walk Forward",
    STAND = "Mixamo | Catwalk Idle",
    SITTING_IDLE = "Mixamo | Sitting Idle"
}

---@param animation string
function AnimationPlayer:play(animation)
    if self.current_animation == animation then return end
    local blend_duration = self.current_animation and 0.15 or 0
    shared_character.play(self.model_url, animation, blend_duration, 1)
    self.current_animation = animation
end

---@param id hash
---@return AnimationPlayer
function AnimationPlayer:create(id)
    local obj = setmetatable({}, self)
    obj.model_url = msg.url(nil, id, "model")
    obj:play(obj.animation.STAND)
    return obj
end

return AnimationPlayer
