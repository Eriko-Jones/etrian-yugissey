-- Labyrinth Explorer - Medic
-- If this card is Summoned or flipped face-up: Place 6 TP Counters on this card.
-- Once per turn, you can activate one of the following effects:
-- ● Remove 1 TP Counter from this card; gain 500 LP.
-- ● Remove 2 TP Counters from this card; your "Labyrinth Explorer" monsters
--   gain 1000 DEF until the end of your opponent's next turn.
-- ● Remove 4 TP Counters from this card; Special Summon 1 "Labyrinth Explorer"
--   monster from your GY, except "Labyrinth Explorer - Medic".
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 6

local COST_HEAL = 1
local COST_FORTIFY = 2
local COST_REVIVE = 4
local LP_GAIN = 500
local DEF_GAIN = 1000

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_HEAL = 1
local CHOICE_FORTIFY = 2
local CHOICE_REVIVE = 3

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.listed_names = {id}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 5 TP Counters."
    -- Forced. EVENT_FLIP covers Flip Summons too, so that event is left out.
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
    -- One effect, one count limit: the three choices share the once per turn.
    -- Its category is set in the cost, once the choice is known.
    local treat = Effect.CreateEffect(card)
    treat:SetDescription(aux.Stringid(id, 1))
    treat:SetType(EFFECT_TYPE_IGNITION)
    treat:SetRange(LOCATION_MZONE)
    treat:SetCountLimit(1)
    treat:SetCost(s.treat_cost)
    treat:SetTarget(s.treat_target)
    treat:SetOperation(s.treat_operation)
    card:RegisterEffect(treat)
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

function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- A "Labyrinth Explorer" monster in the GY, other than a Medic, that can be
-- Special Summoned by this effect.
function s.revive_filter(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and not card:IsCode(id)
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
end

local function can_pay(itself, tp, count)
    return itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST)
end

-- Each choice is only offered if it can be paid for and would do something.
local function can_heal(itself, tp)
    return can_pay(itself, tp, COST_HEAL)
end

local function can_fortify(itself, tp)
    return can_pay(itself, tp, COST_FORTIFY)
        and Duel.IsExistingMatchingCard(s.is_labyrinth_explorer, tp, LOCATION_MZONE, 0, 1, nil)
end

local function can_revive(itself, e, tp)
    return can_pay(itself, tp, COST_REVIVE)
        and Duel.GetLocationCount(tp, LOCATION_MZONE) > 0
        and Duel.IsExistingMatchingCard(s.revive_filter, tp, LOCATION_GRAVE, 0, 1, nil, e, tp)
end

-- The choice is made in the cost, because it decides how many counters are
-- removed. SetLabel keeps it for the target and operation.
function s.treat_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local heal_ok = can_heal(itself, tp)
    local fortify_ok = can_fortify(itself, tp)
    local revive_ok = can_revive(itself, e, tp)
    if chk == 0 then return heal_ok or fortify_ok or revive_ok end

    local choice = Duel.SelectEffect(tp,
        {heal_ok, aux.Stringid(id, 2)},
        {fortify_ok, aux.Stringid(id, 3)},
        {revive_ok, aux.Stringid(id, 4)})
    e:SetLabel(choice)

    if choice == CHOICE_HEAL then
        e:SetCategory(CATEGORY_RECOVER)
        itself:RemoveCounter(tp, COUNTER_TP, COST_HEAL, REASON_COST)
    elseif choice == CHOICE_FORTIFY then
        e:SetCategory(CATEGORY_DEFCHANGE)
        itself:RemoveCounter(tp, COUNTER_TP, COST_FORTIFY, REASON_COST)
    else
        e:SetCategory(CATEGORY_SPECIAL_SUMMON)
        itself:RemoveCounter(tp, COUNTER_TP, COST_REVIVE, REASON_COST)
    end
end

-- The cost has already checked the choice can be used, so chk 0 just says yes.
-- SetOperationInfo tells the CPU and cards like Ash Blossom what is coming.
function s.treat_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    local choice = e:GetLabel()
    if choice == CHOICE_HEAL then
        Duel.SetTargetPlayer(tp)
        Duel.SetTargetParam(LP_GAIN)
        Duel.SetOperationInfo(0, CATEGORY_RECOVER, nil, 0, tp, LP_GAIN)
    elseif choice == CHOICE_REVIVE then
        Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_GRAVE)
    end
end

function s.treat_operation(e, tp, eg, ep, ev, re, r, rp)
    local choice = e:GetLabel()
    if choice == CHOICE_HEAL then
        s.heal(e, tp)
    elseif choice == CHOICE_FORTIFY then
        s.fortify(e, tp)
    else
        s.revive(e, tp)
    end
end

-- "Gain 500 LP." Not tied to the Medic being on the field when it resolves.
function s.heal(e, tp)
    local player, amount = Duel.GetChainInfo(0, CHAININFO_TARGET_PLAYER, CHAININFO_TARGET_PARAM)
    Duel.Recover(player, amount, REASON_EFFECT)
end

-- "Your Labyrinth Explorer monsters gain 1000 DEF until the end of your
-- opponent's next turn." Only the ones on the field when it resolves gain it,
-- as with "monsters you control" on official cards; ones Summoned later don't.
function s.fortify(e, tp)
    local explorers = Duel.GetMatchingGroup(s.is_labyrinth_explorer, tp, LOCATION_MZONE, 0, nil)
    for explorer in explorers:Iter() do
        local def_gain = Effect.CreateEffect(e:GetHandler())
        def_gain:SetType(EFFECT_TYPE_SINGLE)
        def_gain:SetCode(EFFECT_UPDATE_DEFENSE)
        def_gain:SetValue(DEF_GAIN)
        -- This is activated in your own turn, so the next End Phase that is
        -- the opponent's is the end of their next turn. Also ends early if the
        -- monster leaves the field or is flipped face-down.
        def_gain:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END | RESET_OPPO_TURN)
        explorer:RegisterEffect(def_gain)
    end
end

-- "Special Summon 1 Labyrinth Explorer monster from your GY, except Medic."
-- Not a target: the monster is chosen when the effect resolves.
function s.revive(e, tp)
    if Duel.GetLocationCount(tp, LOCATION_MZONE) <= 0 then return end
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    -- NecroValleyFilter: cards in a GY under Necrovalley can't be chosen.
    local chosen = Duel.SelectMatchingCard(tp, aux.NecroValleyFilter(s.revive_filter),
        tp, LOCATION_GRAVE, 0, 1, 1, nil, e, tp)
    if #chosen == 0 then return end
    Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
end