---@meta
---@diagnostic disable: lowercase-global, missing-return, unused-local

-- Editor declarations for source/runtime/detour.cpp. Do not require this file:
-- the native extension registers the real global detour table at runtime.

---@class detour.PathPoint
---@field position vector3 World position.
---@field area integer Detour polygon area ID.
---@field start boolean|nil First path point.
---@field ["end"] boolean|nil Last path point.
---@field offmesh boolean|nil Start of an off-mesh connection.

---@class detour.DebugLine
---@field start_point vector3
---@field end_point vector3
---@field color vector4

---@class detour.DebugSettings
---@field color vector4
---@field show_surface boolean
---@field show_edges boolean
---@field x_ray boolean
---@field surface_opacity number
---@field height_offset number

---@class detour.AgentState
---@field position vector3 World position.
---@field velocity vector3 World velocity.
---@field state 'walk'|'offmesh'|'invalid'

---@class detour.Crowd
local Crowd = {}

--- Add an agent. Positions are world coordinates; sizes and speed use mesh-local units.
---@param position vector3
---@param radius number
---@param height number
---@param max_acceleration number
---@param max_speed number
---@param update_flags integer Bitmask: anticipate turns=1, avoidance=2, separation=4, optimize visibility=8, optimize topology=16.
---@return integer agent_id Zero-based ID, or -1 if the agent could not be added.
function Crowd:add_agent(position, radius, height, max_acceleration, max_speed, update_flags) end

---@param agent_id integer Zero-based agent ID.
function Crowd:remove_agent(agent_id) end

--- Set a world-space target for one agent, or all active agents when the ID is omitted.
--- Raises an error if no nearby navigation polygon is found.
---@param position vector3
---@param agent_id integer|nil
function Crowd:set_target(position, agent_id) end

--- Cancel the target for one agent, or all active agents when the ID is omitted.
---@param agent_id integer|nil
function Crowd:reset_target(agent_id) end

--- Advance the crowd simulation. Use pairs: keys are zero-based agent IDs.
---@param dt number Seconds.
---@return table<integer, detour.AgentState> agents
function Crowd:update(dt) end

---@class detour.NavMesh
local NavMesh = {}

--- Find a path between world positions. Returns an empty array when no path is found.
--- Detour can return a partial path ending at the last reachable polygon.
--- The component's GO and local transforms are applied automatically.
---@param from vector3
---@param to vector3
---@param options integer|nil Straight-path flags: area crossings=1, all crossings=2; default 0.
---@return detour.PathPoint[] path
function NavMesh:find_path(from, to, options) end

--- Return navigation debug lines in world coordinates.
---@param flags integer|nil Detour debug flags; default 1 (off-mesh connections).
---@param height_offset number|nil Defaults to the component setting, or 0.03 for a standalone mesh.
---@return detour.DebugLine[] lines
function NavMesh:get_debug_lines(flags, height_offset) end

---@return detour.DebugSettings settings
function NavMesh:get_debug_settings() end

--- Enable or disable native debug rendering. Requires a component-owned NavMesh.
---@param enabled boolean
function NavMesh:set_debug_enabled(enabled) end

--- Set query traversal costs. costs[1] corresponds to area 0; at most 64 entries.
---@param costs number[]
function NavMesh:set_area_cost(costs) end

--- Set query polygon inclusion flags: walk=1, swim=2, door=4, jump=8, disabled=16.
---@param flags integer
function NavMesh:set_include_flags(flags) end

--- Initialize this mesh's crowd (up to 128 agents). Calling again resets its agents.
--- The crowd belongs to the mesh; component deletion/reload invalidates its handles.
---@param max_agent_radius number Mesh-local units.
---@return detour.Crowd crowd
function NavMesh:create_crowd(max_agent_radius) end

--- Release a standalone mesh created by detour.init().
--- Component-owned meshes from detour.get() must not be deleted manually.
function NavMesh:delete() end

---@class defold_api.detour
detour = {}

--- Get a NavMesh component query. Obtain a new handle after component reload.
---@param component string|hash|url Component URL, for example msg.url(nil, location_id, "navmesh").
---@return detour.NavMesh navmesh
function detour.get(component) end

--- Load a standalone RecastDemo MSET v1 mesh from binary contents.
--- Raises an error for invalid data. Release the returned mesh with :delete().
---@param data string Binary data, for example from sys.load_resource().
---@return detour.NavMesh navmesh
function detour.init(data) end
