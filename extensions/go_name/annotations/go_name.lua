---@meta
---@diagnostic disable: missing-return, unused-local

---Returns the text of the component with ID goname on the specified game object.
---Returns nil when that component is absent; preserves an empty name as "".
---The game object must exist in the current collection. Omit id for the current GO.
---@param id? string|hash|url
---@return string|nil name
function go.get_name(id) end

---Returns the text of the component with ID gotype on the specified game object.
---Returns nil when that component is absent; preserves an empty type as "".
---The game object must exist in the current collection. Omit id for the current GO.
---@param id? string|hash|url
---@return string|nil object_type
function go.get_type(id) end
