require("scripts.character.brain.order.order")
local AnimationPlayer = require("scripts.character.animation_player")

---@class Character
---@field id hash
---@field brain Brain
---@field speed number
---@field animation_player AnimationPlayer
---@field movement_controller MovementController
local Character = {}
Character.__index = Character

---@param dt number
function Character:update(dt)
    local order = self.brain.order
    if order and getmetatable(order) == OrderSitting then
        self.animation_player:play(self.animation_player.animation.SITTING_IDLE)
        return
    end
    local moved = self.movement_controller:update(dt)
    local player = self.animation_player
    player:play(moved and player.animation.WALK or player.animation.STAND)
end

--- Apply the sitting order's placement once, when it becomes current.
---@private
---@param chair Chair
function Character:_sit_on(chair)
    local position, rotation = chair:get_sitting_transform()
    local parent = go.get_parent(self.id)
    if parent then
        go.update_world_transform(parent)
        position = go.world_to_local_position(position, parent)
        rotation = vmath.conj(go.get_world_rotation(parent)) * rotation
    end
    go.set_position(position, self.id)
    go.set_rotation(rotation, self.id)
    self.animation_player:play(self.animation_player.animation.SITTING_IDLE)
end

---@private
---@param order Order | nil
function Character:_on_new_order(order)
    self.movement_controller:stop()
    if order and getmetatable(order) == OrderSitting then
        ---@cast order OrderSitting
        self:_sit_on(order.chair)
        return
    end
    local player = self.animation_player
    player:play(player.animation.STAND)

    if order and getmetatable(order) == OrderMovePoint then
        ---@cast order OrderMovePoint
        self.movement_controller:move_through({ order.target_point })
    elseif order and getmetatable(order) == OrderPatrol then
        ---@cast order OrderPatrol
        self.movement_controller:move_through({ order.from_point, order.target_point })
    end
end

---@private
function Character:_on_path_completed()
    local order = self.brain.order
    if order and getmetatable(order) == OrderPatrol then
        ---@cast order OrderPatrol
        self.movement_controller:move_through({ order.from_point, order.target_point })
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
    obj.speed = 1.0
    obj.animation_player = AnimationPlayer:create(id)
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
