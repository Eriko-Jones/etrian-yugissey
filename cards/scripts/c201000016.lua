-- Lively Labyrinth Scouting
-- Normal Trap
-- Remove TP Counters from your field to activate 1 of these effects:
-- ● 2 TP Counters, then target 1 face-up monster you control; it gains
--   700 ATK/DEF until the end of this turn.
-- ● 4 TP Counters; return 1 other card you control and 1 card your opponent
--   controls to the hand.
-- ● 6 TP Counters; "Labyrinth Explorer" monsters you control cannot be
--   targeted or destroyed by your opponent's card effects this turn.
-- ● 8 TP Counters; Special Summon up to 2 "Labyrinth Explorer" monsters
--   from your hand and/or GY.
local s, id = GetID()

-- Shared by every card that uses TP Counters.
local COUNTER_TP = 0x1f0
-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

local COST_RALLY = 2
local COST_SWAP = 4
local COST_WARD = 6
local COST_REINFORCE = 8
local STAT_GAIN = 700
local MAX_REINFORCEMENTS = 2

-- The numbers SelectEffect gives back for each choice, in the order offered.
local CHOICE_RALLY = 1
local CHOICE_SWAP = 2
local CHOICE_WARD = 3
local CHOICE_REINFORCE = 4

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}
s.counter_list = {COUNTER_TP}

function s.initial_effect(card)
    -- The Trap's activation. The choice, its category and (for the first
    -- choice) the CARD_TARGET flag are all set in the cost.
    local scout = Effect.CreateEffect(card)
    scout:SetType(EFFECT_TYPE_ACTIVATE)
    scout:SetCode(EVENT_FREE_CHAIN)
    scout:SetCost(s.scout_cost)
    scout:SetTarget(s.scout_target)
    scout:SetOperation(s.scout_operation)
    card:RegisterEffect(scout)
end

-- Can this many TP Counters be removed from cards on your field? (1, 0):
-- your side of the field only. The player picks which cards they come off.
local function can_pay(tp, count)
    return Duel.IsCanRemoveCounter(tp, 1, 0, COUNTER_TP, count, REASON_COST)
end

function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

function s.reinforce_filter(card, e, tp)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
        and card:IsMonster()
        and card:IsCanBeSpecialSummoned(e, 0, tp, false, false)
end

-- How many monsters can be Summoned: up to 2, no more than the free zones,
-- and 1 under Blue-Eyes Spirit Dragon.
local function reinforce_room(tp)
    local room = math.min(MAX_REINFORCEMENTS, Duel.GetLocationCount(tp, LOCATION_MZONE))
    if Duel.IsPlayerAffectedByEffect(tp, CARD_BLUEEYES_SPIRIT) then
        room = math.min(room, 1)
    end
    return room
end

-- Each choice is only offered if it can be paid for and would do something.
-- itself: this Trap, which the swap can't return.
local function choices_available(e, tp, itself)
    local rally_ok = can_pay(tp, COST_RALLY)
        and Duel.IsExistingTarget(Card.IsFaceup, tp, LOCATION_MZONE, 0, 1, nil)
    local swap_ok = can_pay(tp, COST_SWAP)
        and Duel.IsExistingMatchingCard(Card.IsAbleToHand, tp, LOCATION_ONFIELD, 0, 1, itself)
        and Duel.IsExistingMatchingCard(Card.IsAbleToHand, tp, 0, LOCATION_ONFIELD, 1, nil)
    local ward_ok = can_pay(tp, COST_WARD)
    local reinforce_ok = can_pay(tp, COST_REINFORCE)
        and reinforce_room(tp) > 0
        and Duel.IsExistingMatchingCard(s.reinforce_filter, tp, LOCATION_HAND + LOCATION_GRAVE, 0, 1, nil, e, tp)
    return rally_ok, swap_ok, ward_ok, reinforce_ok
end

-- The choice is made in the cost, because it decides how many counters are
-- removed. SetLabel keeps it for the target and operation.
function s.scout_cost(e, tp, eg, ep, ev, re, r, rp, chk)
    local itself = e:GetHandler()
    local rally_ok, swap_ok, ward_ok, reinforce_ok = choices_available(e, tp, itself)
    if chk == 0 then return rally_ok or swap_ok or ward_ok or reinforce_ok end

    local choice = Duel.SelectEffect(tp,
        {rally_ok, aux.Stringid(id, 0)},
        {swap_ok, aux.Stringid(id, 1)},
        {ward_ok, aux.Stringid(id, 2)},
        {reinforce_ok, aux.Stringid(id, 3)})
    e:SetLabel(choice)

    local cost
    if choice == CHOICE_RALLY then
        cost = COST_RALLY
        e:SetCategory(CATEGORY_ATKCHANGE + CATEGORY_DEFCHANGE)
        e:SetProperty(EFFECT_FLAG_CARD_TARGET)
    elseif choice == CHOICE_SWAP then
        cost = COST_SWAP
        e:SetCategory(CATEGORY_TOHAND)
        e:SetProperty(0)
    elseif choice == CHOICE_WARD then
        cost = COST_WARD
        e:SetCategory(0)
        e:SetProperty(0)
    else
        cost = COST_REINFORCE
        e:SetCategory(CATEGORY_SPECIAL_SUMMON)
        e:SetProperty(0)
    end
    Duel.RemoveCounter(tp, 1, 0, COUNTER_TP, cost, REASON_COST)
end

-- chkc: the engine asks whether a card could be the rally's target.
-- The cost already checked chk 0.
function s.scout_target(e, tp, eg, ep, ev, re, r, rp, chk, chkc)
    if chkc then
        return chkc:IsLocation(LOCATION_MZONE) and chkc:IsControler(tp) and chkc:IsFaceup()
    end
    if chk == 0 then return true end

    local choice = e:GetLabel()
    if choice == CHOICE_RALLY then
        Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_FACEUP)
        Duel.SelectTarget(tp, Card.IsFaceup, tp, LOCATION_MZONE, 0, 1, 1, nil)
    elseif choice == CHOICE_SWAP then
        Duel.SetOperationInfo(0, CATEGORY_TOHAND, nil, 2, PLAYER_ALL, LOCATION_ONFIELD)
    elseif choice == CHOICE_REINFORCE then
        Duel.SetOperationInfo(0, CATEGORY_SPECIAL_SUMMON, nil, 1, tp, LOCATION_HAND + LOCATION_GRAVE)
    end
end

function s.scout_operation(e, tp, eg, ep, ev, re, r, rp)
    local choice = e:GetLabel()
    if choice == CHOICE_RALLY then
        s.rally(e)
    elseif choice == CHOICE_SWAP then
        s.swap(e, tp)
    elseif choice == CHOICE_WARD then
        s.ward(e, tp)
    else
        s.reinforce(e, tp)
    end
end

-- "It gains 700 ATK/DEF until the end of this turn." Also ends early if the
-- monster leaves the field or is flipped face-down.
function s.rally(e)
    local target = Duel.GetFirstTarget()
    if not (target:IsRelateToEffect(e) and target:IsFaceup()) then return end
    local atk_gain = Effect.CreateEffect(e:GetHandler())
    atk_gain:SetType(EFFECT_TYPE_SINGLE)
    atk_gain:SetCode(EFFECT_UPDATE_ATTACK)
    atk_gain:SetValue(STAT_GAIN)
    atk_gain:SetReset(RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END)
    target:RegisterEffect(atk_gain)

    local def_gain = atk_gain:Clone()
    def_gain:SetCode(EFFECT_UPDATE_DEFENSE)
    target:RegisterEffect(def_gain)
end

-- "Return 1 other card you control and 1 card your opponent controls to the
-- hand." Not targets: both are chosen when the effect resolves. "Other": this
-- Trap is still on the field while it resolves, but can't return itself.
-- If one side has nothing left by then, the other card still goes.
function s.swap(e, tp)
    local itself = e:GetHandler()
    local returning = Group.CreateGroup()

    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_RTOHAND)
    local yours = Duel.SelectMatchingCard(tp, Card.IsAbleToHand, tp, LOCATION_ONFIELD, 0, 1, 1, itself)
    returning:Merge(yours)

    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_RTOHAND)
    local theirs = Duel.SelectMatchingCard(tp, Card.IsAbleToHand, tp, 0, LOCATION_ONFIELD, 1, 1, nil)
    returning:Merge(theirs)

    if #returning == 0 then return end
    Duel.HintSelection(returning)
    Duel.SendtoHand(returning, nil, REASON_EFFECT)
end

-- "Labyrinth Explorer monsters you control cannot be targeted or destroyed by
-- your opponent's card effects this turn." A FIELD effect on you, so it also
-- covers Explorers that come to the field later this turn. Your own effects,
-- like the Ronin's End Phase upkeep, still work on them.
function s.ward(e, tp)
    local untargetable = Effect.CreateEffect(e:GetHandler())
    untargetable:SetType(EFFECT_TYPE_FIELD)
    untargetable:SetCode(EFFECT_CANNOT_BE_EFFECT_TARGET)
    untargetable:SetTargetRange(LOCATION_MZONE, 0)
    untargetable:SetTarget(s.ward_target)
    untargetable:SetValue(s.from_opponent)
    -- The player who activated it, for s.from_opponent.
    untargetable:SetLabel(tp)
    untargetable:SetReset(RESET_PHASE | PHASE_END)
    Duel.RegisterEffect(untargetable, tp)

    local indestructible = untargetable:Clone()
    indestructible:SetCode(EFFECT_INDESTRUCTABLE_EFFECT)
    Duel.RegisterEffect(indestructible, tp)

    -- Shows the protection as a reminder on the player's side of the screen.
    aux.RegisterClientHint(e:GetHandler(), nil, tp, 1, 0, aux.Stringid(id, 4), nil)
end

-- e: the protection. card: a monster it might cover.
function s.ward_target(e, card)
    return card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- A value function: the engine asks it for each effect that would target or
-- destroy a protected monster. re: that effect. rp: the player using it.
-- True means "blocked": only the opponent's effects are.
function s.from_opponent(e, re, rp)
    return rp ~= e:GetLabel()
end

-- "Special Summon up to 2 Labyrinth Explorer monsters from your hand and/or
-- GY." Not targets: chosen when the effect resolves. NecroValleyFilter: cards
-- in a GY under Necrovalley can't be chosen.
function s.reinforce(e, tp)
    local room = reinforce_room(tp)
    if room <= 0 then return end
    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_SPSUMMON)
    local chosen = Duel.SelectMatchingCard(tp, aux.NecroValleyFilter(s.reinforce_filter), tp,
        LOCATION_HAND + LOCATION_GRAVE, 0, 1, room, nil, e, tp)
    if #chosen == 0 then return end
    Duel.SpecialSummon(chosen, 0, tp, tp, false, false, POS_FACEUP)
end