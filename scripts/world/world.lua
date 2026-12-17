local Location = require("scripts.world.location.location")
local Area = require("scripts.area.area")
local Observer = require("scripts.tools.observer")
local GLBHierarchy = require("scripts.tools.glb_hierarchy")
local GORegistry = require("scripts.tools.goregestry.goregistry")
local MovementController = require("scripts.character.movement_controller")
local TransitionRegistry = require("scripts.world.trainsition_registry")

---@class World
---@field id hash
---@field location Location|nil
---@field location_loaded Observer Emits the initialized Location.
---@field transition_registry TransitionRegistry
---@field location_key string|nil
---@field private location_ids table<hash, hash>|nil Instance IDs for the current spawn only.
---@field private _on_transition_requested_callback fun(point: TransitionPoint)
local World = {}
World.__index = World

local LOCATIONS = {
    bar = {
        collection = "/objects/locations/bar/location.collectionc",
        hierarchy = "/assets/locations/bar/bar.hierarchy.json",
    },
    outdoor = {
        collection = "/objects/locations/outdoor/outdoor.collectionc",
    },
}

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

--- Resolve a GOReference only against the currently loaded location.
---@param reference url|string Component URL on an existing game object.
---@return hash|nil
function World:resolve_reference(reference)
    if not self.location_ids then return nil end
    local path = go.get(reference, "collection")
    if LOCATIONS[self.location_key].collection ~= path .. "c" then return nil end
    local id = self.location_ids[hash(go.get(reference, "object_id"))]
    if id and go.exists(id) then return id end
    return nil
end

---@param location Location
---@param visit fun(door: Door)
local function for_each_door(location, visit)
    for _, door in pairs(location.doors) do
        visit(door)
    end
    for _, object in pairs(location.objects) do
        if object.doors then
            for _, door in pairs(object.doors) do
                visit(door)
            end
        end
    end
end

---@param key string Key in LOCATIONS.
---@return Location
function World:load_location(key)
    local params = assert(LOCATIONS[key], "Unknown location: " .. tostring(key))
    local hierarchy
    if params.hierarchy then
        local scene_data, scene_error = sys.load_resource(params.hierarchy)
        assert(scene_data, scene_error)
        hierarchy = GLBHierarchy:from_json(scene_data)
    end

    self:unload_location()
    local id = self.id
    collectionfactory.set_prototype(self.factory_url, params.collection)
    local ids = collectionfactory.create(self.factory_url,
        go.get_world_position(id), go.get_world_rotation(id), nil, go.get_world_scale(id))
    local location_id = assert(ids[hash("/location")], "Location collection is missing /location: " .. key)
    local location = Location:create(location_id, hierarchy)
    go.set_parent(location.id, id, true)
    GORegistry:register(id, "location", location.id)
    self.location = location
    self.location_key = key
    self.location_ids = ids
    for_each_door(location, function(door)
        door.request_trainsition:subscribe(self._on_transition_requested_callback)
    end)
    self.location_loaded:emit(location)
    return location
end

function World:unload_location()
    if not self.location then return end
    for_each_door(self.location, function(door)
        door.request_trainsition:unsubscribe(self._on_transition_requested_callback)
    end)
    for _, id in pairs(self.location_ids) do
        Area:unregister(id)
    end
    GORegistry:unregister(self.id, "location", self.location.id)
    go.delete(self.location.id, true)
    self.location = nil
    self.location_key = nil
    self.location_ids = nil
end

---@private
---@param point TransitionPoint
function World:_on_transition_requested(point)
    if not point then return end
    local collection = point.collection .. "c"
    for key, params in pairs(LOCATIONS) do
        if params.collection == collection and key ~= self.location_key then
            self:load_location(key)
            return
        end
    end
end

---@param id hash
---@return World
function World:create(id)
    ---@type World
    local obj = setmetatable({}, self)
    obj.id = id
    obj.location_loaded = Observer:create()
    obj.transition_registry = TransitionRegistry:create()
    obj.factory_url = msg.url(nil, id, "collectionfactory")
    obj._on_transition_requested_callback = function(point)
        obj:_on_transition_requested(point)
    end
    obj:load_location("outdoor")
    return obj
end

return World
