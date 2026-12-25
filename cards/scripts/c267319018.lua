-- Monsters Appeared!
-- Normal Trap
-- Special Summon as many "Mole Tokens" (Beast/EARTH/Level 3/ATK 1600/
-- DEF 1000) as possible (max. 4) to your opponent's field in Attack Position.
-- Until your opponent's next End Phase, each time a "Mole Token" is
-- destroyed by battle or card effect, except by this card's effect: Inflict
-- 300 damage to your opponent, then you can place 1 TP Counter on a monster
-- you control. During your opponent's next End Phase, destroy all "Mole
-- Tokens" on the field.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on a monster once TP Counters are placed on it. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

-- The Mole Token's card ID, and its stats (they must match its card data).
local TOKEN_MOLE = 267319011
local MOLE_ATK = 1600
local MOLE_DEF = 1000
local MOLE_LEVEL = 3
local MAX_MOLES = 4
local DAMAGE_PER_MOLE = 300

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}
s.listed_names = {TOKEN_MOLE}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    local ambush = Effect.CreateEffect(card)
    ambush:SetCategory(CATEGORY_SPECIAL_SUMMON + CATEGORY_TOKEN)
    ambush:SetType(EFFECT_TYPE_ACTIVATE)
    ambush:SetCode(EVENT_FREE_CHAIN)
    ambush:SetTarget(s.ambush_target)
    ambush:SetOperation(s.ambush_operation)
    card:RegisterEffect(ambush)
end

-- How many Mole Tokens go to the opponent's field: up to 5, no more than
-- their free zones, and 1 under Blue-Eyes Spirit Dragon (it limits the
-- player doing the Summoning).
local function mole_room(tp)
    local room = math.min(MAX_MOLES, Duel.GetLocationCount(1 - tp, LOCATION_MZONE, tp))
    if Duel.IsPlayerAffectedByEffect(tp, CARD_BLUEEYES_SPIRIT) then
        room = math.min(room, 1)
    end
    return room
end

-- Can you Special Summon a Mole Token to the opponent's field?
local function can_summon_mole(tp)
    return Duel.IsPlayerCanSpecialSummonMonster(tp, TOKEN_MOLE, 0, TYPES_TOKEN,
        MOLE_ATK, MOLE_DEF, MOLE_LEVEL, RACE_BEAST, ATTRIBUTE_EARTH,
        POS_FACEUP_ATTACK, 1 - tp)
end

function s.ambush_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return mole_room(tp) > 0 and can_summon_mole(tp) end
    Duel.SetOperationInfo(0, CATEGORY_TOKEN, nil, 1, 0, 0)
    Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, 0, 0)
end

function s.ambush_operation(e, tp, eg, ep, ev, re, r, rp)
    local room = mole_room(tp)
    if room > 0 and can_summon_mole(tp) then
        -- "As many as possible": every free zone, up to 5. No choice.
        for _ = 1, room do
            local mole = Duel.CreateToken(tp, TOKEN_MOLE)
            -- SummonStep: each one is placed now, all are Summoned together
            -- by SpecialSummonComplete. tp Summons it, to 1 - tp's field.
            Duel.SpecialSummonStep(mole, 0, tp, 1 - tp, false, false, POS_FACEUP_ATTACK)
        end
        Duel.SpecialSummonComplete()
    end
    -- The rest is set up even if no Token could be Summoned by now, since a
    -- Mole Token from another copy could still be on the field.
    s.watch_moles(e, tp)
end

-- Two effects registered on you, until your opponent's next End Phase: one
-- that pays out when a Mole Token is destroyed, and one that clears them at
-- that End Phase. Both stay after this Trap goes to the GY.
-- Activated in your turn, the Tokens stay through your opponent's whole
-- turn, so they can attack you. Activated in your opponent's turn, they are
-- cleared at the end of that same turn.
local UNTIL_OPPONENT_END_PHASE = RESET_PHASE | PHASE_END | RESET_OPPO_TURN
function s.watch_moles(e, tp)
    local itself = e:GetHandler()

    -- "Each time a Mole Token is destroyed": FIELD + CONTINUOUS, so it just
    -- happens, with no Chain. EVENT_DESTROYED covers battle and effects.
    local bounty = Effect.CreateEffect(itself)
    bounty:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
    bounty:SetCode(EVENT_DESTROYED)
    bounty:SetCondition(s.bounty_condition)
    bounty:SetOperation(s.bounty_operation)
    bounty:SetReset(UNTIL_OPPONENT_END_PHASE)
    Duel.RegisterEffect(bounty, tp)

    -- "During your opponent's next End Phase: destroy all Mole Tokens."
    local cleanup = Effect.CreateEffect(itself)
    cleanup:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
    cleanup:SetCode(EVENT_PHASE + PHASE_END)
    cleanup:SetCountLimit(1)
    cleanup:SetCondition(s.opponents_turn)
    -- The clean-up switches the bounty off first, so the Tokens it
    -- destroys don't pay out ("except by this card's effect").
    cleanup:SetLabelObject(bounty)
    cleanup:SetOperation(s.cleanup_operation)
    cleanup:SetReset(UNTIL_OPPONENT_END_PHASE)
    Duel.RegisterEffect(cleanup, tp)
end

-- Your own End Phase is skipped: only the opponent's clears the Tokens.
function s.opponents_turn(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == 1 - tp
end

-- A Mole Token that was just destroyed on the field by battle or an effect.
function s.destroyed_mole(card)
    return card:IsCode(TOKEN_MOLE)
        and card:IsPreviousLocation(LOCATION_MZONE)
        and card:IsReason(REASON_BATTLE + REASON_EFFECT)
end

function s.bounty_condition(e, tp, eg, ep, ev, re, r, rp)
    return eg:IsExists(s.destroyed_mole, 1, nil)
end

-- A face-up monster of yours with room for another TP Counter.
function s.has_room(card)
    return card:IsFaceup() and card:IsCanAddCounter(COUNTER_TP, 1)
end

-- Several Mole Tokens destroyed at once (Dark Hole) each count: 300 damage
-- and one chance at a TP Counter for every Token.
function s.bounty_operation(e, tp, eg, ep, ev, re, r, rp)
    local moles = eg:FilterCount(s.destroyed_mole, nil)
    -- Shows both players which card's effect is happening.
    Duel.Hint(HINT_CARD, 0, id)
    Duel.Damage(1 - tp, moles * DAMAGE_PER_MOLE, REASON_EFFECT)

    -- "Then you can place 1 TP Counter on a monster you control", once per
    -- Token. Optional each time.
    for _ = 1, moles do
        local candidates = Duel.GetMatchingGroup(s.has_room, tp, LOCATION_MZONE, 0, nil)
        if #candidates == 0 or not Duel.SelectYesNo(tp, aux.Stringid(id, 0)) then return end
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_COUNTER)
        local chosen = candidates:Select(tp, 1, 1, nil):GetFirst()
        chosen:AddCounter(COUNTER_TP, 1)
        -- Lets the City's return tell it has had counters.
        chosen:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    end
end

function s.cleanup_operation(e, tp, eg, ep, ev, re, r, rp)
    e:GetLabelObject():Reset()
    local moles = Duel.GetMatchingGroup(Card.IsCode, tp, LOCATION_MZONE, LOCATION_MZONE, nil, TOKEN_MOLE)
    if #moles > 0 then
        Duel.Hint(HINT_CARD, 0, id)
        Duel.Destroy(moles, REASON_EFFECT)
    end
    e:Reset()
end