local Location = require("scripts.world.location.location")
local GLBHierarchy = require("scripts.tools.glb_hierarchy")
local GORegistry = require("scripts.tools.goregestry.goregistry")
local MovementController = require("scripts.character.movement_controller")

---@class World
---@field id hash
---@field location Location
---@field location_ids table<hash, hash>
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

function World:load_location()
    local id = self.id
    collectionfactory.set_prototype(self.factory_url,
        "/objects/locations/location_building_1/location.collectionc")
    local ids = collectionfactory.create(self.factory_url,
        go.get_world_position(id), go.get_world_rotation(id), nil, go.get_world_scale(id))
    local location_id = ids[hash("/location")]
    local scene_data, scene_error = sys.load_resource("/assets/locations/bar/bar.hierarchy.json")
    assert(scene_data, scene_error)
    local hierarchy = GLBHierarchy:from_json(scene_data)
    local location = Location:create(location_id, hierarchy)
    return location
end

function World:unload_location()
    go.delete(self.location.id, true)
    self.location = nil
end

---@param id hash
---@return World
function World:create(id)
    ---@type World
    local obj = setmetatable({}, self)
    obj.id = id
    obj.factory_url = msg.url(nil, id, "collectionfactory")
    obj.location = obj:load_location()
    go.set_parent(obj.location.id, obj.id, true)
    GORegistry:register(id, "location", obj.location.id)
    return obj
end

return World
