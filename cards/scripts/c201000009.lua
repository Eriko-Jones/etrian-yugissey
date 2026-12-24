-- Labyrinth Explorer - Hexer
-- Fusion Monster
-- 2 "Labyrinth Explorer" monsters, including a Spellcaster
-- If this card is Summoned or flipped face-up: Place 6 TP Counters on this
-- card (max. 6). Once per turn, you can activate one of the following effects:
-- ● Remove 2 TP Counters from this card; change all monsters your opponent
--   controls to face-down Defense Position. They cannot change their battle
--   positions until the end of your opponent's next turn.
-- ● (Quick Effect): During your opponent's Battle Phase, when a monster
--   declares an attack, you can remove 2 TP Counters from this card; change
--   the attack target to another monster on the field.
-- ● (Quick Effect): When your opponent activates a Spell/Trap Card, you can
--   remove 2 TP Counters from this card; negate the activation, and if you do,
--   destroy it.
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
local COUNTERS_ON_SUMMON = 6

local COST_SHROUD = 2
local COST_REDIRECT = 2
local COST_DISPEL = 2
local UPKEEP_COUNTERS = 1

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

    -- 2-4. "Once per turn, you can activate one of the following."
    -- One choice is a Main Phase effect and two are Quick Effects, so they
    -- must be three effects. They share the once per turn through a flag on
    -- this card, set when any of them is activated.

    -- 2. "Change all monsters your opponent controls to face-down Defense.
    -- They cannot change their battle positions until the end of your
    -- opponent's next turn."
    local shroud = Effect.CreateEffect(card)
    shroud:SetDescription(aux.Stringid(id, 1))
    shroud:SetCategory(CATEGORY_POSITION)
    shroud:SetType(EFFECT_TYPE_IGNITION)
    shroud:SetRange(LOCATION_MZONE)
    shroud:SetCondition(s.not_used_this_turn)
    shroud:SetCost(s.cost_remove(COST_SHROUD))
    shroud:SetTarget(s.shroud_target)
    shroud:SetOperation(s.shroud_operation)
    card:RegisterEffect(shroud)

    -- 3. "During your opponent's Battle Phase, when a monster declares an
    -- attack: change the attack target." EVENT_ATTACK_ANNOUNCE is the moment
    -- an attack is declared.
    local redirect = Effect.CreateEffect(card)
    redirect:SetDescription(aux.Stringid(id, 2))
    redirect:SetType(EFFECT_TYPE_QUICK_O)
    redirect:SetCode(EVENT_ATTACK_ANNOUNCE)
    redirect:SetRange(LOCATION_MZONE)
    redirect:SetCondition(s.redirect_condition)
    redirect:SetCost(s.cost_remove(COST_REDIRECT))
    redirect:SetTarget(s.redirect_target)
    redirect:SetOperation(s.redirect_operation)
    card:RegisterEffect(redirect)

    -- 4. "When your opponent activates a Spell/Trap Card: negate the
    -- activation, and if you do, destroy it." DAMAGE_STEP/DAMAGE_CAL: it can
    -- also answer cards activated during battle.
    local dispel = Effect.CreateEffect(card)
    dispel:SetDescription(aux.Stringid(id, 3))
    dispel:SetCategory(CATEGORY_NEGATE + CATEGORY_DESTROY)
    dispel:SetType(EFFECT_TYPE_QUICK_O)
    dispel:SetProperty(EFFECT_FLAG_DAMAGE_STEP + EFFECT_FLAG_DAMAGE_CAL)
    dispel:SetCode(EVENT_CHAINING)
    dispel:SetRange(LOCATION_MZONE)
    dispel:SetCondition(s.dispel_condition)
    dispel:SetCost(s.cost_remove(COST_DISPEL))
    dispel:SetTarget(s.dispel_target)
    dispel:SetOperation(s.dispel_operation)
    card:RegisterEffect(dispel)

    -- 5. "During your End Phase: Remove 1 TP Counter. If you can't, destroy
    -- this card." Forced.
    local upkeep = Effect.CreateEffect(card)
    upkeep:SetDescription(aux.Stringid(id, 4))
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

-- The shared once per turn. The flag wears off at the end of the turn, or if
-- the Hexer leaves the field or is flipped face-down.
local function used_this_turn(itself)
    return itself:GetFlagEffect(id) > 0
end

function s.not_used_this_turn(e)
    return not used_this_turn(e:GetHandler())
end

-- A cost that removes this many counters and marks the turn's use as spent.
function s.cost_remove(count)
    return function(e, tp, eg, ep, ev, re, r, rp, chk)
        local itself = e:GetHandler()
        if chk == 0 then
            return itself:IsCanRemoveCounter(tp, COUNTER_TP, count, REASON_COST)
        end
        itself:RemoveCounter(tp, COUNTER_TP, count, REASON_COST)
        itself:RegisterFlagEffect(id, RESET_EVENT | RESETS_STANDARD | RESET_PHASE | PHASE_END, 0, 1)
    end
end

-- A face-up opponent's monster that can be turned face-down. Some monsters
-- can't be (most Extra Deck monsters can, but effects may stop it).
function s.can_shroud(card)
    return card:IsFaceup() and card:IsCanTurnSet()
end

function s.shroud_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return Duel.IsExistingMatchingCard(s.can_shroud, tp, 0, LOCATION_MZONE, 1, nil)
    end
    local victims = Duel.GetMatchingGroup(s.can_shroud, tp, 0, LOCATION_MZONE, nil)
    Duel.SetOperationInfo(0, CATEGORY_POSITION, victims, #victims, 0, 0)
end

-- Monsters already face-down are left as they are, but are locked too:
-- "they" is every monster your opponent controls.
function s.shroud_operation(e, tp, eg, ep, ev, re, r, rp)
    local victims = Duel.GetMatchingGroup(s.can_shroud, tp, 0, LOCATION_MZONE, nil)
    if #victims > 0 then
        Duel.ChangePosition(victims, POS_FACEDOWN_DEFENSE)
    end
    s.petrify(e, tp, Duel.GetMatchingGroup(nil, tp, 0, LOCATION_MZONE, nil))
end

-- "They cannot change their battle positions until the end of your
-- opponent's next turn": no changing position by hand, no Flip Summons.
-- Effects that change positions still work on them.
-- The lock is put on the opponent as a player, as official lock cards do,
-- not on each monster: effects placed on a monster were cleared by the
-- engine because the monster had just been turned face-down.
-- Which monsters are locked is remembered by their field ID: a number a card
-- keeps while it stays on the field and loses if it leaves. So a monster
-- that leaves and comes back is free, and new monsters aren't locked.
-- This effect is used in your own turn, so the opponent's next End Phase is
-- the end of their next turn.
local UNTIL_OPPONENT_TURN_ENDS = RESET_PHASE | PHASE_END | RESET_OPPO_TURN

function s.petrify(e, tp, victims)
    if #victims == 0 then return end
    local locked = {}
    for victim in victims:Iter() do
        locked[victim:GetFieldID()] = true
    end
    local function is_locked(lock, card)
        return locked[card:GetFieldID()] == true
    end

    -- (0, 1): applies to the opponent as a player.
    local no_flip_summon = Effect.CreateEffect(e:GetHandler())
    no_flip_summon:SetType(EFFECT_TYPE_FIELD)
    no_flip_summon:SetProperty(EFFECT_FLAG_PLAYER_TARGET)
    no_flip_summon:SetCode(EFFECT_CANNOT_FLIP_SUMMON)
    no_flip_summon:SetTargetRange(0, 1)
    no_flip_summon:SetTarget(is_locked)
    no_flip_summon:SetReset(UNTIL_OPPONENT_TURN_ENDS)
    Duel.RegisterEffect(no_flip_summon, tp)

    -- (0, LOCATION_MZONE): applies to the opponent's monsters.
    local no_position_change = Effect.CreateEffect(e:GetHandler())
    no_position_change:SetType(EFFECT_TYPE_FIELD)
    no_position_change:SetCode(EFFECT_CANNOT_CHANGE_POSITION)
    no_position_change:SetTargetRange(0, LOCATION_MZONE)
    no_position_change:SetTarget(is_locked)
    no_position_change:SetReset(UNTIL_OPPONENT_TURN_ENDS)
    Duel.RegisterEffect(no_position_change, tp)
end

-- The opponent's turn, and the attack comes from one of their monsters.
function s.redirect_condition(e, tp, eg, ep, ev, re, r, rp)
    local attacker = Duel.GetAttacker()
    return Duel.GetTurnPlayer() == 1 - tp
        and attacker and attacker:IsControler(1 - tp)
        and not used_this_turn(e:GetHandler())
end

-- A monster the attack could be moved to: any face-up or face-down monster
-- on the field, on either side, other than the attacker itself and the
-- current target (moving it there would change nothing).
function s.new_target_filter(card, attacker, current_target)
    return card ~= attacker and card ~= current_target
end

function s.redirect_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then
        return Duel.IsExistingMatchingCard(s.new_target_filter, tp,
            LOCATION_MZONE, LOCATION_MZONE, 1, nil, Duel.GetAttacker(), Duel.GetAttackTarget())
    end
end

-- "Change the attack target to another monster on the field."
-- Not a target: the new target is picked when the effect resolves.
function s.redirect_operation(e, tp, eg, ep, ev, re, r, rp)
    local attacker = Duel.GetAttacker()
    -- The attack must still be going on: the attacker could have left.
    if not (attacker and attacker:IsRelateToBattle()) then return end

    Duel.Hint(HINT_SELECTMSG, tp, HINTMSG_ATTACKTARGET)
    local chosen = Duel.SelectMatchingCard(tp, s.new_target_filter, tp,
        LOCATION_MZONE, LOCATION_MZONE, 1, 1, nil, attacker, Duel.GetAttackTarget()):GetFirst()
    if not chosen then return end
    Duel.HintSelection(Group.FromCards(chosen))

    if chosen:IsControler(tp) then
        -- One of your monsters: an ordinary change of attack target.
        Duel.ChangeAttackTarget(chosen)
        return
    end
    -- One of the attacker's own side: the engine won't aim an attack there,
    -- so the attack is stopped and the two monsters go straight to damage
    -- calculation instead. Battle damage goes to the opponent, since they
    -- control both monsters.
    Duel.NegateAttack()
    Duel.CalculateDamage(attacker, chosen)
end

-- re:IsHasType(EFFECT_TYPE_ACTIVATE): a Spell/Trap Card being activated
-- (played), not the effect of one already on the field.
function s.dispel_condition(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    return rp == 1 - tp
        and re:IsHasType(EFFECT_TYPE_ACTIVATE)
        and Duel.IsChainNegatable(ev)
        and not itself:IsStatus(STATUS_BATTLE_DESTROYED)
        and not used_this_turn(itself)
end

function s.dispel_target(e, tp, eg, ep, ev, re, r, rp, chk)
    if chk == 0 then return true end
    Duel.SetOperationInfo(0, CATEGORY_NEGATE, eg, 1, 0, 0)
    local source = re:GetHandler()
    if source:IsDestructable() and source:IsRelateToEffect(re) then
        Duel.SetOperationInfo(0, CATEGORY_DESTROY, eg, 1, 0, 0)
    end
end

function s.dispel_operation(e, tp, eg, ep, ev, re, r, rp)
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

-- No choice: a counter is removed if there is one, and only a Hexer with no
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