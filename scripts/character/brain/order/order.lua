---@class Order
Order = {}
Order.__index = Order

---@return Order
function Order:create()
    local obj = setmetatable({}, self)
    return obj
end

---@class OrderMovePoint : Order
---@field target_point vector3 Target world position.
---@field target_tolerance number|nil Maximum distance between the route endpoint and the requested target.
OrderMovePoint = setmetatable({}, { __index = Order })
OrderMovePoint.__index = OrderMovePoint

---@param target_point vector3
---@param target_tolerance? number
---@return OrderMovePoint
function OrderMovePoint:create(target_point, target_tolerance)
    local obj = setmetatable({}, self)
    obj.target_point = vmath.vector3(target_point)
    obj.target_tolerance = target_tolerance
    return obj
end

---@class OrderPatrol : Order
---@field from_point vector3 Starting world position.
---@field target_point vector3 Target world position.
OrderPatrol = setmetatable({}, { __index = Order })
OrderPatrol.__index = OrderPatrol

---@param from_point vector3
---@param target_point vector3
---@return OrderPatrol
function OrderPatrol:create(from_point, target_point)
    local obj = setmetatable({}, self)
    obj.from_point = vmath.vector3(from_point)
    obj.target_point = vmath.vector3(target_point)
    return obj
end

---@class OrderSit : Order
---@field chair Chair Chair to approach and sit on.
OrderSit = setmetatable({}, { __index = Order })
OrderSit.__index = OrderSit

---@param chair Chair
---@return OrderSit
function OrderSit:create(chair)
    local obj = setmetatable({}, self)
    obj.chair = chair
    return obj
end

---@class OrderSitting : Order
---@field chair Chair Chair occupied while this order is current.
OrderSitting = setmetatable({}, { __index = Order })
OrderSitting.__index = OrderSitting

---@param chair Chair
---@return OrderSitting
function OrderSitting:create(chair)
    local obj = setmetatable({}, self)
    obj.chair = chair
    return obj
end
