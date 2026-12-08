---@class State
---@field character Character
local State = {}
State.__index = State

---@param character Character
---@return State
function State:create(character)
    local obj = setmetatable({}, self)
    obj.character = character
    return obj
end

--- Called once when the character enters this state.
function State:enter()
end

return State
