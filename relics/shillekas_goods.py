# Shilleka's Goods (relic) - outside duels.
# Every shop and reroll offers 1 more card, at random, from this pool: cards
# with "Labyrinth Explorer" in their name, and cards that mention
# "Labyrinth Explorer" in their text. When you get this relic, 1 random card
# from that pool is added to your card pool.
#
# Runs outside duels while the player owns the relic. run is the run's save:
# run['shop'] is the shop's stock, run['pool'] the player's card pool (IDs).

import campaign as game

ARCHETYPE = 'labyrinth explorer'
# Tokens are never sold or added: they only exist on the field.
TYPE_TOKEN = 0x4000


def _labyrinth_cards():
    """Every card that is a "Labyrinth Explorer" card or mentions it."""
    found = []
    for card in game.CARDS:
        if card.get('data', {}).get('type', 0) & TYPE_TOKEN:
            continue
        name = card.get('name', '').lower()
        text = card.get('desc', '').lower()
        # "Mentions it": the text names the archetype in quotes, as card text
        # does ('"Labyrinth Explorer" monsters you control...').
        if ARCHETYPE in name or ('"' + ARCHETYPE) in text:
            found.append(card)
    return found


def _not_maxed(run, cards):
    """Leaves out cards the pool already holds at their copy limit, as the
    game's own shop does. If that leaves nothing, every card stays."""
    try:
        import shop_rewards
        maxed = shop_rewards.maxed_identities(run)
        kept = [c for c in cards if shop_rewards.limit_key(c['id']) not in maxed]
        return kept or cards
    except Exception:
        return cards


def _base_price(card):
    """The game's price for a single before discounts: 15, or 25 for Level 5+."""
    return 15 + (10 if card.get('level', 0) >= 5 else 0)


def _price(run, card):
    """The card's price with this shop's discounts and price relics. They
    aren't easy to work out from here, so they are copied from a single the
    game itself put in this shop (its price compared with its base price)."""
    for item in run.get('shop', []):
        if item.get('kind') == 'single' and item.get('id') in game.BY_ID:
            ratio = item['price'] / _base_price(game.BY_ID[item['id']])
            return max(1, round(_base_price(card) * ratio))
    return _base_price(card)


def _add_to_shop(run, rng):
    cards = _not_maxed(run, _labyrinth_cards())
    shop = run.get('shop')
    if not cards or shop is None:
        return
    # Not a card the shop already offers, if there is any other choice.
    offered = {item.get('id') for item in shop if item.get('kind') == 'single'}
    fresh = [c for c in cards if c['id'] not in offered] or cards
    card = rng.choice(fresh)
    item = dict(kind='single', id=card['id'], price=_price(run, card), sold=False)
    # After the last single, so it sits with the other cards, not the packs.
    last_single = max((i for i, x in enumerate(shop) if x.get('kind') == 'single'), default=-1)
    shop.insert(last_single + 1, item)


def on_shop_opened(run, info):
    _add_to_shop(run, info['rng'])


def on_shop_rerolled(run, info):
    # A reroll builds a new stock first, so the extra card is added again.
    _add_to_shop(run, info['rng'])


def on_acquired(run, info):
    cards = _not_maxed(run, _labyrinth_cards())
    if cards:
        run.setdefault('pool', []).append(info['rng'].choice(cards)['id'])