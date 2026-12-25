-- Labyrinth Explorer's Pet Beast
-- Effect Monster
-- If you control a "Labyrinth Explorer" monster, you can Special Summon this
-- card (from your hand). You can only Special Summon "Labyrinth Explorer's
-- Pet Beast" this way once per turn.
-- When a "Labyrinth Explorer" monster you control is targeted for an attack,
-- or by an opponent's card effect: You can toss a coin, and if the result is Heads,
-- change the target to this card.
local s, id = GetID()

-- The "Labyrinth Explorer" archetype code.
local SET_LABYRINTH_EXPLORER = 0xe0f

-- Lets the Troubadour's search, and other cards, find this card.
s.listed_series = {SET_LABYRINTH_EXPLORER}

function s.initial_effect(card)
    -- 1. "If you control a Labyrinth Explorer monster, you can Special Summon
    -- this card from your hand." SPSUMMON_PROC: a Summon procedure, not an
    -- effect, so it uses no Chain and can't be negated like one.
    -- SetCountLimit(1, id, OATH): "once per turn" for every copy, used up
    -- as soon as the Summon is made.
    local follow = Effect.CreateEffect(card)
    follow:SetDescription(aux.Stringid(id, 0))
    follow:SetType(EFFECT_TYPE_FIELD)
    follow:SetCode(EFFECT_SPSUMMON_PROC)
    follow:SetProperty(EFFECT_FLAG_UNCOPYABLE)
    follow:SetRange(LOCATION_HAND)
    follow:SetCountLimit(1, id, EFFECT_COUNT_CODE_OATH)
    follow:SetCondition(s.follow_condition)
    card:RegisterEffect(follow)

    -- 2a. "When a Labyrinth Explorer monster you control is targeted for an
    -- attack: change the target to this card." EVENT_BE_BATTLE_TARGET: the
    -- moment an attack target is chosen. QUICK_O: optional, so the player
    -- is asked.
    local guard_attack = Effect.CreateEffect(card)
    guard_attack:SetDescription(aux.Stringid(id, 1))
    guard_attack:SetCategory(CATEGORY_COIN)
    guard_attack:SetType(EFFECT_TYPE_QUICK_O)
    guard_attack:SetCode(EVENT_BE_BATTLE_TARGET)
    guard_attack:SetRange(LOCATION_MZONE)
    guard_attack:SetCondition(s.guard_attack_condition)
    guard_attack:SetOperation(s.guard_attack_operation)
    card:RegisterEffect(guard_attack)

    -- 2b. "... or by an opponent's card effect." EVENT_CHAINING: an effect
    -- has just been activated; the condition checks that the opponent
    -- activated it and that it targets one of your Explorers.
    -- DAMAGE_STEP/DAMAGE_CAL: it can also answer effects used in battle.
    local guard_effect = Effect.CreateEffect(card)
    guard_effect:SetDescription(aux.Stringid(id, 2))
    guard_effect:SetCategory(CATEGORY_COIN)
    guard_effect:SetType(EFFECT_TYPE_QUICK_O)
    guard_effect:SetProperty(EFFECT_FLAG_DAMAGE_STEP + EFFECT_FLAG_DAMAGE_CAL)
    guard_effect:SetCode(EVENT_CHAINING)
    guard_effect:SetRange(LOCATION_MZONE)
    guard_effect:SetCondition(s.guard_effect_condition)
    guard_effect:SetOperation(s.guard_effect_operation)
    card:RegisterEffect(guard_effect)
end

-- A face-down monster's archetype is hidden, so only face-up ones count.
function s.is_labyrinth_explorer(card)
    return card:IsFaceup() and card:IsSetCard(SET_LABYRINTH_EXPLORER)
end

-- card: this card, in the hand of the player who would Summon it.
function s.follow_condition(e, card)
    if card == nil then return true end
    local tp = card:GetControler()
    return Duel.GetLocationCount(tp, LOCATION_MZONE) > 0
        and Duel.IsExistingMatchingCard(s.is_labyrinth_explorer, tp, LOCATION_MZONE, 0, 1, nil)
end

-- "Toss a coin": true on Heads. The coin is tossed when the effect resolves.
local function heads(tp)
    return Duel.TossCoin(tp, 1) == COIN_HEADS
end

-- One of your other face-up Explorers is being protected.
local function protects(itself, target, tp)
    return target and target ~= itself
        and target:IsControler(tp) and target:IsLocation(LOCATION_MZONE)
        and s.is_labyrinth_explorer(target)
end

-- The attack's target is one of your Explorers, and the attacker could
-- attack this card instead.
function s.guard_attack_condition(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    local attacker = Duel.GetAttacker()
    return protects(itself, Duel.GetAttackTarget(), tp)
        and attacker and attacker:GetAttackableTarget():IsContains(itself)
end

function s.guard_attack_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    local attacker = Duel.GetAttacker()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    if not (attacker and attacker:IsRelateToBattle()) then return end
    if not heads(tp) then return end
    Duel.ChangeAttackTarget(itself)
end

-- ev: the Chain Link of the effect just activated. It must target exactly
-- one card, one of your Explorers, and be able to target this card instead
-- (CheckChainTarget asks the effect's own target rules).
function s.guard_effect_condition(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    -- rp: the player who activated the effect.
    if rp ~= 1 - tp or not re:IsHasProperty(EFFECT_FLAG_CARD_TARGET) then return false end
    local targets = Duel.GetChainInfo(ev, CHAININFO_TARGET_CARDS)
    if not targets or #targets ~= 1 then return false end
    return protects(itself, targets:GetFirst(), tp)
        and Duel.CheckChainTarget(ev, itself)
end

-- Changes that effect's target to this card. The effect resolves against
-- the Pet Beast instead.
function s.guard_effect_operation(e, tp, eg, ep, ev, re, r, rp)
    local itself = e:GetHandler()
    if not (itself:IsRelateToEffect(e) and itself:IsFaceup()) then return end
    if not heads(tp) then return end
    if Duel.CheckChainTarget(ev, itself) then
        Duel.ChangeTargetCard(ev, Group.FromCards(itself))
    end
end