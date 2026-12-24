-- Even in Rogue Duelist, FOE! (shadow relic)
-- At the start of your opponent's first Main Phase: Special Summon 1 "FOE" to
-- their field. During your End Phase, if your opponent controls "FOE": Take
-- 1000 damage.
--
-- Runs in every duel while the player owns this relic (the player is 0, the
-- opponent is 1).

-- FOE's card ID in your mod.
-- A wrong ID finds nothing, and the relic does nothing.
local FOE_ID = 201000017
local END_PHASE_DAMAGE = 1000

-- 1. "At the start of your opponent's first Main Phase: Special Summon 1 FOE
-- to their field." FOE isn't in any Deck: it is made fresh, owned by you.
-- Being yours, it goes to your GY when destroyed, so its "if this card is
-- destroyed" reward (TP Counters, then a Special Summon) is yours.
local summoned_already = false
local arrive = Effect.GlobalEffect()
arrive:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
arrive:SetCode(EVENT_PHASE_START | PHASE_MAIN1)
arrive:SetCondition(function()
	return not summoned_already and Duel.GetTurnPlayer() == 1
end)
arrive:SetOperation(function(e)
	-- Only their first Main Phase: if there is no room then, it doesn't wait.
	summoned_already = true
	e:Reset()
	if Duel.GetLocationCount(1, LOCATION_MZONE, 0) <= 0 then return end
	Relic.Show()
	local foe = Duel.CreateToken(0, FOE_ID)
	-- Special Summoned by you (0) to the opponent's field (1), face-up
	-- Attack Position. true: ignoring its Summoning conditions, since FOE
	-- normally needs 2 Tributes and can't be Summoned any other way.
	Duel.SpecialSummon(foe, 0, 0, 1, true, false, POS_FACEUP_ATTACK)
end)
Duel.RegisterEffect(arrive, 0)

-- 2. "During your End Phase, if your opponent controls FOE: Take 1500
-- damage." Once per End Phase.
local function their_foe(c)
	return c:IsFaceup() and c:IsCode(FOE_ID)
end

local toll = Effect.GlobalEffect()
toll:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
toll:SetCode(EVENT_PHASE | PHASE_END)
toll:SetCountLimit(1)
toll:SetCondition(function()
	return Duel.GetTurnPlayer() == 0
		and Duel.IsExistingMatchingCard(their_foe, 0, 0, LOCATION_MZONE, 1, nil)
end)
toll:SetOperation(function()
	-- Duel.Damage flashes the relic by itself.
	Duel.Damage(0, END_PHASE_DAMAGE, REASON_EFFECT)
end)
Duel.RegisterEffect(toll, 0)