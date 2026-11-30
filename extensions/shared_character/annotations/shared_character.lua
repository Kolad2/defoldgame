---@meta
---@diagnostic disable: lowercase-global, missing-return, unused-local

-- Editor declarations for src/shared_character.cpp. Do not require this file:
-- the native extension registers the real global shared_character table at runtime.

---@class shared_character.Stats
---@field rig_instances integer Number of animation rigs; always 1 per character.
---@field bones integer Number of bones in the character skeleton.
---@field clothing_count integer Number of equipped clothing items (0 or 1).
---@field pose_version integer Pose update counter.
---@field body_draws integer Number of body draw entries.
---@field clothing_draws integer Number of clothing draw entries.
---@field cursor number Normalized animation cursor.

---@class defold_api.shared_character
shared_character = {}

--- Play an animation on the character's shared skeleton, looping forward.
--- Raises an error if the animation cannot be played.
---@param component string|hash|url Shared Character component URL, for example "#model".
---@param animation string|hash Animation ID from the character model.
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

--- Equip clothing that uses the character's existing skeleton and pose.
--- The compiled resource must be included in the build and have a compatible skeleton.
--- Omit model or pass nil to remove clothing. Failed replacement keeps the previous item.
---@param component string|hash|url Shared Character component URL.
---@param slot "upper" Currently supported clothing slot.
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
