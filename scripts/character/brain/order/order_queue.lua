---@class OrderQueue
---@field private orders table<integer, Order>
---@field private first integer
---@field private last integer
local OrderQueue = {}
OrderQueue.__index = OrderQueue

---@return OrderQueue
function OrderQueue:create()
    ---@type OrderQueue
    local obj = setmetatable({}, self)
    obj:clear()
    return obj
end

function OrderQueue:clear()
    self.orders = {}
    self.first = 1
    self.last = 0
end

---@return boolean
function OrderQueue:is_empty()
    return self.first > self.last
end

---@return integer
function OrderQueue:size()
    return self.last - self.first + 1
end

---@param order Order
function OrderQueue:push(order)
    assert(order ~= nil, "OrderQueue requires an order")
    self.last = self.last + 1
    self.orders[self.last] = order
end

---@return Order|nil
function OrderQueue:peek()
    return self.orders[self.first]
end

---@return Order|nil
function OrderQueue:pop()
    if self:is_empty() then return nil end
    local order = self.orders[self.first]
    self.orders[self.first] = nil
    self.first = self.first + 1
    if self:is_empty() then self:clear() end
    return order
end

return OrderQueue
