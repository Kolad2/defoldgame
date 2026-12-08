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

---@class OrderMovePoint : Order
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
    return obj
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

---@class OrderSitting : Order
---@field chair Chair Chair occupied while this order is current.
OrderSitting = setmetatable({}, { __index = Order })
OrderSitting.__index = OrderSitting

---@param character Character
---@param chair Chair
---@return OrderSitting
function OrderSitting:create(character, chair)
    local obj = Order.create(self, character)
    obj.chair = chair
    return obj
end
