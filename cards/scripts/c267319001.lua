-- (Card name)
-- If this card is Summoned or flipped face-up: Place 4 TP Counters on this card.
-- Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counter from this card; it can make up to 3 attacks on
--   monsters this turn.
-- ● Remove 2 TP Counters from this card; it gains 300 ATK and inflicts
--   piercing battle damage until the End Phase.
local s, id = GetID()

-- TP Counters are a new counter type. Any ID the game doesn't already use
-- will do; give it a name in the mod's strings so it shows as "TP Counter".
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
local COUNTERS_ON_SUMMON = 4
local COST_EXTRA_ATTACK = 2
local COST_POWER_UP = 2
-- EXTRA_ATTACK_MONSTER counts attacks beyond the first: 1 makes 2 in total.
local EXTRA_ATTACKS_ON_MONSTERS = 2
local ATK_GAIN = 300

-- The numbers SelectEffect gives back for each choice.
local CHOICE_EXTRA_ATTACK = 1
local CHOICE_POWER_UP = 2

function s.initial_effect(card)
    -- This card can hold TP Counters.
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 4 TP Counters."
    -- No "you can", so it is a forced trigger. EVENT_FLIP covers a Flip Summon
    -- as well as being flipped by battle or an effect, so the Flip Summon
    -- event is left out: it would place the counters twice.
    local charge = Effect.CreateEffect(card)
    charge:SetDescription(aux.Stringid(id, 0))
    charge:SetCategory(CATEGORY_COUNTER)
    charge:SetType(EFFECT_TYPE_SINGLE + EFFECT_TYPE_TRIGGER_F)
    charge:SetCode(EVENT_SUMMON_SUCCESS)
    charge:SetTarget(s.charge_target)
    charge:SetOperation(s.charge_operation)
    card:RegisterEffect(charge)

    local charge_on_special = charge:Clone()
    charge_on_special:SetCode(EVENT_SPSUMMON_SUCCESS)
    card:RegisterEffect(charge_on_special)

    local charge_on_flip = charge:Clone()
    charge_on_flip:SetCode(EVENT_FLIP)
    card:RegisterEffect(charge_on_flip)

    -- 2. "Once per turn, you can activate one of the following effects."
    -- One effect with one count limit, so the two choices share the
    -- once per turn. IGNITION: activated in your Main Phase.
    local spend = Effect.CreateEffect(card)
    spend:SetDescription(aux.Stringid(id, 1))
    spend:SetCategory(CATEGORY_ATKCHANGE)
    spend:SetType(EFFECT_TYPE_IGNITION)
    spend:SetRange(LOCATION_MZONE)
    spend:SetCountLimit(1)
    spend:SetCost(s.spend_cost)
    spend:SetOperation(s.spend_operation)
    card:RegisterEffect(spend)
end

-- Lets cards that care about counters know this card places TP Counters.
s.counter_place_list = {COUNTER_TP}

function s.charge_target(e, tp, eg, ep, ev, re, r, rp, chk)
    -- A forced effect activates even if the counters can't be placed.
    if chk == 0 then return true end
    Duel.SetOperationInfo(0, CATEGORY_COUNTER, nil, COUNTERS_ON_SUMMON, 0, COUNTER_TP)
end

function s.charge_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    itself:AddCounter(COUNTER_TP, COUNTERS_ON_SUMMON)
    -- Marks it as charged, so the City's return can tell it from a
    -- monster still waiting for its counters.
    itself:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
end

-- The extra attacks only help before the Battle Phase.
local function can_use_extra_attack(itself, tp)
    return Duel.GetCurrentPhase() == PHASE_MAIN1
        and itself:IsCanRemoveCounter(tp, COUNTER_TP, COST_EXTRA_ATTACK, REASON_COST)
end

local function can_use_power_up(itself, tp)
    return itself:IsCanRemoveCounter(tp, COUNTER_TP, COST_POWER_UP, REASON_COST)
end

-- The choice is made in the cost, because which choice decides how many
-- counters are removed. The choice is kept with SetLabel for the operation.
function s.spend_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local extra_attack_ok = can_use_extra_attack(itself, tp)
    local power_up_ok = can_use_power_up(itself, tp)
    if chk == 0 then return extra_attack_ok or power_up_ok end

    -- Only the choices that can be paid for are offered.
    local choice = Duel.SelectEffect(tp,
        {extra_attack_ok, aux.Stringid(id, 2)},
        {power_up_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    if choice == CHOICE_EXTRA_ATTACK then
        itself:RemoveCounter(tp, COUNTER_TP, COST_EXTRA_ATTACK, REASON_COST)
    else
        itself:RemoveCounter(tp, COUNTER_TP, COST_POWER_UP, REASON_COST)
    end
end

function s.spend_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end

    if e:GetLabel() == CHOICE_EXTRA_ATTACK then
        s.grant_extra_attack(e, itself)
    else
        s.grant_power_up(e, itself)
    end
end

-- "It can make up to 2 attacks on monsters this turn."
function s.grant_extra_attack(e, itself)
    local extra_attack = Effect.CreateEffect(itself)
    extra_attack:SetType(EFFECT_TYPE_SINGLE)
    extra_attack:SetCode(EFFECT_EXTRA_ATTACK_MONSTER)
    extra_attack:SetValue(EXTRA_ATTACKS_ON_MONSTERS)
    -- Ends at the end of the turn, or if the card leaves or is flipped face-down.
    extra_attack:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END)
    itself:RegisterEffect(extra_attack)
end

-- "It gains 500 ATK and inflicts piercing battle damage until the End Phase."
function s.grant_power_up(e, itself)
    local atk_gain = Effect.CreateEffect(itself)
    atk_gain:SetType(EFFECT_TYPE_SINGLE)
    atk_gain:SetCode(EFFECT_UPDATE_ATTACK)
    atk_gain:SetValue(ATK_GAIN)
    atk_gain:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END)
    itself:RegisterEffect(atk_gain)

    local pierce = Effect.CreateEffect(itself)
    pierce:SetType(EFFECT_TYPE_SINGLE)
    pierce:SetCode(EFFECT_PIERCE)
    pierce:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END)
    itself:RegisterEffect(pierce)
end