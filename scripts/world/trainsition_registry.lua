---
--- Created by Koladik
--- DateTime: 12.12.2026 2:55
---

---@class TransitionRegistry
local TransitionRegistry = {}
TransitionRegistry.__index = TransitionRegistry

---@return TransitionRegistry
function TransitionRegistry:create()
    ---@type TransitionRegistry
    local obj = setmetatable({}, self)
    -- obj.trainsitions = []
    return obj
end

return TransitionRegistry
