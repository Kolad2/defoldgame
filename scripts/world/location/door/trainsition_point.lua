---
--- Created by Koladik
--- DateTime: 17.12.2026 4:28
---

---@class TransitionPoint
---@field collection string Target .collection path.
---@field object_id string Game object path within the target collection.
local TransitionPoint = {}
TransitionPoint.__index = TransitionPoint

---@param reference url GOReference component on the source door.
---@return TransitionPoint
function TransitionPoint:create(reference)
    -- Keep the destination available after the source door is unloaded.
    ---@type TransitionPoint
    local obj = setmetatable({}, self)
    obj.collection = go.get(reference, "collection")
    obj.object_id = go.get(reference, "object_id")
    return obj
end

---@return boolean
function TransitionPoint:is_configured()
    return self.collection ~= "" and self.object_id ~= ""
end

return TransitionPoint
