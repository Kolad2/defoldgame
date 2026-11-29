local Location = require("scripts.world.location.location")
local GLBHierarchy = require("scripts.tools.glb_hierarchy")
local GORegistry = require("scripts.tools.goregestry.goregistry")
local MovementController = require("scripts.character.movement_controller")

---@class World
---@field id hash
---@field location Location
local World = {}
World.__index = World

---@return MovementController
function World:create_movement_controller()
    return MovementController:create(self)
end

---@param from vector3 World position.
---@param to vector3 World position.
---@return vector3[] Empty if no path was found.
function World:find_path(from, to)
    return self.location:find_path(from, to)
end

---@param id hash
---@return World
function World:create(id)
    ---@type World
    local obj = setmetatable({}, self)
    obj.id = id
    local location_id = GORegistry:get(id, "location")
    local scene_data, scene_error = sys.load_resource("/assets/locations/bar/bar.hierarchy.json")
    assert(scene_data, scene_error)
    local hierarchy = GLBHierarchy:from_json(scene_data)
    obj.location = Location:create(location_id, hierarchy)
    return obj
end

return World
