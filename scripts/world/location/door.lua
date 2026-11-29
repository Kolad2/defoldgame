local Observer = require("scripts.tools.observer")
local Area = require("scripts.area.area")
local GORegistry = require("scripts.tools.goregestry.goregistry")

---@class Door
---@field id hash Door game object id.
---@field area Area
---@field clicked Observer
local Door = {}
Door.__index = Door


---@param id hash Door game object id.
---@return Door
function Door:create(id)
    ---@type Door
    local obj = setmetatable({}, self)
    obj.id = id
    obj.area = Area:create(GORegistry:get(id, "doorway_area"))
    obj.area.parent = obj
    obj.clicked = Observer:create()
    return obj
end

return Door
