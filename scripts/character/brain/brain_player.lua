require("scripts.character.brain.order.order")
local Brain = require("scripts.character.brain.brain")
local Area = require("scripts.area.area")
local Chair = require("scripts.objects.chair")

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
    obj.input.clicked:subscribe(function(x, y)
        obj:_on_game_input_ground(x, y)
    end)
    obj.input.picked:subscribe(function(hit)
        obj:_on_player_picked(hit)
    end)
    return obj
end

---@param x number
---@param y number Floor coordinate corresponding to world Z.
function BrainPlayer:_on_game_input_ground(x, y)
    self:set_order(OrderMovePoint:create(vmath.vector3(x, 0, y)))
end

---@param hit message.physics.ray_cast_response
function BrainPlayer:_on_player_picked(hit)
    local name = go.get(msg.url(nil, hit.id, "goname"), "text")
    if name == "walkable_area" then
        self:set_order(OrderMovePoint:create(hit.position))
        return
    end

    if name == "interaction_area" then
        local chair_id = go.get_parent(hit.id)
        if not chair_id or go.get(msg.url(nil, chair_id, "goname"), "text") ~= "chair" then return end
        local area = Area:get_by_id(hit.id)

        -- TODO: Убрать инициализацию объекта Chair отсюда и перенести её в локацию.
        local chair = area and area.parent or Chair:create(chair_id)
        if getmetatable(chair) == Chair then
            self:set_order(OrderSitting:create(chair))
        end
    end
end
return BrainPlayer
