---
--- Created by Koladik
--- DateTime: 05.12.2026 21:19
---

local Observer = require("scripts.tools.observer")
local Area = require("scripts.area.area")
local GORegistry = require("scripts.tools.goregestry.goregistry")

---@class Chair
---@field id hash Game object ID.
---@field area Area
---@field clicked Observer
local Chair = {}
Chair.__index = Chair

-- Floor projection of the seat node in wooden_chair.glb.
-- Sitting Idle already places the character's pelvis above the GO origin.
Chair.SITTING_TRANSFORM = vmath.matrix4_translation(vmath.vector3(0, 0, -0.047717974))
Chair.SITTING_DISTANCE = 0.5

---@return matrix4 transform World sitting transform, including the chair's scale.
function Chair:get_sitting_transform()
    go.update_world_transform(self.id)
    return go.get_world_transform(self.id) * self.SITTING_TRANSFORM
end

---@param id hash Game object ID.
---@return Chair
function Chair:create(id)
    ---@type Chair
    local obj = setmetatable({}, self)
    obj.id = id
    obj.area = Area:create(GORegistry:get(id, "interaction_area"))
    obj.area.parent = obj
    obj.clicked = Observer:create()
    return obj
end

return Chair
