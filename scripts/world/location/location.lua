local Wall = require("scripts.world.location.wall.wall")
local Door = require("scripts.world.location.door.door")
local Ground = require("scripts.world.location.ground.ground")
local Chair = require("scripts.objects.chair")
local GORegistry = require("scripts.tools.goregestry.goregistry")

---@class Location
---@field id hash
---@field walls table<string, Wall>
---@field doors table<string, Door> Doors indexed by their attachment bone names.
---@field ground Ground
---@field objects table<string, Chair> Objects indexed by their registered names.
---@field private model_url url
---@field private navmesh_url url
local Location = {}
Location.__index = Location

local WALL_NAMES = {
    "wall_down", "wall_right", "wall_top", "wall_left",
    "wall_down_left", "wall_down_right", "wall_top_left", "wall_top_right",
}

---@private
---@param hierarchy GLBHierarchy
---@param component string
function Location:init_walls(hierarchy, component)
    local walls = {}
    for _, name in ipairs(WALL_NAMES) do
        local node = hierarchy:find_node(name)
        local meshes = node and hierarchy:collect_meshes(node) or {}
        walls[name] = Wall:create(self.id, component, meshes)
    end
    return walls
end


---@private
---@return table<string, Door>
function Location:init_doors()
    local doors = {}
    local doors_id = GORegistry:get(self.id, "doors")
    for name, bone_id in pairs(GORegistry:get_children(doors_id) or {}) do
        local door_id = GORegistry:find(bone_id, "door")
        doors[name] = door_id and Door:create(door_id)
    end
    return doors
end

---@private
---@return table<string, Chair>
function Location:init_objects()
    local objects = {}
    local objects_id = GORegistry:get(self.id, "objects")
    for name, object_id in pairs(GORegistry:get_children(objects_id) or {}) do
        if go.get_type(object_id) == "Chair" then
            objects[name] = Chair:create(object_id)
        end
    end
    return objects
end

---@param from vector3 World position.
---@param to vector3 World position.
---@return vector3[] Empty if no path was found.
function Location:find_path(from, to)
    go.update_world_transform(self.id)
    local query = detour.get(self.navmesh_url)
    local path = {}
    for i, point in ipairs(query:find_path(from, to)) do
        path[i] = point.position
    end
    return path
end


--- Show far walls and any corners adjacent to a visible wall.
---@param camera_direction vector3 Direction FROM the camera INTO the scene.
function Location:update_visibility(camera_direction)
    if vmath.length_sqr(camera_direction) < 0.000001 then return end

    go.update_world_transform(self.id)
    local inverse = vmath.inv(go.get_world_transform(self.id))
    local direction = inverse * vmath.vector4(
        camera_direction.x, camera_direction.y, camera_direction.z, 0)
    local down = direction.z >= 0
    local top = direction.z <= 0
    local right = direction.x >= 0
    local left = direction.x <= 0

    self.walls.wall_down:set_visible(down)
    self.walls.wall_top:set_visible(top)
    self.walls.wall_right:set_visible(right)
    self.walls.wall_left:set_visible(left)
    self.walls.wall_down_left:set_visible(down or left)
    self.walls.wall_down_right:set_visible(down or right)
    self.walls.wall_top_left:set_visible(top or left)
    self.walls.wall_top_right:set_visible(top or right)
end

---@param id hash
---@param hierarchy GLBHierarchy
---@return Location
function Location:create(id, hierarchy)
    ---@type Location
    local obj = setmetatable({}, self)
    obj.id = id
    obj.model_url = msg.url(nil, id, "room")
    obj.navmesh_url = msg.url(nil, id, "navmesh")
    -- local available_meshes = model.get_mesh_aabb(obj.model_url)
    obj.walls = obj:init_walls(hierarchy, "room")
    obj.doors = obj:init_doors()
    obj.ground = Ground:create(GORegistry:get(id, "ground"))
    obj.objects = obj:init_objects()
    return obj
end

return Location
