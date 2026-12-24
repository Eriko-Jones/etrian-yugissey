-- Patch Up (relic)
-- Each time TP Counters are removed from cards you control: Gain 50 LP for
-- each TP Counter removed.
--
-- Runs in every duel while the player owns this relic (the player is 0).
--
-- How it notices TP being removed: the duel engine only tells a card itself
-- when counters come off it, so a relic can't listen for that directly (the
-- same thing broke The City of Etria's first version). Instead, this script
-- keeps a note of how many TP Counters each of your cards has, and checks
-- it again every time the game state settles (EVENT_ADJUST, which the engine
-- sends after almost everything that happens). If a card now has fewer than
-- before, the difference was removed.

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
local LP_PER_COUNTER = 25

-- Field ID -> TP Counters on that card at the last check. A field ID is a
-- number a card keeps while it stays on the field: a card that leaves takes
-- its counters with it, which is not "removing" them, so it isn't counted.
local last_seen = {}

local function check_for_removed_tp(e)
	local now = {}
	local removed = 0
	local yours = Duel.GetMatchingGroup(nil, 0, LOCATION_ONFIELD, 0, nil)
	for card in yours:Iter() do
		local id = card:GetFieldID()
		local count = card:GetCounter(COUNTER_TP)
		now[id] = count
		local before = last_seen[id]
		-- A card turned face-down loses its counters by rule, not because
		-- you removed them, so that doesn't count either.
		if before and count < before and card:IsFaceup() then
			removed = removed + (before - count)
		end
	end
	-- Saved before gaining LP: gaining LP makes the engine check again, and
	-- by then the note must already be up to date.
	last_seen = now
	if removed > 0 then
		-- Duel.Recover also flashes the relic by itself.
		Relic.Show()
		Duel.Recover(0, removed * LP_PER_COUNTER, REASON_EFFECT)
	end
end

local e = Effect.GlobalEffect()
e:SetType(EFFECT_TYPE_FIELD | EFFECT_TYPE_CONTINUOUS)
e:SetCode(EVENT_ADJUST)
e:SetOperation(check_for_removed_tp)
Duel.RegisterEffect(e, 0)