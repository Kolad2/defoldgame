---@class OrderStack
---@field private orders Order[] Pending orders, bottom to top; excludes the active order.
local OrderStack = {}
OrderStack.__index = OrderStack

---@return OrderStack
function OrderStack:create()
    ---@type OrderStack
    local obj = setmetatable({}, self)
    obj:clear()
    return obj
end

function OrderStack:clear()
    self.orders = {}
end

---@return boolean
function OrderStack:is_empty()
    return #self.orders == 0
end

---@return integer
function OrderStack:size()
    return #self.orders
end

---@param order Order
function OrderStack:push(order)
    assert(order ~= nil, "OrderStack requires an order")
    self.orders[#self.orders + 1] = order
end

---@return Order|nil
function OrderStack:peek()
    return self.orders[#self.orders]
end

---@return Order|nil
function OrderStack:pop()
    return table.remove(self.orders)
end

return OrderStack
