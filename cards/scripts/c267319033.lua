-- Labyrinth Explorer - War Magus
-- Fusion Monster
-- 2 "Labyrinth Explorer" monsters, including a Spellcaster
-- If this card is Summoned or flipped face-up: Place 6 TP Counters on this
-- card (max. 6). Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counters from this card; gain 200 LP for each "Labyrinth
--   Explorer" monster you control.
-- ● Remove 2 TP Counters from this card; inflict 300 damage to your opponent
--   for each "Labyrinth Explorer" monster you control.
-- Other "Labyrinth Explorer" monsters you control gain 500 ATK.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 6

local COST_HEAL = 2
local COST_BLAST = 2
local LP_PER_EXPLORER = 200
local DAMAGE_PER_EXPLORER = 300
local AURA_ATK = 500

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_HEAL = 1
local CHOICE_BLAST = 2

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.material_setcode = SET_LABYRINTH_EXPLORER
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    -- A Fusion Monster: it must be Fusion Summoned before it can be
    -- Special Summoned from the GY or banishment.
    card:EnableReviveLimit()
    -- "2 Labyrinth Explorers, including a Spellcaster" is the same as
    -- "1 Spellcaster Labyrinth Explorer + 1 Labyrinth Explorer", in either
    -- order. true, true: Fusion Substitutes allowed, usual Fusion cards work.
    Fusion.AddProcMix(card, true, true, s.spellcaster_explorer, s.any_explorer)

    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 6 TP Counters."
    -- Forced. A Fusion Summon is a Special Summon, so it counts. EVENT_FLIP
    -- covers Flip Summons too, so that event is left out.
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
    -- One effect, one count limit: both choices share the once per turn.
    local cast = Effect.CreateEffect(card)
    cast:SetDescription(aux.Stringid(id, 1))
    cast:SetType(EFFECT_TYPE_IGNITION)
    cast:SetRange(LOCATION_MZONE)
    cast:SetCountLimit(1)
    cast:SetCost(s.cast_cost)
    cast:SetTarget(s.cast_target)
    cast:SetOperation(s.cast_operation)
    card:RegisterEffect(cast)

    -- 3. "Other Labyrinth Explorer monsters you control gain 500 ATK." A
    -- continuous FIELD effect: it only applies while this card is face-up on
    -- your field (official cards write "while you control this face-up card"
    -- simply as this). (LOCATION_MZONE, 0): the monsters you control.
    local aura = Effect.CreateEffect(card)
    aura:SetType(EFFECT_TYPE_FIELD)
    aura:SetCode(EFFECT_UPDATE_ATTACK)
    aura:SetRange(LOCATION_MZONE)
    aura:SetTargetRange(LOCATION_MZONE, 0)
    aura:SetTarget(s.aura_target)
    aura:SetValue(AURA_ATK)
    card:RegisterEffect(aura)
end

-- e: the boost. card: a monster it might apply to. Not the War Magus itself.
function s.aura_target(e, card)
    return card ~= e:GetHandler() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- Fusion material filters. The extra arguments let the engine check a
-- monster as it would be used for this Fusion (for Fusion Substitutes, or a
-- monster that counts as another Type while used as material).
function s.spellcaster_explorer(card, fusion, summon_type, tp)
    return card:IsRace(RACE_SPELLCASTER, fusion, summon_type, tp)
        and card:IsSetCard(SET_LABYRINTH_EXPLORER, fusion, summon_type, tp)
end

function s.any_explorer(card, fusion, summon_type, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER, fusion, summon_type, tp)
end

function s.charge_target(e, tp, eg, ep, ev, re, r, rp, chk)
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

-- A face-up Explorer you control: the War Magus counts itself.
function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

local function explorers_you_control(tp)
    return Duel.GetMatchingGroupCount(s.is_labyrinth_explorer, tp, LOCATION_MZONE, 0, nil)
end

-- The choice is made in the cost, because it decides what the effect is.
-- SetLabel keeps it for the target and operation.
function s.cast_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local heal_ok = itself:IsCanRemoveCounter(tp, COUNTER_TP, COST_HEAL, REASON_COST)
    local blast_ok = itself:IsCanRemoveCounter(tp, COUNTER_TP, COST_BLAST, REASON_COST)
    if chk == 0 then return heal_ok or blast_ok end

    local choice = Duel.SelectEffect(tp,
        {heal_ok, aux.Stringid(id, 2)},
        {blast_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    if choice == CHOICE_HEAL then
        e:SetCategory(CATEGORY_RECOVER)
        itself:RemoveCounter(tp, COUNTER_TP, COST_HEAL, REASON_COST)
    else
        e:SetCategory(CATEGORY_DAMAGE)
        itself:RemoveCounter(tp, COUNTER_TP, COST_BLAST, REASON_COST)
    end
end

-- The amount shown when it is activated is a forecast: the count is made
-- again when the effect resolves, as official "for each" cards do.
function s.cast_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    local count = explorers_you_control(tp)
    if e:GetLabel() == CHOICE_HEAL then
        Duel.SetOperationInfo(0, CATEGORY_RECOVER, nil, 0, tp, count * LP_PER_EXPLORER)
    else
        Duel.SetOperationInfo(0, CATEGORY_DAMAGE, nil, 0, 1 - tp, count * DAMAGE_PER_EXPLORER)
    end
end

-- Counts your face-up Explorers as it resolves. It happens even if the War
-- Magus has left the field by then (it just isn't counted any more).
function s.cast_operation(e, tp, eg, ep, ev, re, r, rp)
    local count = explorers_you_control(tp)
    if count == 0 then return end
    if e:GetLabel() == CHOICE_HEAL then
        Duel.Recover(tp, count * LP_PER_EXPLORER, REASON_EFFECT)
    else
        Duel.Damage(1 - tp, count * DAMAGE_PER_EXPLORER, REASON_EFFECT)
    end
end