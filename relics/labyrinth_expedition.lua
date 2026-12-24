-- Labyrinth Expedition (relic)
-- "Labyrinth Explorer" monsters you control gain 100 ATK/DEF for each other
-- "Labyrinth Explorer" monster you control.
--
-- Runs in every duel while the player owns this relic (the player is 0).
-- The blocks' "for each" counts every monster you control, the one gaining
-- the ATK included, and can't be limited to an archetype, so this is Lua.

-- The "Labyrinth Explorer" archetype code: must match the one the mod gives
-- the archetype (Archetypes > "New archetype..." in the Mod Maker).
local SET_LABYRINTH_EXPLORER = 0xe0f
local GAIN_PER_EXPLORER = 100

-- A face-down monster's archetype is hidden, so only face-up ones count and
-- only face-up ones gain.
local function is_explorer(c)
	return c:IsFaceup() and c:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- A value function: the engine asks it again whenever the ATK/DEF is needed,
-- so the gain follows the field as Explorers come and go.
-- c: the monster gaining. The last argument of the count (c) leaves it out:
-- "each OTHER Labyrinth Explorer".
local function gain(e, c)
	return Duel.GetMatchingGroupCount(is_explorer, 0, LOCATION_MZONE, 0, c) * GAIN_PER_EXPLORER
end

-- (LOCATION_MZONE, 0): the monsters you control.
local atk = Effect.GlobalEffect()
atk:SetType(EFFECT_TYPE_FIELD)
atk:SetCode(EFFECT_UPDATE_ATTACK)
atk:SetTargetRange(LOCATION_MZONE, 0)
atk:SetTarget(function(e, c) return is_explorer(c) end)
atk:SetValue(gain)
Duel.RegisterEffect(atk, 0)

local def = atk:Clone()
def:SetCode(EFFECT_UPDATE_DEFENSE)
Duel.RegisterEffect(def, 0)