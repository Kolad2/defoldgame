---@meta
---@diagnostic disable: lowercase-global, missing-return, unused-local

-- Editor declarations for src/shared_character.cpp. Do not require this file:
-- the native extension registers the real global shared_character table at runtime.

---@class shared_character.Stats
---@field rig_instances integer Number of animation rigs; always 1 per character.
---@field bones integer Number of bones in the character skeleton.
---@field part_count integer Number of attached model parts, including the body if present.
---@field draws integer Total number of part draw entries.
---@field parts table<string, integer> Draw entry count for each attached part ID.
---@field clothing_count integer Legacy counter: number of parts whose ID is not "body".
---@field pose_version integer Pose update counter.
---@field body_draws integer Legacy counter: draw entries of the part named "body".
---@field clothing_draws integer Legacy counter: draw entries of all other parts.
---@field cursor number Normalized animation cursor.

---@class defold_api.shared_character
shared_character = {}

--- Play an animation on the character's shared skeleton, looping forward.
--- Raises an error if the animation cannot be played.
---@param component string|hash|url Shared Character component URL, for example "#model".
---@param animation string|hash Animation ID from the Source model.
---@param blend_duration number|nil Blend duration in seconds; defaults to 0.
---@param playback_rate number|nil Playback speed multiplier; defaults to 1.
function shared_character.play(component, animation, blend_duration, playback_rate) end

--- Change the animation playback speed. A rate of 0 pauses playback.
---@param component string|hash|url Shared Character component URL.
---@param playback_rate number Playback speed multiplier.
function shared_character.set_playback_rate(component, playback_rate) end

--- Set the normalized animation position.
---@param component string|hash|url Shared Character component URL.
---@param cursor number Normalized position (0 to 1).
function shared_character.set_cursor(component, cursor) end

--- Add or replace a model part using the Source skeleton and current pose.
--- Validates bone IDs, parent hierarchy, bind matrices and supported mesh format.
--- Omit model or pass nil to remove the part. Failed replacement keeps the previous part.
--- The compiled model must be included in the build. Source geometry is not attached automatically.
---@param component string|hash|url Shared Character component URL.
---@param id string Unique part ID containing letters, digits, underscores or hyphens (e.g. "body", "upper", "shoes").
---@param model string|nil Compiled .modelc resource path.
function shared_character.set_part(component, id, model) end

--- Check whether a model can be attached to this Source, without modifying any part.
--- Missing resources or incompatible models return false and an explanation.
---@param component string|hash|url Shared Character component URL.
---@param model string Compiled .modelc resource path; must be included in the build.
---@return boolean compatible
---@return string|nil reason Error explanation, or nil when compatible.
function shared_character.check_part(component, model) end

--- Compatibility alias for set_part. New code should use set_part.
---@param component string|hash|url Shared Character component URL.
---@param slot string Part ID; no longer limited to "upper".
---@param model string|nil Compiled .modelc path, for example "/assets/models/clothing/top/top.modelc".
function shared_character.set_clothing(component, slot, model) end

--- Get a bone's current pose transform without creating a bone game object.
--- Raises an error for an unknown bone name.
---@param component string|hash|url Shared Character component URL.
---@param bone string|hash Bone name.
---@param world_space boolean|nil True for world space; defaults to false (component space).
---@return matrix4 transform Bone pose transform.
function shared_character.get_bone(component, bone, world_space) end

--- Return the current rig, clothing, rendering and animation counters.
---@param component string|hash|url Shared Character component URL.
---@return shared_character.Stats stats
function shared_character.get_stats(component) end
