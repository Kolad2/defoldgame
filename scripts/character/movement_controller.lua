---
--- Created by Koladik
--- DateTime: 19.11.2026 23:57
---

local Observer = require("scripts.tools.observer")

---@class MovementController
---@field world World
---@field private unit Character
---@field private path vector3[]
---@field private point_index integer
---@field path_completed Observer
local MovementController = {}
MovementController.__index = MovementController
MovementController.ARRIVAL_DISTANCE = 0.001

--- Replace the route with a copy of the supplied world positions.
---@param points vector3[]
function MovementController:set_path(points)
    self:stop()
    for i, point in ipairs(points) do
        self.path[i] = vmath.vector3(point)
    end
end

--- Build a navigation route through the requested world positions.
---@param targets vector3[]
---@param target_tolerance? number Reject routes whose endpoints are too far from the requested targets.
---@return boolean found
function MovementController:move_through(targets, target_tolerance)
    self:stop()
    go.update_world_transform(self.unit.id)
    local from = go.get_world_position(self.unit.id)
    local path = {}
    for _, target in ipairs(targets) do
        local segment = self.world:find_path(from, target)
        if #segment == 0 then return false end
        -- Validate navigation's result once, before following a potentially partial route.
        if target_tolerance and vmath.length_sqr(segment[#segment] - target) > target_tolerance * target_tolerance then
            return false
        end
        for _, point in ipairs(segment) do
            path[#path + 1] = point
        end
        from = segment[#segment]
    end
    self:set_path(path)
    return #path > 0
end

--- Cancel movement without emitting path_completed.
function MovementController:stop()
    self.path = {}
    self.point_index = 1
end

---@return boolean
function MovementController:is_moving()
    return self.point_index <= #self.path
end

---@param dt number
---@return boolean moved
function MovementController:update(dt)
    if #self.path == 0 then return false end

    go.update_world_transform(self.unit.id)
    local position = go.get_world_position(self.unit.id)
    local remaining = math.max(0, self.unit.speed) * math.max(0, dt)
    local moved = false
    local direction = nil

    while self.point_index <= #self.path do
        local target = self.path[self.point_index]
        local delta = target - position
        local distance = vmath.length(delta)

        if distance <= self.ARRIVAL_DISTANCE then
            moved = moved or distance > 0
            position = vmath.vector3(target)
            self.point_index = self.point_index + 1
        elseif remaining <= 0 then
            break
        else
            direction = delta / distance
            local step = math.min(remaining, distance)
            position = position + direction * step
            remaining = remaining - step
            moved = true

            if step >= distance then
                position = vmath.vector3(target)
                self.point_index = self.point_index + 1
            else
                break
            end
        end
    end

    local parent = go.get_parent(self.unit.id)
    local local_position = parent and go.world_to_local_position(position, parent) or position
    go.set_position(local_position, self.unit.id)
    if direction and direction.x * direction.x + direction.z * direction.z > 0.000001 then
        local rotation = vmath.quat_rotation_y(math.atan2(-direction.x, -direction.z))
        if parent then rotation = vmath.conj(go.get_world_rotation(parent)) * rotation end
        go.set_rotation(rotation, self.unit.id)
    end

    if self.point_index > #self.path then
        self:stop()
        self.path_completed:emit()
    end
    return moved
end

---@param unit Character
function MovementController:attach(unit)
    assert(self.unit == nil, "MovementController already has a character")
    self.unit = unit
end

---@param world World
---@return MovementController
function MovementController:create(world)
    local obj = setmetatable({}, self)
    obj.world = world
    obj.path_completed = Observer:create()
    obj:stop()
    return obj
end

return MovementController
