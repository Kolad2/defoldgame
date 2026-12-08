require("scripts.character.brain.order.order")
local AnimationPlayer = require("scripts.character.animation_player")
require("scripts.character.state.init")

---@class Character
---@field id hash
---@field brain Brain
---@field speed number
---@field animation_player AnimationPlayer
---@field movement_controller MovementController
---@field state State Current state of the character.
---@field states {standing: StateStanding, walking: StateWalking, sitting: StateSitting}
local Character = {}
Character.__index = Character

---@param state State
function Character:set_state(state)
    if self.state == state then return end
    self.state = state
    state:enter()
end

---@param dt number
function Character:update(dt)
    -- TODO: Устранить повторные проверки состояния из-за возможной смены приказа
    -- внутри movement_controller:update(). Обрабатывать завершение и смену приказа
    -- после обновления текущего действия, чтобы приказ оставался стабильным во время update.
    if self.state == self.states.sitting then
        return
    end
    local moved = self.movement_controller:update(dt)
    -- Movement completion can seat the character during this same frame.
    if self.state == self.states.sitting then return end
    self:set_state(moved and self.movement_controller:is_moving() and self.states.walking or self.states.standing)
end

---@param position vector3 World position.
---@param distance number
---@return boolean
function Character:is_in_range(position, distance)
    return vmath.length_sqr(go.get_world_position(self.id) - position) <= distance * distance
end

--- Apply the sitting order's placement once, when it becomes current.
---@param chair Chair
function Character:sit_on(chair)
    local transform = chair:get_sitting_transform()
    local position = vmath.vector3(transform.m03, transform.m13, transform.m23)
    local rotation = vmath.quat_matrix4(transform)
    go.set_position(position, self.id)
    go.set_rotation(rotation, self.id)
    go.update_world_transform(self.id)
    self:set_state(self.states.sitting)
end

---@private
---@param order Order | nil
function Character:_on_new_order(order)
    self.movement_controller:stop()
    if not order then
        -- Finishing an order does not make a seated character stand up.
        if self.state ~= self.states.sitting then
            self:set_state(self.states.standing)
        end
        return
    end
    if getmetatable(order) ~= OrderSit then
        self:set_state(self.states.standing)
    end
    order:execute()
end

---@private
function Character:_on_path_completed()
    local order = self.brain.order
    if order and getmetatable(order) == OrderPatrol then
        ---@cast order OrderPatrol
        order:execute()
    elseif order and getmetatable(order) == OrderMovePoint then
        self.brain:complete_order()
    end
end

---@param id hash
---@param brain Brain
---@param movement_controller MovementController
---@return Character
function Character:create(id, brain, movement_controller)
    local obj = setmetatable({}, self)
    obj.id = id
    obj.brain = brain
    obj.brain.character = obj
    obj.speed = 1.0
    obj.animation_player = AnimationPlayer:create(id)
    obj.states = {
        standing = StateStanding:create(obj),
        walking = StateWalking:create(obj),
        sitting = StateSitting:create(obj)
    }
    obj:set_state(obj.states.standing)
    obj.movement_controller = movement_controller
    obj.movement_controller:attach(obj)
    obj.movement_controller.path_completed:subscribe(function()
        obj:_on_path_completed()
    end)
    obj.brain.got_new_order:subscribe(function(order)
        obj:_on_new_order(order)
    end)
    obj:_on_new_order(brain.order)
    return obj
end

return Character
