---
--- Created by Koladik
--- DateTime: 12.12.2026 2:55
---

---@class TransitionRegistry
---@field transitions table<string, string[]>
local TransitionRegistry = {}
TransitionRegistry.__index = TransitionRegistry

---@return TransitionRegistry
function TransitionRegistry:create()
    local data, err = sys.load_resource("/objects/transitions.json")
    assert(data, err)

    ---@type TransitionRegistry
    local obj = setmetatable({}, self)
    obj.transitions = json.decode(data)
    return obj
end

return TransitionRegistry
