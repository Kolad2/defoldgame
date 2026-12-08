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
Chair.SITTING_ORIGIN = vmath.vector4(0, 0, -0.047717974, 1)

---@return vector3 position World position of the sitting character's GO.
---@return quaternion rotation
function Chair:get_sitting_transform()
    go.update_world_transform(self.id)
    local position = go.get_world_transform(self.id) * self.SITTING_ORIGIN
    return vmath.vector3(position.x, position.y, position.z), go.get_world_rotation(self.id)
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
