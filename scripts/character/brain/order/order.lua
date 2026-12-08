---@class Order
---@field character Character Character executing this order.
Order = {}
Order.__index = Order

---@param character Character
---@return Order
function Order:create(character)
    local obj = setmetatable({}, self)
    obj.character = character
    return obj
end

--- Override in orders that perform an action when activated.
function Order:execute()
end

---@class OrderMovePoint : Order
---@field private path_completed_callback function|nil
---@field target_point vector3 Target world position.
---@field target_tolerance number|nil Maximum distance between the route endpoint and the requested target.
OrderMovePoint = setmetatable({}, { __index = Order })
OrderMovePoint.__index = OrderMovePoint

---@param character Character
---@param target_point vector3
---@param target_tolerance? number
---@return OrderMovePoint
function OrderMovePoint:create(character, target_point, target_tolerance)
    local obj = Order.create(self, character)
    obj.target_point = vmath.vector3(target_point)
    obj.target_tolerance = target_tolerance
    self._on_path_completed_callback = function() self:_on_path_completed() end
    return obj
end

function OrderMovePoint:_on_path_completed()
    --local movement = self.character.movement_controller
    --
    --movement.path_completed:unsubscribe(self._on_path_completed_callback)
    --self.path_completed_callback = nil
    --local brain = self.character.brain
    --if brain.order == self then
    --    brain:complete_order()
    --end
end

function OrderMovePoint:execute()
    local movement = self.character.movement_controller
    if not movement:move_through({ self.target_point }, self.target_tolerance) then return end
    if self.path_completed_callback then return end
    -- TODO: Определить очистку подписки при отмене приказа.
    ---movement.path_completed:subscribe(self._on_path_completed_callback)
end

---@class OrderPatrol : Order
---@field from_point vector3 Starting world position.
---@field target_point vector3 Target world position.
OrderPatrol = setmetatable({}, { __index = Order })
OrderPatrol.__index = OrderPatrol

---@param character Character
---@param from_point vector3
---@param target_point vector3
---@return OrderPatrol
function OrderPatrol:create(character, from_point, target_point)
    local obj = Order.create(self, character)
    obj.from_point = vmath.vector3(from_point)
    obj.target_point = vmath.vector3(target_point)
    return obj
end

function OrderPatrol:execute()
    self.character.movement_controller:move_through({ self.from_point, self.target_point })
end

---@class OrderSit : Order
---@field chair Chair Chair to approach and sit on.
OrderSit = setmetatable({}, { __index = Order })
OrderSit.__index = OrderSit

---@param character Character
---@param chair Chair
---@return OrderSit
function OrderSit:create(character, chair)
    local obj = Order.create(self, character)
    obj.chair = chair
    return obj
end

function OrderSit:execute()
    local character = self.character
    local brain = character.brain
    local transform = self.chair:get_sitting_transform()
    local position = vmath.vector3(transform.m03, transform.m13, transform.m23)
    if not character:is_in_range(position, self.chair.SITTING_DISTANCE) then
        brain:add_order(self)
        brain:start_order(OrderMovePoint:create(character, position, self.chair.SITTING_DISTANCE))
        return
    end
    character:sit_on(self.chair)
    brain:complete_order()
end
