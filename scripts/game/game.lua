local GameInput = require("scripts.game_input.game_input")
local Character = require("scripts.character.character")
local BrainAI = require("scripts.character.brain.brain_ai")
local Camera = require("scripts.camera")
local set = require("scripts.tools.set")

---@class Game
---@field input GameInput
---@field char Character
---@field camera Camera
---@field units set<Character>
local Game = {}

---@param ids table<hash, hash> IDs returned by collectionfactory.create.
function Game:init(ids)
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
