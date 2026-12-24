-- Labyrinth Explorer - Ronin
-- Fusion Monster
-- 1 Warrior "Labyrinth Explorer" monster + 1 "Labyrinth Explorer" monster
-- If this card attacks a Defense Position monster, inflict piercing battle
-- damage.
-- If this card is Summoned or flipped face-up: Place 3 TP Counters on this
-- card (max. 3). Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counters from this card; its original ATK becomes 3200.
-- ● (Quick Effect): When your opponent activates a monster effect, you can
--   remove 1 TP Counter from this card; negate the activation, and if you do,
--   destroy that card.
-- During your End Phase: Remove 1 TP Counter from this card. If you can't,
-- destroy this card.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 4

local COST_FOCUS = 2
local COST_COUNTER = 1
local UPKEEP_COUNTERS = 1
local FOCUSED_BASE_ATK = 3200

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.material_setcode = SET_LABYRINTH_EXPLORER
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    -- A Fusion Monster: it must be Fusion Summoned before it can be
    -- Special Summoned from the GY or banishment.
    card:EnableReviveLimit()
    -- The materials, in either order. true, true: Fusion Substitute monsters
    -- may stand in for one, and it can be Summoned with the usual Fusion cards.
    Fusion.AddProcMix(card, true, true, s.warrior_explorer, s.any_explorer)

    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- "Inflict piercing battle damage." Always on while it is face-up.
    local pierce = Effect.CreateEffect(card)
    pierce:SetType(EFFECT_TYPE_SINGLE)
    pierce:SetCode(EFFECT_PIERCE)
    card:RegisterEffect(pierce)

    -- 1. "If this card is Summoned or flipped face-up: Place 3 TP Counters."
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

    -- 2 and 3. "Once per turn, you can activate one of the following."
    -- One choice is activated in your Main Phase and the other is a Quick
    -- Effect, so they must be two effects. They share the once per turn
    -- through a flag on this card, set when either is activated.

    -- 2. "Remove 2 TP Counters; its original ATK becomes 3200."
    local focus = Effect.CreateEffect(card)
    focus:SetDescription(aux.Stringid(id, 1))
    focus:SetCategory(CATEGORY_ATKCHANGE)
    focus:SetType(EFFECT_TYPE_IGNITION)
    focus:SetRange(LOCATION_MZONE)
    focus:SetCondition(s.focus_condition)
    focus:SetCost(s.focus_cost)
    focus:SetOperation(s.focus_operation)
    card:RegisterEffect(focus)

    -- 3. "(Quick Effect): When your opponent activates a monster effect ...
    -- negate the activation, and if you do, destroy that card."
    -- EVENT_CHAINING: an effect has just been activated. QUICK_O: optional,
    -- and usable in either player's turn. DAMAGE_STEP/DAMAGE_CAL: it can
    -- also answer effects activated during battle.
    local counterattack = Effect.CreateEffect(card)
    counterattack:SetDescription(aux.Stringid(id, 2))
    counterattack:SetCategory(CATEGORY_NEGATE + CATEGORY_DESTROY)
    counterattack:SetType(EFFECT_TYPE_QUICK_O)
    counterattack:SetProperty(EFFECT_FLAG_DAMAGE_STEP + EFFECT_FLAG_DAMAGE_CAL)
    counterattack:SetCode(EVENT_CHAINING)
    counterattack:SetRange(LOCATION_MZONE)
    counterattack:SetCondition(s.counterattack_condition)
    counterattack:SetCost(s.counterattack_cost)
    counterattack:SetTarget(s.counterattack_target)
    counterattack:SetOperation(s.counterattack_operation)
    card:RegisterEffect(counterattack)

    -- 4. "During your End Phase: Remove 1 TP Counter. If you can't, destroy
    -- this card." Forced.
    local upkeep = Effect.CreateEffect(card)
    upkeep:SetDescription(aux.Stringid(id, 3))
    upkeep:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_F)
    upkeep:SetCode(EVENT_PHASE + PHASE_END)
    upkeep:SetRange(LOCATION_MZONE)
    upkeep:SetCountLimit(1)
    upkeep:SetCondition(s.upkeep_condition)
    upkeep:SetTarget(s.upkeep_target)
    upkeep:SetOperation(s.upkeep_operation)
    card:RegisterEffect(upkeep)
end

-- Fusion material filters. The extra arguments let the engine check a
-- monster as it would be used for this Fusion (for Fusion Substitutes, or a
-- monster that counts as another Type while used as material).
function s.warrior_explorer(card, fusion, summon_type, tp)
    return card:IsRace(RACE_WARRIOR, fusion, summon_type, tp)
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

-- The shared once per turn. The flag wears off at the end of the turn, or if
-- the Ronin leaves the field or is flipped face-down.
local function used_this_turn(itself)
    return itself:GetFlagEffect(id) > 0
end

local function mark_used(itself)
    itself:RegisterFlagEffect(id, RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END, 0, 1)
end

-- Not offered if its original ATK is already 3200: it would change nothing.
function s.focus_condition(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    return not used_this_turn(itself)
        and itself:GetBaseAttack() ~= FOCUSED_BASE_ATK
end

function s.focus_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    if chk == 0 then
        return itself:IsCanRemoveCounter(tp, COUNTER_TP, COST_FOCUS, REASON_COST)
    end
    itself:RemoveCounter(tp, COUNTER_TP, COST_FOCUS, REASON_COST)
    mark_used(itself)
end

-- "Its original ATK becomes 3200." The text gives no end, so it lasts until
-- the Ronin leaves the field or is flipped face-down. ATK gains and losses
-- from other cards still apply on top of the new original ATK.
function s.focus_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    local new_base = Effect.CreateEffect(itself)
    new_base:SetType(EFFECT_TYPE_SINGLE)
    new_base:SetCode(EFFECT_SET_BASE_ATTACK)
    new_base:SetValue(FOCUSED_BASE_ATK)
    new_base:SetReset(RESET_EVENT | RESETS_STANDARD)
    itself:RegisterEffect(new_base)
end

-- rp: who activated the effect. re: the effect. ev: its Chain Link.
-- Not usable once the Ronin has been destroyed by battle and is about to
-- leave, or if that activation can't be negated.
function s.counterattack_condition(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    return rp == 1 - tp
        and re:IsMonsterEffect()
        and Duel.IsChainNegatable(ev)
        and not itself:IsStatus(STATUS_BATTLE_DESTROYED)
        and not used_this_turn(itself)
end

function s.counterattack_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    if chk == 0 then
        return itself:IsCanRemoveCounter(tp, COUNTER_TP, COST_COUNTER, REASON_COST)
    end
    itself:RemoveCounter(tp, COUNTER_TP, COST_COUNTER, REASON_COST)
    mark_used(itself)
end

-- eg: the card whose effect was activated.
function s.counterattack_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    Duel.SetOperationInfo(0, CATEGORY_NEGATE, eg, 1, 0, 0)
    local source = re:GetHandler()
    if source:IsDestructable() and source:IsRelateToEffect(re) then
        Duel.SetOperationInfo(0, CATEGORY_DESTROY, eg, 1, 0, 0)
    end
end

-- The card is only destroyed if the negation worked and the card is still
-- where it was when its effect was activated.
function s.counterattack_operation(e, tp, eg, ep, ev, re, r, rp)
    if Duel.NegateActivation(ev) and re:GetHandler():IsRelateToEffect(re) then
        Duel.Destroy(eg, REASON_EFFECT)
    end
end

function s.upkeep_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == tp
end

function s.upkeep_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    local itself = e:GetHandler()
    -- Only "possible": it is destroyed only if no counter can be removed.
    if not itself:IsCanRemoveCounter(tp, COUNTER_TP, UPKEEP_COUNTERS, REASON_EFFECT) then
        Duel.SetPossibleOperationInfo(0, CATEGORY_DESTROY, itself, 1, 0, 0)
    end
end

-- No choice: a counter is removed if there is one, and only a Ronin with no
-- counter left is destroyed.
function s.upkeep_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not itself:IsRelateToEffect(e) then return end
    if itself:IsCanRemoveCounter(tp, COUNTER_TP, UPKEEP_COUNTERS, REASON_EFFECT) then
        itself:RemoveCounter(tp, COUNTER_TP, UPKEEP_COUNTERS, REASON_EFFECT)
    else
        Duel.Destroy(itself, REASON_EFFECT)
    end
end