-- Labyrinth Explorer - Dark Hunter
-- If this card is Summoned or flipped face-up: Place 4 TP Counters on this
-- card (max. 4). Once per turn, you can activate one of the following effects:
-- ● Remove 1 TP Counter from this card, then target 1 monster your opponent
--   controls; change its battle position.
-- ● Remove 3 TP Counters from this card, then target 1 face-up monster your
--   opponent controls; it cannot attack or change its battle position, and its
--   effects are negated, while you control this face-up card.
-- While you control this face-up card, monsters your opponent controls lose
-- 200 ATK/DEF during the Battle Phase.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 4

local COST_SHIFT = 1
local COST_BIND = 3
local BATTLE_PHASE_LOSS = -200

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_SHIFT = 1
local CHOICE_BIND = 2

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 4 TP Counters."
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
    -- One effect, one count limit: both choices share the once per turn.
    -- Both choices target, so the effect has the CARD_TARGET flag.
    local hunt = Effect.CreateEffect(card)
    hunt:SetDescription(aux.Stringid(id, 1))
    hunt:SetType(EFFECT_TYPE_IGNITION)
    hunt:SetProperty(EFFECT_FLAG_CARD_TARGET)
    hunt:SetRange(LOCATION_MZONE)
    hunt:SetCountLimit(1)
    hunt:SetCost(s.hunt_cost)
    hunt:SetTarget(s.hunt_target)
    hunt:SetOperation(s.hunt_operation)
    card:RegisterEffect(hunt)

    -- 3. "Monsters your opponent controls lose 200 ATK/DEF during the Battle
    -- Phase." A continuous FIELD effect on the opponent's monsters (target
    -- range 0, MZONE). It only applies while this card is face-up on the
    -- field, and the condition switches it on during the Battle Phase only.
    local dread = Effect.CreateEffect(card)
    dread:SetType(EFFECT_TYPE_FIELD)
    dread:SetCode(EFFECT_UPDATE_ATTACK)
    dread:SetRange(LOCATION_MZONE)
    dread:SetTargetRange(0, LOCATION_MZONE)
    dread:SetCondition(s.in_battle_phase)
    dread:SetValue(BATTLE_PHASE_LOSS)
    card:RegisterEffect(dread)

    local dread_def = dread:Clone()
    dread_def:SetCode(EFFECT_UPDATE_DEFENSE)
    card:RegisterEffect(dread_def)
end

-- From the start of the Battle Phase to its end, Damage Step included.
function s.in_battle_phase(e)
    local phase = Duel.GetCurrentPhase()
    return phase >= PHASE_BATTLE_START and phase <= PHASE_BATTLE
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

-- What each choice can target.
function s.shift_filter(card)
    return card:IsCanChangePosition()
end

function s.bind_filter(card)
    return card:IsFaceup()
end

local function filter_for(choice)
    if choice == CHOICE_SHIFT then return s.shift_filter end
    return s.bind_filter
end

local function can_pay(itself, tp, count)
    return itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST)
end

-- A choice is only offered if it can be paid for and has something to target.
local function can_use(e, itself, tp, choice, cost)
    return can_pay(itself, tp, cost)
        and Duel.IsExistingTarget(filter_for(choice), tp, 0, LOCATION_MZONE, 1, nil)
end

-- The choice is made in the cost, because it decides how many counters are
-- removed and what can be targeted. SetLabel keeps it for later.
function s.hunt_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local shift_ok = can_use(e, itself, tp, CHOICE_SHIFT, COST_SHIFT)
    local bind_ok = can_use(e, itself, tp, CHOICE_BIND, COST_BIND)
    if chk == 0 then return shift_ok or bind_ok end

    local choice = Duel.SelectEffect(tp,
        {shift_ok, aux.Stringid(id, 2)},
        {bind_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    if choice == CHOICE_SHIFT then
        e:SetCategory(CATEGORY_POSITION)
        itself:RemoveCounter(tp, COUNTER_TP, COST_SHIFT, REASON_COST)
    else
        e:SetCategory(CATEGORY_DISABLE)
        itself:RemoveCounter(tp, COUNTER_TP, COST_BIND, REASON_COST)
    end
end

-- chkc: the engine asks whether a card could be this effect's target, when
-- another card tries to change it. The cost already checked chk 0.
function s.hunt_target(e, tp, eg, ep, ev, re, r, rp, chk, chkc)
    local filter = filter_for(e:GetLabel())
    if chkc then
        return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(1 - tp) and filter(chkc)
    end
    if chk == 0 then return true end

    if e:GetLabel() == CHOICE_SHIFT then
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_POSCHANGE)
        local target = Duel.SelectTarget(tp, filter, tp, 0, LOCATION_MZONE, 1, 1, nil)
        Duel.SetOperationInfo(0, CATEGORY_POSITION, target, 1, 0, 0)
    else
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_NEGATE)
        local target = Duel.SelectTarget(tp, filter, tp, 0, LOCATION_MZONE, 1, 1, nil)
        Duel.SetOperationInfo(0, CATEGORY_DISABLE, target, 1, 0, 0)
    end
end

function s.hunt_operation(e, tp, eg, ep, ev, re, r, rp)
    local target = Duel.GetFirstTarget()
    -- The target must still be on the field and still the same card.
    if not target:IsRelateToEffect(e) then return end

    if e:GetLabel() == CHOICE_SHIFT then
        s.shift(target)
    else
        s.bind(e, tp, target)
    end
end

-- "Change its battle position." Face-up Attack becomes face-up Defense;
-- a Defense Position monster becomes face-up Attack, so a face-down monster
-- is flipped face-up, as with official cards like Book of Taiyou.
function s.shift(target)
    Duel.ChangePosition(target,
        POS_FACEUP_DEFENSE,   -- from face-up Attack
        POS_FACEDOWN_DEFENSE, -- from face-down Attack (can't normally happen)
        POS_FACEUP_ATTACK,    -- from face-up Defense
        POS_FACEUP_ATTACK)    -- from face-down Defense
end

-- "It cannot attack or change its battle position, and its effects are
-- negated, while you control this face-up card." The Dark Hunter records the monster as its card target.
-- The effects on the monster check that link every time: if the Dark Hunter
-- leaves the field, is flipped face-down or changes control, they stop.
function s.bind(e, tp, target)
    local itself = e:GetHandler()
    if not (target:IsFaceup() and itself:IsRelateToEffect(e) and itself:IsFaceup()) then
        return
    end
    itself:SetCardTarget(target)
    -- Effects of the monster already on the Chain are negated too.
    Duel.NegateRelatedChain(target, RESET_TURN_SET)

    local no_attack = Effect.CreateEffect(itself)
    no_attack:SetType(EFFECT_TYPE_SINGLE)
    no_attack:SetCode(EFFECT_CANNOT_ATTACK)
    no_attack:SetCondition(s.still_bound)
    -- The player who activated it: "while YOU control this face-up card".
    no_attack:SetLabel(tp)
    -- Ends for good if the monster leaves the field or is flipped face-down.
    no_attack:SetReset(RESET_EVENT | RESETS_STANDARD)
    target:RegisterEffect(no_attack)

    local negate = no_attack:Clone()
    negate:SetCode(EFFECT_DISABLE)
    target:RegisterEffect(negate)

    local negate_effects = no_attack:Clone()
    negate_effects:SetCode(EFFECT_DISABLE_EFFECT)
    negate_effects:SetValue(RESET_TURN_SET)
    target:RegisterEffect(negate_effects)

    -- Stops its controller changing its position themselves. Effects that
    -- change battle positions still can, as on official cards.
    local no_position_change = no_attack:Clone()
    no_position_change:SetCode(EFFECT_CANNOT_CHANGE_POSITION)
    target:RegisterEffect(no_position_change)
end

-- e:GetOwner() is the Dark Hunter; e:GetHandler() is the bound monster.
function s.still_bound(e)
    local hunter = e:GetOwner()
    return hunter:IsFaceup()
        and hunter:IsLocation(LOCATION_MZONE)
        and hunter:IsControler(e:GetLabel())
        and hunter:IsHasCardTarget(e:GetHandler())
end