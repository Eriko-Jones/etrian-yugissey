-- Labyrinth Explorer - Alchemist
-- If this card is Summoned or flipped face-up: Place 6 TP Counters on this
-- card (max. 6). Once per turn: You can remove any number of TP Counters from
-- this card; inflict damage to your opponent equal to the number of counters
-- removed x 100. Once per turn, if your "Labyrinth Explorer" monster destroys
-- an opponent's monster by battle or card effect: Place 1 TP Counter on this
-- card. During your End Phase: Place 2 TP Counters on this card.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 6
local COUNTERS_ON_DESTROY = 1
local COUNTERS_IN_END_PHASE = 2
local DAMAGE_PER_COUNTER = 100

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 6 TP Counters."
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

    -- 2. "Remove any number of TP Counters; inflict 100 damage for each."
    local burn = Effect.CreateEffect(card)
    burn:SetDescription(aux.Stringid(id, 1))
    burn:SetCategory(CATEGORY_DAMAGE)
    burn:SetType(EFFECT_TYPE_IGNITION)
    burn:SetRange(LOCATION_MZONE)
    burn:SetCountLimit(1)
    burn:SetCost(s.burn_cost)
    burn:SetTarget(s.burn_target)
    burn:SetOperation(s.burn_operation)
    card:RegisterEffect(burn)

    -- 3. "Once per turn, if your Labyrinth Explorer destroys an opponent's
    -- monster by battle or card effect: Place 1 TP Counter." Forced (no
    -- "you can"). FIELD: it watches every card destroyed, not just itself.
    -- EVENT_DESTROYED covers destruction by battle as well as by effects.
    -- DELAY: an "if" trigger, so it can't miss its timing.
    local spoils = Effect.CreateEffect(card)
    spoils:SetDescription(aux.Stringid(id, 2))
    spoils:SetCategory(CATEGORY_COUNTER)
    spoils:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_F)
    spoils:SetProperty(EFFECT_FLAG_DELAY)
    spoils:SetCode(EVENT_DESTROYED)
    spoils:SetRange(LOCATION_MZONE)
    spoils:SetCountLimit(1)
    spoils:SetCondition(s.spoils_condition)
    spoils:SetTarget(s.spoils_target)
    spoils:SetOperation(s.spoils_operation)
    card:RegisterEffect(spoils)

    -- 4. "During your End Phase: Place 2 TP Counters." Forced.
    local brew = Effect.CreateEffect(card)
    brew:SetDescription(aux.Stringid(id, 3))
    brew:SetCategory(CATEGORY_COUNTER)
    brew:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_TRIGGER_F)
    brew:SetCode(EVENT_PHASE + PHASE_END)
    brew:SetRange(LOCATION_MZONE)
    brew:SetCountLimit(1)
    brew:SetCondition(s.brew_condition)
    brew:SetTarget(s.brew_target)
    brew:SetOperation(s.brew_operation)
    card:RegisterEffect(brew)
end

-- How many more TP Counters fit before the max.
local function room_for_counters(card)
    return COUNTERS_ON_SUMMON - card:GetCounter(COUNTER_TP)
end

-- Places as many of the counters as fit. AddCounter refuses a number that
-- would go over the max, so 2 on a card with room for 1 places 1, not 0.
local function add_counters_up_to(card, count)
    local placed = math.min(count, room_for_counters(card))
    if placed > 0 then
        card:AddCounter(COUNTER_TP, placed)
        -- Marks it as charged, so the City's return can tell it from a
        -- monster still waiting for its counters.
        card:RegisterFlagEffect(FLAG_TP_CHARGED, RESET_EVENT | RESETS_STANDARD, 0, 1)
    end
end

local function counter_target(count)
    return function(e, tp, eg, ep, ev, re, r, rp, chk)
        if chk == 0 then return true end
        Duel.SetOperationInfo(0, CATEGORY_COUNTER, nil, count, 0, COUNTER_TP)
    end
end

local function counter_operation(count)
    return function(e, tp, eg, ep, ev, re, r, rp)
        local itself = e:GetHandler()
        if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
        add_counters_up_to(itself, count)
    end
end

s.charge_target = counter_target(COUNTERS_ON_SUMMON)
s.charge_operation = counter_operation(COUNTERS_ON_SUMMON)
s.spoils_target = counter_target(COUNTERS_ON_DESTROY)
s.spoils_operation = counter_operation(COUNTERS_ON_DESTROY)
s.brew_target = counter_target(COUNTERS_IN_END_PHASE)
s.brew_operation = counter_operation(COUNTERS_IN_END_PHASE)

-- The player picks how many counters to remove, from 1 up to all of them.
function s.burn_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    if chk == 0 then
        return itself:IsCanRemoveCounter(tp, COUNTER_TP, 1, REASON_COST)
    end
    local choices = {}
    for count = 1, itself:GetCounter(COUNTER_TP) do
        if itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST) then
            table.insert(choices, count)
        end
    end
    local removed = Duel.AnnounceNumber(tp, table.unpack(choices))
    itself:RemoveCounter(tp, COUNTER_TP, removed, REASON_COST)
    -- Kept for the target, which works out the damage from it.
    e:SetLabel(removed)
end

function s.burn_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    local damage = e:GetLabel() * DAMAGE_PER_COUNTER
    Duel.SetTargetPlayer(1 - tp)
    Duel.SetTargetParam(damage)
    Duel.SetOperationInfo(0, CATEGORY_DAMAGE, nil, 0, 1 - tp, damage)
end

-- The damage happens even if the Alchemist has left the field by then.
function s.burn_operation(e, tp, eg, ep, ev, re, r, rp)
    local player, damage = Duel.GetChainInfo(0, CHAININFO_TARGET_PLAYER, CHAININFO_TARGET_PARAM)
    Duel.Damage(player, damage, REASON_EFFECT)
end

-- A face-up Labyrinth Explorer monster you control.
local function is_your_explorer(card, tp)
    return card and card:IsFaceup()
        and card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsControler(tp)
end

-- Was this card an opponent's monster destroyed by your Labyrinth Explorer?
-- By battle: the reason card is the monster that destroyed it.
-- By an effect: the effect must be a monster effect of a Labyrinth Explorer
-- you control. The checks use where the cards were before, so they still
-- work if the destroying monster has since left the field.
function s.destroyed_by_your_explorer(card, tp)
    if not (card:IsPreviousControler(1 - tp) and card:IsPreviousLocation(LOCATION_MZONE)) then
        return false
    end
    if card:IsReason(REASON_BATTLE) then
        return is_your_explorer(card:GetReasonCard(), tp)
    end
    local reason_effect = card:GetReasonEffect()
    if not (card:IsReason(REASON_EFFECT) and reason_effect) then return false end
    local source = reason_effect:GetHandler()
    return reason_effect:IsMonsterEffect()
        and source:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:GetReasonPlayer() == tp
end

-- It only triggers if a counter still fits, so a full Alchemist doesn't use
-- up the once per turn for nothing.
function s.spoils_condition(e, tp, eg, ep, ev, re, r, rp)
    return room_for_counters(e:GetHandler()) > 0
        and eg:IsExists(s.destroyed_by_your_explorer, 1, nil, tp)
end

function s.brew_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == tp
        and room_for_counters(e:GetHandler()) > 0
end