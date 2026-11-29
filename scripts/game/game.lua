local GameInput = require("scripts.game_input.game_input")
local Character = require("scripts.character.character")
local BrainAI = require("scripts.character.brain.brain_ai")
local Camera = require("scripts.camera")
local Location = require("scripts.world.location.location")
local GLBHierarchy = require("scripts.tools.glb_hierarchy")
local GORegistry = require("scripts.tools.goregestry.goregistry")
local set = require("scripts.tools.set")

---@class Game
---@field id hash
---@field location Location
---@field input GameInput
---@field char Character
---@field camera Camera
---@field units set<Character>
local Game = {}

---@param ids table<hash, hash> IDs returned by collectionfactory.create.
function Game:init(ids)
    self.id = assert(ids[hash("/game")], "Game collection is missing /game")
    self.camera = Camera:init(assert(ids[hash("/camera")], "Game collection is missing /camera"))
    self.input = GameInput:create(self)
    self.units = set()


    local id = assert(ids[hash("/character")], "Game collection is missing /character")
    local brain = self.input:create_brain()
    self.char = Character:create(id, brain)

    id = assert(ids[hash("/npc_1")], "Game collection is missing /npc_1")
    brain = BrainAI:create()
    local unit = Character:create(id, brain)
    brain:set_order(OrderPatrol:create(go.get_position(id), vmath.vector3(-2, 0, 2)))

    self.units:add(self.char)
    self.units:add(unit)

    local location_id = GORegistry:get(self.id, "location")
    local scene_data, scene_error = sys.load_resource("/assets/locations/bar/bar.hierarchy.json")
    assert(scene_data, scene_error)
    local hierarchy = GLBHierarchy:from_json(scene_data)
    self.location = Location:create(location_id, hierarchy)

    -- Calculate initial visibility once; update explicitly when the camera changes.
    local component = msg.url(self.camera.camera_url)
    local camera_go = msg.url(component.socket, component.path, nil)
    go.update_world_transform(camera_go)
    local rotation = go.get_world_rotation(camera_go)
    local direction = vmath.rotate(rotation, vmath.vector3(0, 0, -1))
    self.location:update_visibility(direction)

    msg.post(".", "acquire_input_focus")
end

function Game:update(dt)
    for _, unit in ipairs(self.units) do
        unit:update(dt)
    end
end

function Game:on_input(action_id, action)
    self.input:on_input(action_id, action)
end

return Game
