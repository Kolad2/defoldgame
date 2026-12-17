local Observer = require("scripts.tools.observer")
local Area = require("scripts.area.area")
local GORegistry = require("scripts.tools.goregestry.goregistry")
local TransitionPoint = require("scripts.world.location.door.trainsition_point")

---@class Door
---@field id hash Door game object id.
---@field name string Name from the goname component.
---@field area Area
---@field transition_point TransitionPoint
---@field clicked Observer
---@field request_trainsition Observer
local Door = {}
Door.__index = Door


---@param id hash Door game object id.
---@return Door
function Door:create(id)
    ---@type Door
    local obj = setmetatable({}, self)
    obj.id = id
    -- TODO: Продумать выбор имени, если объект привязан к кости: использовать имя объекта или точки крепления.
    obj.name = go.get_name(id)
    obj.transition_point = TransitionPoint:create(msg.url(nil, id, "transition"))
    obj.area = Area:create(GORegistry:get(id, "doorway_area"))
    obj.area.parent = obj
    obj.clicked = Observer:create()
    obj.request_trainsition = Observer:create()
    return obj
end

return Door
