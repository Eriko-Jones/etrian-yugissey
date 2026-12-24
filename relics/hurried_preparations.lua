-- Hurried Preparations (relic)
-- At the start of the Duel: Add 1 random "Labyrinth Explorer" monster and 1
-- random Spell/Trap that mentions "Labyrinth Explorer" from your Deck to your
-- hand.
--
-- Runs in every duel while the player owns this relic (the player is 0).

-- The "Labyrinth Explorer" archetype code: must match the one the mod gives
-- the archetype (Archetypes > "New archetype..." in the Mod Maker).
local SET_LABYRINTH_EXPLORER = 0xe0f

local function explorer_monster(c)
	return c:IsMonster() and c:IsSetCard(SET_LABYRINTH_EXPLORER) and c:IsAbleToHand()
end

-- "Mentions it": the card's script lists the archetype (s.listed_series), as
-- every Labyrinth Explorer support card does. Spells and Traps with
-- "Labyrinth Explorer" in their name count too.
local function explorer_spell_trap(c)
	return c:IsSpellTrap()
		and (c:IsSetCard(SET_LABYRINTH_EXPLORER) or c:ListsArchetype(SET_LABYRINTH_EXPLORER))
		and c:IsAbleToHand()
end

-- EVENT_STARTUP: at the start of the duel, before the opening hands are
-- drawn. The added cards are extra: the opening hand is still drawn in full.
local e = Effect.GlobalEffect()
e:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
e:SetCode(EVENT_STARTUP)
e:SetOperation(function(e)
	e:Reset()
	local added = Group.CreateGroup()
	-- Each is picked at random, and each is skipped on its own if the Deck
	-- has none of that kind.
	for _, filter in ipairs({explorer_monster, explorer_spell_trap}) do
		local g = Duel.GetMatchingGroup(filter, 0, LOCATION_DECK, 0, nil)
		if #g > 0 then added:Merge(g:RandomSelect(0, 1)) end
	end
	if #added == 0 then return end
	Relic.Show()
	Duel.SendtoHand(added, nil, REASON_EFFECT)
	Duel.ShuffleDeck(0)
end)
Duel.RegisterEffect(e, 0)