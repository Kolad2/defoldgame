require("scripts.character.brain.order.order")
local Brain = require("scripts.character.brain.brain")
local Area = require("scripts.area.area")
local Chair = require("scripts.objects.chair")
local Door = require("scripts.world.location.door.door")

---@class BrainPlayer : Brain
---@field private input GameInput
local BrainPlayer = setmetatable({}, { __index = Brain })
BrainPlayer.__index = BrainPlayer


---@param input GameInput
---@return BrainPlayer
function BrainPlayer:create(input)
    ---@type BrainPlayer
    local obj = Brain.create(self)
    obj.input = input
    obj.input.picked:subscribe(function(hit)
        obj:_on_player_picked(hit)
    end)
    return obj
end

---@param hit message.physics.ray_cast_response
function BrainPlayer:_on_player_picked(hit)
    local area = Area:get_by_id(hit.id)
    local object = area and area.parent
    if getmetatable(object) == Door then
        object.clicked:notify()
        return
    end
    if getmetatable(object) == Chair then
        self:new_task(OrderSit:create(self.character, object))
        return
    end

    local name = go.get(msg.url(nil, hit.id, "goname"), "text")
    if name == "walkable_area" then
        self:new_task(OrderMovePoint:create(self.character, hit.position))
        return
    end
end
return BrainPlayer
