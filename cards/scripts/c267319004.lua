-- Labyrinth Explorer - Survivalist
-- If this card is Summoned or flipped face-up: Place 4 TP Counters on this
-- card (max. 4). Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counter from this card; roll a six-sided die and apply the
--   following effect depending on the result.
--   1 or 2: Destroy 1 monster your opponent controls.
--   3, 4 or 5: Destroy 1 Spell/Trap your opponent controls.
--   6: Destroy up to 2 cards your opponent controls.
-- ● Remove 4 TP Counters from this card; during your opponent's second
--   Standby Phase after this effect resolves: destroy all face-up monsters
--   your opponent controls. You can't activate this effect of "Labyrinth Explorer -
--   Survivalist" until your opponent's third End Phase after resolving.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 4

local COST_SCOUT = 2
local COST_TRAP = 4
local DICE_COUNT = 1
-- The highest roll for each result: 1-2 a monster, 3-5 a Spell/Trap, 6 any 2.
local MAX_ROLL_MONSTER = 2
local MAX_ROLL_SPELL_TRAP = 5
local MAX_CARDS_ON_SIX = 2
-- The trap goes off in the opponent's 2nd Standby Phase after it is set.
local STANDBY_PHASES_TO_WAIT = 2
-- The lockout ends at the opponent's 3rd End Phase after it is set.
local LOCKOUT_OPPONENT_END_PHASES = 3

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_SCOUT = 1
local CHOICE_TRAP = 2

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 3 TP Counters."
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
    local survive = Effect.CreateEffect(card)
    survive:SetDescription(aux.Stringid(id, 1))
    survive:SetType(EFFECT_TYPE_IGNITION)
    survive:SetRange(LOCATION_MZONE)
    survive:SetCountLimit(1)
    survive:SetCost(s.survive_cost)
    survive:SetTarget(s.survive_target)
    survive:SetOperation(s.survive_operation)
    card:RegisterEffect(survive)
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

function s.is_spell_trap(card)
    return card:IsSpellTrap()
end

local function can_pay(itself, tp, count)
    return itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST)
end

-- Offered if the opponent has at least one monster or Spell/Trap. The die can
-- still land on a kind they don't have, and then nothing is destroyed.
local function can_scout(itself, tp)
    return can_pay(itself, tp, COST_SCOUT)
        and (Duel.IsExistingMatchingCard(nil, tp, 0, LOCATION_MZONE, 1, nil)
            or Duel.IsExistingMatchingCard(s.is_spell_trap, tp, 0, LOCATION_ONFIELD, 1, nil))
end

-- The flag is set when the trap resolves and wears off at the opponent's 3rd
-- End Phase. It is the player's flag, not the card's, so it covers every
-- copy of Survivalist, as "this effect of [card name]" does.
local function can_set_trap(itself, tp)
    return can_pay(itself, tp, COST_TRAP)
        and Duel.GetFlagEffect(tp, id) == 0
end

-- The choice is made in the cost, because it decides how many counters are
-- removed. SetLabel keeps it for the target and operation.
function s.survive_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local scout_ok = can_scout(itself, tp)
    local trap_ok = can_set_trap(itself, tp)
    if chk == 0 then return scout_ok or trap_ok end

    local choice = Duel.SelectEffect(tp,
        {scout_ok, aux.Stringid(id, 2)},
        {trap_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    if choice == CHOICE_SCOUT then
        e:SetCategory(CATEGORY_DICE + CATEGORY_DESTROY)
        itself:RemoveCounter(tp, COUNTER_TP, COST_SCOUT, REASON_COST)
    else
        -- Nothing is destroyed when this resolves, so it has no category.
        e:SetCategory(0)
        itself:RemoveCounter(tp, COUNTER_TP, COST_TRAP, REASON_COST)
    end
end

function s.survive_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    if e:GetLabel() == CHOICE_SCOUT then
        Duel.SetOperationInfo(0, CATEGORY_DICE, nil, 0, tp, DICE_COUNT)
        Duel.SetPossibleOperationInfo(0, CATEGORY_DESTROY, nil, MAX_CARDS_ON_SIX, 1 - tp, LOCATION_ONFIELD)
    end
end

function s.survive_operation(e, tp, eg, ep, ev, re, r, rp)
    if e:GetLabel() == CHOICE_SCOUT then
        s.scout(e, tp)
    else
        s.set_trap(e, tp)
    end
end

-- "Roll a die. 1-2: destroy 1 monster. 3-5: destroy 1 Spell/Trap.
-- 6: destroy up to 2 cards." Not a target: the cards are chosen after the roll.
function s.scout(e, tp)
    local result = Duel.TossDice(tp, DICE_COUNT)
    -- filter nil means any card in that location.
    local filter, location, most = nil, LOCATION_ONFIELD, MAX_CARDS_ON_SIX
    if result <= MAX_ROLL_MONSTER then
        filter, location, most = nil, LOCATION_MZONE, 1
    elseif result <= MAX_ROLL_SPELL_TRAP then
        -- LOCATION_ONFIELD with IsSpellTrap also covers the Field Zone.
        filter, location, most = s.is_spell_trap, LOCATION_ONFIELD, 1
    end

    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_DESTROY)
    -- "Up to 2": the player picks 1 or 2.
    local chosen = Duel.SelectMatchingCard(tp, filter, tp, 0, location, 1, most, nil)
    if #chosen == 0 then return end
    Duel.HintSelection(chosen)
    Duel.Destroy(chosen, REASON_EFFECT)
end

-- "During your opponent's 2nd Standby Phase: destroy all their face-up monsters."
-- Registered on the player, not the card, so it still happens if
-- Survivalist has left the field by then.
function s.set_trap(e, tp)
    local trap = Effect.CreateEffect(e:GetHandler())
    trap:SetDescription(aux.Stringid(id, 3))
    -- FIELD + CONTINUOUS: it just happens, with no Chain to respond to.
    trap:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
    -- Happens during the Standby Phase, as "during the Standby Phase" does on
    -- official cards.
    trap:SetCode(EVENT_PHASE + PHASE_STANDBY)
    trap:SetCountLimit(1)
    -- The label counts the opponent's turns since the trap was set.
    trap:SetLabel(0)
    trap:SetCondition(s.trap_condition)
    trap:SetOperation(s.trap_operation)
    Duel.RegisterEffect(trap, tp)

    -- The lockout: wears off at the opponent's 3rd End Phase from now.
    Duel.RegisterFlagEffect(tp, id, RESET_PHASE | PHASE_END | RESET_OPPO_TURN, 0, LOCKOUT_OPPONENT_END_PHASES)
end

-- Only the opponent's turns count. Counting them, rather than working out a
-- turn number, keeps it right if a card skips or adds a turn.
function s.trap_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == 1 - tp
end

function s.trap_operation(e, tp, eg, ep, ev, re, r, rp)
    local opponent_turns = e:GetLabel() + 1
    e:SetLabel(opponent_turns)
    if opponent_turns < STANDBY_PHASES_TO_WAIT then return end

    -- Shows both players which card's effect is happening.
    Duel.Hint(HINT_CARD, 0, id)
    local their_monsters = Duel.GetMatchingGroup(Card.IsFaceup, tp, 0, LOCATION_MZONE, nil)
    Duel.Destroy(their_monsters, REASON_EFFECT)
    -- Done: remove the trap so it doesn't go off again.
    e:Reset()
end