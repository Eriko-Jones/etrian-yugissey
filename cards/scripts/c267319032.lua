-- Labyrinth Explorer - Gunner
-- Fusion Monster
-- 2 "Labyrinth Explorer" monsters
-- If this card is Summoned or flipped face-up: Place 5 TP Counters on this
-- card (max. 5). Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counters from this card; halve its ATK until the End Phase,
--   and it can attack your opponent directly this turn.
-- ● Remove 3 TP Counters from this card; halve its ATK until the end of your
--   opponent's next turn, then during your next Standby Phase: Look at your
--   opponent's hand and Deck, and send 1 card from each to the GY. This card
--   must remain face-up on the field to resolve this effect. You can only
--   activate this effect of "Labyrinth Explorer - Gunner" once per turn.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- Set on an Explorer once its Summon counters are placed. The City of Etria
-- reads it: same number in every script that uses it.
local FLAG_TP_CHARGED = 0x1f00001
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f
local COUNTERS_ON_SUMMON = 5

local COST_SNIPE = 2
local COST_AMBUSH = 3

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_SNIPE = 1
local CHOICE_AMBUSH = 2

s.listed_series = {SET_LABYRINTH_EXPLORER}
s.material_setcode = SET_LABYRINTH_EXPLORER
s.counter_place_list = {COUNTER_TP}

function s.initial_effect(card)
    -- A Fusion Monster: it must be Fusion Summoned before it can be
    -- Special Summoned from the GY or banishment.
    card:EnableReviveLimit()
    -- "2 Labyrinth Explorer monsters". true, true: Fusion Substitutes
    -- allowed, and it can be Summoned with the usual Fusion cards.
    Fusion.AddProcMixN(card, true, true, s.any_explorer, 2)

    card:EnableCounterPermit(COUNTER_TP)
    -- It can hold at most as many TP Counters as it gets when Summoned.
    card:SetCounterLimit(COUNTER_TP, COUNTERS_ON_SUMMON)

    -- 1. "If this card is Summoned or flipped face-up: Place 5 TP Counters."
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
    local shoot = Effect.CreateEffect(card)
    shoot:SetDescription(aux.Stringid(id, 1))
    shoot:SetType(EFFECT_TYPE_IGNITION)
    shoot:SetRange(LOCATION_MZONE)
    shoot:SetCountLimit(1)
    shoot:SetCost(s.shoot_cost)
    shoot:SetOperation(s.shoot_operation)
    card:RegisterEffect(shoot)
end

-- Fusion material filter. The extra arguments let the engine check a monster
-- as it would be used for this Fusion (for Fusion Substitutes).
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

local function can_pay(itself, tp, count)
    return itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST)
end

-- The direct attack only helps before the Battle Phase.
local function can_snipe(itself, tp)
    return Duel.GetCurrentPhase() == PHASE_MAIN1 and can_pay(itself, tp, COST_SNIPE)
end

-- "You can only activate this effect of Labyrinth Explorer - Gunner once per
-- turn": a flag on the player, so it covers every copy of the Gunner.
local function can_ambush(itself, tp)
    return Duel.GetFlagEffect(tp, id) == 0 and can_pay(itself, tp, COST_AMBUSH)
end

-- The choice is made in the cost, because it decides how many counters are
-- removed. SetLabel keeps it for the operation.
function s.shoot_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local snipe_ok = can_snipe(itself, tp)
    local ambush_ok = can_ambush(itself, tp)
    if chk == 0 then return snipe_ok or ambush_ok end

    local choice = Duel.SelectEffect(tp,
        {snipe_ok, aux.Stringid(id, 2)},
        {ambush_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    e:SetCategory(CATEGORY_ATKCHANGE)
    if choice == CHOICE_SNIPE then
        itself:RemoveCounter(tp, COUNTER_TP, COST_SNIPE, REASON_COST)
    else
        itself:RemoveCounter(tp, COUNTER_TP, COST_AMBUSH, REASON_COST)
        -- Used up on activation, even if the effect is negated.
        Duel.RegisterFlagEffect(tp, id, RESET_PHASE | PHASE_END, 0, 1)
    end
end

function s.shoot_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    if e:GetLabel() == CHOICE_SNIPE then
        s.snipe(e, itself)
    else
        s.ambush(e, tp, itself)
    end
end

-- Halves its ATK from now. SET_ATTACK_FINAL fixes the ATK at that number,
-- after every other change, as official "halve its ATK" cards do.
-- Rounded up, as the game rounds halves.
local function halve_attack(itself, reset)
    local halved = Effect.CreateEffect(itself)
    halved:SetType(EFFECT_TYPE_SINGLE)
    halved:SetCode(EFFECT_SET_ATTACK_FINAL)
    halved:SetValue(math.ceil(itself:GetAttack() / 2))
    halved:SetReset(RESET_EVENT | RESETS_STANDARD | reset)
    itself:RegisterEffect(halved)
end

-- "Halve its ATK until the End Phase, and it can attack directly this turn."
function s.snipe(e, itself)
    halve_attack(itself, RESET_PHASE | PHASE_END)
    local direct = Effect.CreateEffect(itself)
    direct:SetType(EFFECT_TYPE_SINGLE)
    direct:SetCode(EFFECT_DIRECT_ATTACK)
    direct:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END)
    itself:RegisterEffect(direct)
end

-- "Halve its ATK until the end of your opponent's next turn, then during
-- your next Standby Phase: look at their hand and Deck, send 1 from each."
-- This is used in your own turn, so the opponent's next End Phase is the end
-- of their next turn.
function s.ambush(e, tp, itself)
    halve_attack(itself, RESET_PHASE | PHASE_END | RESET_OPPO_TURN)

    -- The delayed part is placed on the Gunner itself, so it only happens if
    -- the Gunner is still face-up on the field: it goes away if the Gunner
    -- leaves the field or is turned face-down ("must remain face-up").
    -- CANNOT_DISABLE: negating the Gunner later doesn't cancel it.
    local strike = Effect.CreateEffect(itself)
    strike:SetDescription(aux.Stringid(id, 3))
    strike:SetType(EFFECT_TYPE_FIELD + EFFECT_TYPE_CONTINUOUS)
    strike:SetProperty(EFFECT_FLAG_CANNOT_DISABLE)
    strike:SetCode(EVENT_PHASE + PHASE_STANDBY)
    strike:SetRange(LOCATION_MZONE)
    strike:SetCountLimit(1)
    -- The turn it was set up: only a later Standby Phase of yours counts.
    strike:SetLabel(Duel.GetTurnCount())
    strike:SetCondition(s.strike_condition)
    strike:SetOperation(s.strike_operation)
    -- Gone after your next Standby Phase, or if the Gunner leaves the field.
    strike:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_STANDBY | RESET_SELF_TURN)
    itself:RegisterEffect(strike)
end

function s.strike_condition(e, tp, eg, ep, ev, re, r, rp)
    return Duel.GetTurnPlayer() == tp
        and Duel.GetTurnCount() > e:GetLabel()
        and e:GetHandler():IsFaceup()
end

-- Looks at the cards in one of the opponent's places and sends 1 to the GY.
-- Selecting from the group shows every card in it to you.
local function send_one(tp, location)
    local cards = Duel.GetFieldGroup(tp, 0, location)
    if #cards == 0 then return end
    Duel.ConfirmCards(tp, cards)
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_TOGRAVE)
    local chosen = cards:FilterSelect(tp, Card.IsAbleToGrave, 1, 1, nil)
    if #chosen > 0 then
        Duel.SendtoGrave(chosen, REASON_EFFECT)
    end
end

function s.strike_operation(e, tp, eg, ep, ev, re, r, rp)
    -- Shows both players which card's effect is happening.
    Duel.Hint(HINT_CARD, 0, id)
    send_one(tp, LOCATION_HAND)
    send_one(tp, LOCATION_DECK)
    -- They saw nothing of where their cards went, so both are shuffled.
    Duel.ShuffleHand(1 - tp)
    Duel.ShuffleDeck(1 - tp)
    e:Reset()
end