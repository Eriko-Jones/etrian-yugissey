-- Explorer's Bond (relic)
-- Once per turn, you can Normal Summon 1 "Labyrinth Explorer" monster in
-- addition to your Normal Summon/Set. (You can only gain this effect once
-- per turn.)
--
-- Runs in every duel while the player owns this relic (the player is 0).
--
-- Uses the engine's own "extra Normal Summon" rule (EFFECT_EXTRA_SUMMON_COUNT),
-- the same one official cards with this text use. The engine gives exactly
-- one extra Normal Summon per turn, only for the cards the filter accepts, so
-- "once per turn" needs no counting of our own. It covers Tribute Summons too,
-- but not Normal Sets, since the text only says "Normal Summon".

-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

local function is_explorer(e, card)
	return card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

local extra = Effect.GlobalEffect()
extra:SetType(EFFECT_TYPE_FIELD)
extra:SetCode(EFFECT_EXTRA_SUMMON_COUNT)
-- Hand: ordinary Normal Summons. Monster Zone: lets a Gemini monster's
-- "Normal Summon again" use it too, as on the official cards.
extra:SetTargetRange(LOCATION_HAND | LOCATION_MZONE, 0)
extra:SetTarget(is_explorer)
Duel.RegisterEffect(extra, 0)

-- Shows the relic's picture when the second Normal Summon of the turn is an
-- Explorer, which is when the relic is what made it possible.
local function show_when_used(e, tp, eg)
	local summoned = eg:GetFirst()
	if summoned:IsSummonPlayer(0) and summoned:IsSetCard(SET_LABYRINTH_EXPLORER)
		and Duel.GetActivityCount(0, ACTIVITY_NORMALSUMMON) >= 2 then
		Relic.Show()
	end
end

local shown = Effect.GlobalEffect()
shown:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
shown:SetCode(EVENT_SUMMON_SUCCESS)
shown:SetOperation(show_when_used)
Duel.RegisterEffect(shown, 0)