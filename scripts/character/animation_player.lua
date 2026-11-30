---
--- Created by Koladik
--- DateTime: 19.11.2026 18:53
---

local WALK = "Mixamo | Catwalk Walk Forward"

---@class AnimationPlayer
---@field private model_url url
---@field private moving boolean
local AnimationPlayer = {}
AnimationPlayer.__index = AnimationPlayer

---@param moving boolean
function AnimationPlayer:set_walking(moving)
    if self.moving == moving then return end
    self.moving = moving
    shared_character.set_playback_rate(self.model_url, moving and 1 or 0)
    if not moving then shared_character.set_cursor(self.model_url, 0) end
end

---@param id hash
---@return AnimationPlayer
function AnimationPlayer:create(id)
    local obj = setmetatable({}, self)
    obj.model_url = msg.url(nil, id, "model")
    obj.moving = false
    shared_character.play(obj.model_url, WALK, 0, 0)
    return obj
end

return AnimationPlayer
