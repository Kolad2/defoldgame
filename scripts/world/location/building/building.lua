local Door = require("scripts.world.location.door.door")
local GORegistry = require("scripts.tools.goregestry.goregistry")

---@class Building
---@field id hash Building game object id.
---@field name string Name from the goname component.
---@field doors table<string, Door> Doors indexed by their attachment names.
local Building = {}
Building.__index = Building

---@private
---@return table<string, Door>
function Building:init_doors()
    local doors = {}
    local doors_id = GORegistry:find(self.id, "doors")
    for name, attachment_id in pairs(GORegistry:get_children(doors_id) or {}) do
        local door_id = GORegistry:find(attachment_id, "door")
        doors[name] = door_id and Door:create(door_id)
    end
    return doors
end

---@param id hash
---@return Building
function Building:create(id)
    ---@type Building
    local obj = setmetatable({}, self)
    obj.id = id
    -- TODO: Продумать выбор имени, если объект привязан к кости: использовать имя объекта или точки крепления.
    obj.name = go.get_name(id)
    obj.doors = obj:init_doors()
    return obj
end

return Building
