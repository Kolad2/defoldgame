require("scripts.character.brain.order.order")
local Observer = require("scripts.tools.observer")
local OrderStack = require("scripts.character.brain.order.order_stack")

---@class Brain
---@field character Character Owner assigned when Character is created.
---@field order Order | nil Currently executing order, removed from the stack.
---@field order_stack OrderStack Pending orders, resumed in LIFO order.
---@field got_new_order Observer
local Brain = {}
Brain.__index = Brain

---@return Brain
function Brain:create()
    local obj = setmetatable({}, self)
    obj.order = nil
    obj.order_stack = OrderStack:create()
    obj.got_new_order = Observer:create()
    return obj
end

--- Cancel the previous plan and start a new task for the unit.
---@param order Order
function Brain:new_task(order)
    -- TODO: При необходимости добавить правила прерывания текущего приказа,
    -- его сохранения для возобновления и обновления стека под новую задачу.
    self:clear_pending_orders()
    self:start_order(order)
end

--- Clear pending orders without changing the currently executing order.
function Brain:clear_pending_orders()
    self.order_stack:clear()
end

--- Push a pending order without starting it or interrupting the current order.
---@param order Order
function Brain:add_order(order)
    self.order_stack:push(order)
end

--- Start this order without changing pending orders; nil leaves the character idle.
---@param order Order|nil
function Brain:start_order(order)
    self.order = order
    self.got_new_order:emit(self.order)
end

--- Finish the current order and start the next pending order, or become idle.
-- TODO: Заменить complete_order() на обработчик _on_order_complited(), вызываемый
-- только после фактического выполнения текущего приказа. Нельзя принудительно
-- завершать невыполненный приказ; отмена новым приказом — отдельное действие.
function Brain:complete_order()
    self:start_order(self.order_stack:pop())
end

return Brain
