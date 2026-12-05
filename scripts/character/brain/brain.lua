require("scripts.character.brain.order.order")
local Observer = require("scripts.tools.observer")
local OrderQueue = require("scripts.character.brain.order.order_queue")

---@class Brain
---@field order Order | nil
---@field order_queue OrderQueue Pending orders, excluding the current order.
---@field got_new_order Observer
local Brain = {}
Brain.__index = Brain

---@return Brain
function Brain:create()
    local obj = setmetatable({}, self)
    obj.order = nil
    obj.order_queue = OrderQueue:create()
    obj.got_new_order = Observer:create()
    return obj
end

--- Replace the current order and discard all pending orders.
---@param order Order
function Brain:set_order(order)
    self.order_queue:clear()
    self.order = order
    self.got_new_order:emit(order)
end

--- Queue an order, starting it immediately when idle.
---@param order Order
function Brain:add_order(order)
    self.order_queue:push(order)
    if self.order == nil then
        self:complete_order()
    end
end

--- Finish the current order and start the next pending order, if any.
function Brain:complete_order()
    self.order = self.order_queue:pop()
    if self.order then
        self.got_new_order:emit(self.order)
    end
end

return Brain
