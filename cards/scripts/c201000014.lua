-- Muster your Party!
-- Quick-Play Spell
-- You can only activate this card if your opponent controls more cards than
-- you do. Discard 2 cards; Special Summon up to 5 "Labyrinth Explorer"
-- monsters with different names from your hand and/or Deck. During the End
-- Phase: Return all face-up "Labyrinth Explorer" monsters you control to the
-- Deck. You cannot Summon, or activate cards or effects, the turn you
-- activate this card, except "Labyrinth Explorer" cards and cards that
-- mention it.
local s, id = GetID()

-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local DISCARD_COST = 2
local MAX_SUMMONS = 5

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}

function s.initial_effect(card)
    local muster = Effect.CreateEffect(card)
    muster:SetCategory(CATEGORY_SPECIAL_SUMMON)
    muster:SetType(EFFECT_TYPE_ACTIVATE)
    muster:SetCode(EVENT_FREE_CHAIN)
    muster:SetCondition(s.muster_condition)
    muster:SetCost(s.muster_cost)
    muster:SetTarget(s.muster_target)
    muster:SetOperation(s.muster_operation)
    card:RegisterEffect(muster)

    -- "You cannot Summon or activate ... the turn you activate this card"
    -- covers the whole turn, before this card too. These counters record
    -- whether a player has Summoned, or activated, anything that is NOT
    -- allowed this turn, so the card can't be used after doing so.
    Duel.AddCustomActivityCounter(id, ACTIVITY_SUMMON, s.allowed_card)
    Duel.AddCustomActivityCounter(id, ACTIVITY_SPSUMMON, s.allowed_card)
    Duel.AddCustomActivityCounter(id, ACTIVITY_FLIPSUMMON, s.allowed_card)
    Duel.AddCustomActivityCounter(id, ACTIVITY_CHAIN, s.allowed_activation)
end

-- A "Labyrinth Explorer" card, or a card that mentions the archetype
-- (s.listed_series in its script).
function s.is_party_card(card)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER) or card:ListsArchetype(SET_LABYRINTH_EXPLORER)
end

-- For the counters: true means "allowed", so it isn't counted.
function s.allowed_card(card)
    return s.is_party_card(card)
end

function s.allowed_activation(re, tp, chain_id)
    return s.is_party_card(re:GetHandler())
end

local function nothing_forbidden_this_turn(tp)
    return Duel.GetCustomActivityCount(id, tp, ACTIVITY_SUMMON) == 0
        and Duel.GetCustomActivityCount(id, tp, ACTIVITY_SPSUMMON) == 0
        and Duel.GetCustomActivityCount(id, tp, ACTIVITY_FLIPSUMMON) == 0
        and Duel.GetCustomActivityCount(id, tp, ACTIVITY_CHAIN) == 0
end

-- The cost: discard 2 cards, and accept the lock for the rest of the turn.
-- The lock is applied here, as official cards with this wording do, so it
-- still holds if this card's effect is negated.
function s.muster_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    if chk == 0 then
        return nothing_forbidden_this_turn(tp)
            and Duel.IsExistingMatchingCard(Card.IsDiscardable, tp, LOCATION_HAND, 0, DISCARD_COST, itself)
    end
    Duel.DiscardHand(tp, Card.IsDiscardable, DISCARD_COST, DISCARD_COST,
        REASON_COST + REASON_DISCARD, itself)
    s.apply_lock(e, tp)
end

-- What the lock blocks: any card that isn't a party card.
function s.not_party_card(e, card)
    return not s.is_party_card(card)
end

function s.not_party_activation(e, re, tp)
    return not s.is_party_card(re:GetHandler())
end

function s.apply_lock(e, tp)
    local itself = e:GetHandler()
    local blocked = {
        EFFECT_CANNOT_SUMMON,
        EFFECT_CANNOT_SPECIAL_SUMMON,
        EFFECT_CANNOT_FLIP_SUMMON,
    }
    for _, code in ipairs(blocked) do
        local lock = Effect.CreateEffect(itself)
        lock:SetType(EFFECT_TYPE_FIELD)
        -- PLAYER_TARGET: it applies to a player. OATH: it is part of the
        -- cost, so it stays even if this card is negated.
        lock:SetProperty(EFFECT_FLAG_PLAYER_TARGET + EFFECT_FLAG_OATH)
        lock:SetCode(code)
        -- (1, 0): you only.
        lock:SetTargetRange(1, 0)
        lock:SetTarget(s.not_party_card)
        lock:SetReset(RESET_PHASE | PHASE_END)
        Duel.RegisterEffect(lock, tp)
    end

    local no_activation = Effect.CreateEffect(itself)
    no_activation:SetType(EFFECT_TYPE_FIELD)
    no_activation:SetProperty(EFFECT_FLAG_PLAYER_TARGET + EFFECT_FLAG_OATH)
    no_activation:SetCode(EFFECT_CANNOT_ACTIVATE)
    no_activation:SetTargetRange(1, 0)
    no_activation:SetValue(s.not_party_activation)
    no_activation:SetReset(RESET_PHASE | PHASE_END)
    Duel.RegisterEffect(no_activation, tp)

    -- Shows the lock as a reminder on the player's side of the screen.
    aux.RegisterClientHint(itself, nil, tp, 1, 0, aux.Stringid(id, 1), nil)
end

-- How many monsters can be Summoned at once: up to 5, no more than the free
-- Monster Zones, and 1 under Blue-Eyes Spirit Dragon.
local function summon_room(tp)
    local room = math.min(MAX_SUMMONS, Duel.GetLocationCount(tp, LOCATION_MZONE))
    if Duel.IsPlayerAffectedByEffect(tp, CARD_BLUEEYES_SPIRIT) then
        room = math.min(room, 1)
    end
    return room
end

function s.summon_filter(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
end

-- "Only if your opponent controls more cards than you do." All cards on
-- the field, Spells and Traps included. This card isn't counted as yours
-- when it was Set on the field first: it is the card being activated.
function s.muster_condition(e, tp, eg, ep, ev, re, r, rp)
    local yours = Duel.GetMatchingGroupCount(nil, tp, LOCATION_ONFIELD, 0, e:GetHandler())
    local theirs = Duel.GetFieldGroupCount(tp, 0, LOCATION_ONFIELD)
    return theirs > yours
end

function s.muster_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return summon_room(tp) > 0
            and Duel.IsExistingMatchingCard(s.summon_filter, tp, LOCATION_HAND + LOCATION_DECK, 0, 1, nil, e, tp)
    end
    Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_HAND + LOCATION_DECK)
end

-- "Special Summon up to 5 with different names": the player picks 1 to 5
-- (fewer if zones run short), from the hand, the Deck, or both, no two with
-- the same name. aux.dncheck is the engine's "different names" check, and
-- SelectUnselectGroup lets the player pick and unpick until it passes.
function s.muster_operation(e, tp, eg, ep, ev, re, r, rp)
    local room = summon_room(tp)
    if room > 0 then
        local candidates = Duel.GetMatchingGroup(s.summon_filter, tp,
            LOCATION_HAND + LOCATION_DECK, 0, nil, e, tp)
        local chosen = aux.SelectUnselectGroup(candidates, e, tp, 1, room,
            aux.dncheck, 1, tp, HINTMSG_SPSUMMON)
        if #chosen > 0 then
            Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
        end
    end
    -- The return is set up whatever was Summoned, as the text does not make
    -- it depend on the Summon.
    s.plan_dismissal(e, tp)
end

-- "During the End Phase: Return all face-up Labyrinth Explorer monsters you
-- control to the Deck." The End Phase of this turn. Registered on the player,
-- so it happens even though this Spell is in the GY by then.
function s.plan_dismissal(e, tp)
    local dismiss = Effect.CreateEffect(e:GetHandler())
    dismiss:SetDescription(aux.Stringid(id, 0))
    -- FIELD + CONTINUOUS: it just happens, with no Chain to respond to.
    dismiss:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
    dismiss:SetCode(EVENT_PHASE + PHASE_END)
    dismiss:SetCountLimit(1)
    dismiss:SetOperation(s.dismiss_operation)
    -- Gone at the end of this turn either way.
    dismiss:SetReset(RESET_PHASE | PHASE_END)
    Duel.RegisterEffect(dismiss, tp)
end

-- A face-up Explorer: face-down ones stay on the field.
function s.dismiss_filter(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- Every face-up Explorer you control goes back, not only the ones this card
-- Summoned. Fusion Monsters go to the Extra Deck.
function s.dismiss_operation(e, tp, eg, ep, ev, re, r, rp)
    local party = Duel.GetMatchingGroup(s.dismiss_filter, tp, LOCATION_MZONE, 0, nil)
    if #party > 0 then
        -- Shows both players which card's effect is happening.
        Duel.Hint(HINT_CARD, 0, id)
        Duel.SendtoDeck(party, nil, SEQ_DECKSHUFFLE, REASON_EFFECT)
    end
    -- Done: it only happens once.
    e:Reset()
end