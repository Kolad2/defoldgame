---@class GORegistry
local GORegistry = {}

-- Shared by every script requiring this module: parent id -> name -> child id.
local children_by_id = {}

---@param id hash Parent game object id.
---@param name string Short name, unique within this parent.
---@param id_child hash Child game object id.
function GORegistry:register(id, name, id_child)
    assert(id ~= nil, "GORegistry: parent id is required")
    assert(type(name) == "string" and name ~= "", "GORegistry: child name must be a non-empty string")
    assert(id_child ~= nil, "GORegistry: child id is required")

    local children = children_by_id[id]
    if not children then
        children = {}
        children_by_id[id] = children
    end
    assert(children[name] == nil or children[name] == id_child,
        "GORegistry: child name already registered for this parent: " .. name)
    children[name] = id_child
end

---@param id hash Parent game object id.
---@param name string
---@return hash|nil
function GORegistry:find(id, name)
    local children = children_by_id[id]
    return children and children[name]
end

---@param id hash Parent game object id.
---@param name string
---@return hash
function GORegistry:get(id, name)
    local child_id = self:find(id, name)
    assert(child_id ~= nil,
        "GORegistry: child '" .. tostring(name) .. "' is not registered for parent " .. tostring(id))
    return child_id
end

---Returns the registered children for iteration. Do not modify the returned table.
---@param id hash Parent game object id.
---@return table<string, hash>|nil
function GORegistry:get_children(id)
    return children_by_id[id]
end

---@param id hash Parent game object id.
---@param name string
---@param id_child hash Only remove the entry if it still refers to this child.
---@return boolean removed
function GORegistry:unregister(id, name, id_child)
    local children = children_by_id[id]
    if not children or children[name] == nil or children[name] ~= id_child then
        return false
    end
    children[name] = nil
    if next(children) == nil then
        children_by_id[id] = nil
    end
    return true
end

return GORegistry
