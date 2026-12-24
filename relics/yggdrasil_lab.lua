-- Life in the Yggdrasil Labyrinth (fused relic)
-- "Labyrinth Explorer" monsters you control gain 800 ATK/DEF.
-- At the start of your opponent's first Main Phase: Special Summon 1 "FOE" to
-- their field.
-- Up to twice per turn, when you Normal Summon a "Labyrinth Explorer" monster,
-- or when a "Labyrinth Explorer" monster returns from the field to your hand
-- (or a "Labyrinth Explorer" Fusion Monster to your Extra Deck):
-- You can Special Summon 1 "Labyrinth Explorer" monster from your hand or Deck.
--
-- Runs in every duel while the player owns this relic (the player is 0, the
-- opponent is 1).

-- The "Labyrinth Explorer" archetype code: must match the one the mod gives
-- the archetype (Archetypes > "New archetype..." in the Mod Maker).
local SET_LABYRINTH_EXPLORER = 0xe0f
-- FOE's card ID in your mod.
local FOE_ID = 201000017
local STAT_GAIN = 800
local SUMMONS_PER_TURN = 2
-- The game's own "Use this effect?" question, as relics made of blocks ask it.
local ASK_USE_EFFECT = 94

local function is_explorer(c)
	return c:IsFaceup() and c:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- 1. "Labyrinth Explorer monsters you control gain 800 ATK/DEF."
-- (LOCATION_MZONE, 0): the monsters you control.
local atk = Effect.GlobalEffect()
atk:SetType(EFFECT_TYPE_FIELD)
atk:SetCode(EFFECT_UPDATE_ATTACK)
atk:SetTargetRange(LOCATION_MZONE, 0)
atk:SetTarget(function(e, c) return is_explorer(c) end)
atk:SetValue(STAT_GAIN)
Duel.RegisterEffect(atk, 0)

local def = atk:Clone()
def:SetCode(EFFECT_UPDATE_DEFENSE)
Duel.RegisterEffect(def, 0)

-- 2. "At the start of your opponent's first Main Phase: Special Summon 1 FOE
-- to their field." The same as the shadow relic: made fresh and owned by you,
-- so its "if destroyed" reward is yours.
local foe_arrived = false
local arrive = Effect.GlobalEffect()
arrive:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
arrive:SetCode(EVENT_PHASE_START | PHASE_MAIN1)
arrive:SetCondition(function()
	return not foe_arrived and Duel.GetTurnPlayer() == 1
end)
arrive:SetOperation(function(e)
	foe_arrived = true
	e:Reset()
	if Duel.GetLocationCount(1, LOCATION_MZONE, 0) <= 0 then return end
	Relic.Show()
	local foe = Duel.CreateToken(0, FOE_ID)
	-- true: ignoring its Summoning conditions (it normally needs 2 Tributes).
	Duel.SpecialSummon(foe, 0, 0, 1, true, false, POS_FACEUP_ATTACK)
end)
Duel.RegisterEffect(arrive, 0)

-- 3. The Special Summon, up to twice per turn, shared between both moments.
-- uses[turn number] = how many times it was used that turn.
local uses = {}

local function uses_left()
	return SUMMONS_PER_TURN - (uses[Duel.GetTurnCount()] or 0)
end

-- e: the relic's effect doing the Summon (the engine checks a Summon against
-- the effect that makes it).
local function can_be_summoned(c, e)
	return c:IsMonster() and c:IsSetCard(SET_LABYRINTH_EXPLORER)
		and c:IsCanBeSpecialSummoned(e, 0, 0, false, false)
end

local function can_call_ally(e)
	return uses_left() > 0
		and Duel.GetLocationCount(0, LOCATION_MZONE) > 0
		and Duel.IsExistingMatchingCard(can_be_summoned, 0, LOCATION_HAND + LOCATION_DECK, 0, 1, nil, e)
end

-- "You can": the player is asked. A "no" doesn't use up one of the two.
local function call_ally(e)
	if not Duel.SelectYesNo(0, ASK_USE_EFFECT) then return end
	local turn = Duel.GetTurnCount()
	uses[turn] = (uses[turn] or 0) + 1
	Relic.Show()
	Duel.Hint(HINT_SELECTMSG, 0, HINTMSG_SPSUMMON)
	local chosen = Duel.SelectMatchingCard(0, can_be_summoned, 0, LOCATION_HAND + LOCATION_DECK, 0, 1, 1, nil, e)
	if #chosen == 0 then return end
	Duel.SpecialSummon(chosen, 0, 0, 0, false, false, POS_FACEUP)
	-- If it came from the Deck, the Deck is shuffled, as after any search.
	Duel.ShuffleDeck(0)
end

-- "When you Normal Summon a Labyrinth Explorer monster." eg: the monster.
local function your_normal_summoned_explorer(c)
	return c:IsControler(0) and is_explorer(c)
end

local on_summon = Effect.GlobalEffect()
on_summon:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
on_summon:SetCode(EVENT_SUMMON_SUCCESS)
on_summon:SetCondition(function(e, tp, eg)
	return eg:IsExists(your_normal_summoned_explorer, 1, nil) and can_call_ally(e)
end)
on_summon:SetOperation(call_ally)
Duel.RegisterEffect(on_summon, 0)

-- "When a Labyrinth Explorer monster returns to your hand": from the field,
-- as with The City of Etria.
local function returned_explorer(c)
	return c:IsMonster() and c:IsSetCard(SET_LABYRINTH_EXPLORER)
		and c:IsControler(0) and c:IsLocation(LOCATION_HAND)
		and c:IsPreviousLocation(LOCATION_ONFIELD)
end

local on_return = Effect.GlobalEffect()
on_return:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
on_return:SetCode(EVENT_TO_HAND)
on_return:SetCondition(function(e, tp, eg)
	return eg:IsExists(returned_explorer, 1, nil) and can_call_ally(e)
end)
on_return:SetOperation(call_ally)
Duel.RegisterEffect(on_return, 0)

-- A Fusion "returned to the hand" goes to the Extra Deck instead, which the
-- engine reports as going to the Deck, not the hand. So Fusions are watched
-- separately: any "Labyrinth Explorer" Fusion that goes from your field back
-- to your Extra Deck. The engine doesn't say whether it was sent "to the hand"
-- or shuffled "into the Deck", so both count.
local function returned_fusion(c)
	return c:IsType(TYPE_FUSION) and c:IsSetCard(SET_LABYRINTH_EXPLORER)
		and c:IsControler(0) and c:IsLocation(LOCATION_EXTRA)
		and c:IsPreviousLocation(LOCATION_ONFIELD)
end

local on_fusion_return = Effect.GlobalEffect()
on_fusion_return:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
on_fusion_return:SetCode(EVENT_TO_DECK)
on_fusion_return:SetCondition(function(e, tp, eg)
	return eg:IsExists(returned_fusion, 1, nil) and can_call_ally(e)
end)
on_fusion_return:SetOperation(call_ally)
Duel.RegisterEffect(on_fusion_return, 0)