local Observer = require("scripts.tools.observer")
local DoorArea = require("scripts.world.location.door_area")
local GORegistry = require("scripts.tools.goregestry.goregistry")

---@class Door
---@field id hash Door game object id.
---@field area DoorArea
---@field clicked Observer
local Door = {}
Door.__index = Door


---@param id hash Door game object id.
---@return Door
function Door:create(id)
    ---@type Door
    local obj = setmetatable({}, self)
    obj.id = id
    obj.area = DoorArea:create(GORegistry:get(id, "doorway_area"), obj)
    obj.clicked = Observer:create()
    return obj
end

return Door
