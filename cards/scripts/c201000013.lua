-- The Rooster Inn
-- Continuous Spell
-- When this card is activated: You can target 1 "Labyrinth Explorer" monster
-- you control; place TP Counters on it, up to its max.
-- During your Standby Phase: Place 1 TP Counter on each "Labyrinth Explorer"
-- monster you control.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Marks an Explorer that has had TP Counters placed on it. Must match the
-- number in the Explorer scripts and The City of Etria.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_PER_STANDBY = 1
-- No Explorer holds more than this. Only stops the counting loop below
-- running forever if a card had no max at all.
local MOST_COUNTERS_CHECKED = 99

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    -- 1. "When this card is activated: You can target 1 Labyrinth Explorer
    -- monster you control; place TP Counters on it, up to its max."
    -- This is the card's activation. The target is optional, so the card can
    -- be activated with no Explorer at all; the category and CARD_TARGET flag
    -- are set in the target function only if the player picks a target.
    local rest = Effect.CreateEffect(card)
    rest:SetType(EFFECT_TYPE_ACTIVATE)
    rest:SetCode(EVENT_FREE_CHAIN)
    rest:SetTarget(s.rest_target)
    rest:SetOperation(s.rest_operation)
    card:RegisterEffect(rest)

    -- 2. "During your Standby Phase: Place 1 TP Counter on each Labyrinth
    -- Explorer monster you control." Forced (no "you can").
    local breakfast = Effect.CreateEffect(card)
    breakfast:SetDescription(aux.Stringid(id, 0))
    breakfast:SetCategory(CATEGORY_COUNTER)
    breakfast:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_F)
    breakfast:SetCode(EVENT_PHASE + PHASE_STANDBY)
    breakfast:SetRange(LOCATION_SZONE)
    breakfast:SetCountLimit(1)
    breakfast:SetCondition(s.breakfast_condition)
    breakfast:SetTarget(s.breakfast_target)
    breakfast:SetOperation(s.breakfast_operation)
    card:RegisterEffect(breakfast)
end

-- A face-up Explorer with room for at least one more TP Counter.
-- IsCanAddCounter respects each card's own max.
function s.has_room(card)
    return card:IsFaceup()
        and card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsCanAddCounter(COUNTER_TP, 1)
end

-- How many TP Counters still fit on a card. The engine has no call that
-- gives a card's max, so this counts up until one more would not fit.
local function room_for_counters(card)
    local room = 0
    while room < MOST_COUNTERS_CHECKED and card:IsCanAddCounter(COUNTER_TP, room + 1) do
        room = room + 1
    end
    return room
end

-- The label records whether a target was picked: 1 yes, 0 no.
local TARGET_PICKED = 1
local NO_TARGET = 0

-- chkc: the engine asks whether a card could be this effect's target.
function s.rest_target(e, tp, eg, ep, ev, re, r, rp, chk, chkc)
    if chkc then
        return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and s.has_room(chkc)
    end
    -- Can always be activated: the target is optional.
    if chk == 0 then return true end

    -- "You can": the player is asked, but only if there is something to target.
    if Duel.IsExistingTarget(s.has_room, tp, LOCATION_MZONE, 0, 1, nil)
        and Duel.SelectYesNo(tp, aux.Stringid(id, 1)) then
        e:SetCategory(CATEGORY_COUNTER)
        e:SetProperty(EFFECT_FLAG_CARD_TARGET)
        e:SetLabel(TARGET_PICKED)
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_FACEUP)
        local target = Duel.SelectTarget(tp, s.has_room, tp, LOCATION_MZONE, 0, 1, 1, nil)
        Duel.SetOperationInfo(0, CATEGORY_COUNTER, target, 1, 0, COUNTER_TP)
    else
        -- Cleared, in case an earlier activation of this copy had set them.
        e:SetCategory(0)
        e:SetProperty(0)
        e:SetLabel(NO_TARGET)
    end
end

-- Fills the target to its max, whatever it is: 3 for the Guardian, 6 for
-- the Alchemist, and so on.
function s.rest_operation(e, tp, eg, ep, ev, re, r, rp)
    if e:GetLabel() ~= TARGET_PICKED then return end
    local target = Duel.GetFirstTarget()
    if not (target:IsRelateToEffect(e) and target:IsFaceup()) then return end
    local room = room_for_counters(target)
    if room > 0 then
        target:AddCounter(COUNTER_TP, room)
        target:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    end
end

-- Your Standby Phase, and at least one Explorer has room. A full field of
-- Explorers doesn't trigger it.
function s.breakfast_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == tp
        and Duel.IsExistingMatchingCard(s.has_room, tp, LOCATION_MZONE, 0, 1, nil)
end

function s.breakfast_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    Duel.SetOperationInfo(0, CATEGORY_COUNTER, nil, COUNTERS_PER_STANDBY, 0, COUNTER_TP)
end

-- Explorers already at their max are skipped.
function s.breakfast_operation(e, tp, eg, ep, ev, re, r, rp)
    if not e:GetHandler():IsRelateToEffect(e) then return end
    local guests = Duel.GetMatchingGroup(s.has_room, tp, LOCATION_MZONE, 0, nil)
    for guest in guests:Iter() do
        guest:AddCounter(COUNTER_TP, COUNTERS_PER_STANDBY)
        guest:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    end
end