local dict = require("scripts.tools.dict.init")

local registry = dict:create()
local INTERACTION_GROUPS = { hash("interaction") }

---@class Area
---@field parent any
---@field id hash Game object containing the area's collision object.
---@field private collisionobject_url url
local Area = {}
Area.__index = Area

---@param id hash
---@return Area|nil
function Area:get_by_id(id)
    return registry:get(id)
end

---@param id hash
function Area:unregister(id)
    registry:remove(id)
end

---@param from vector3 Ray start in world coordinates.
---@param to vector3 Ray end in world coordinates.
---@return message.physics.ray_cast_response|nil
function Area:find_first(from, to)
    local hit = physics.raycast(from, to, INTERACTION_GROUPS)
    -- Without all=true, raycast returns only the closest hit or nil.
    ---@cast hit message.physics.ray_cast_response|nil
    return hit
end

---@param id hash
---@return Area
function Area:create(id)
    assert(not self:get_by_id(id), "Game object already has an Area")
    ---@type Area
    local obj = setmetatable({}, self)
    obj.id = id
    obj.collisionobject_url = msg.url(nil, id, "collisionobject")
    obj.parent = nil
    registry:set(id, obj)
    return obj
end

function Area:disable()
    msg.post(self.collisionobject_url, "disable")
end

function Area:enable()
    msg.post(self.collisionobject_url, "enable")
end

return Area
