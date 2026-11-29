local Area = require("scripts.area.area")
local GORegistry = require("scripts.tools.goregestry.goregistry")

---@class Ground
---@field id hash
---@field area Area
local Ground = {}
Ground.__index = Ground

---@param id hash
---@return Ground
function Ground:create(id)
    ---@type Ground
    local obj = setmetatable({}, self)
    obj.id = id
    obj.area = Area:create(GORegistry:get(id, "walkable_area"))
    obj.area.parent = obj
    return obj
end

return Ground
