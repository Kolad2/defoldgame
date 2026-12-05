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
