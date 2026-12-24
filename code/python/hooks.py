# code/python/hooks.py of the mod. Needs the mod to be trusted.
#
# A coin penalty for one character, like the game's own "Challenge level
# penalty": duel wins pay 25% fewer coins while playing that character, and
# the reward screen shows it as its own line.
#
# Why a hook: the game works out each win's coins in one place
# (campaign_expansion.py, rewards()) that mods can't reach. But right after
# paying a win, while the win is still being processed, it builds the next
# opponent screen and calls this hook (on_routes). At that point the win's
# coins are in run['last_gold'] and its reward lines in run['last_rewards'],
# and the reward screen hasn't been shown yet, so the cut can still be made
# and listed there.

# Your character's key: the "Key" you gave them on the Mod Maker's Characters
# page. The game gives mod characters their number only when it loads, so the
# hook looks the number up from the key.
CHARACTER_KEY = 'girumasu'
PENALTY_PERCENT = 15
LINE = 'Labyrinth mapping tax'


def _is_penalised_character(run):
    import mod_hooks
    return run.get('character') == mod_hooks.CHARACTER_KEYS.get(CHARACTER_KEY)


def on_routes(run, rng):
    if not _is_penalised_character(run):
        return
    # The game also builds this screen at other times (starting or resuming a
    # run). A win's reward lines are cleared before each duel's payout, so if
    # this win already has the penalty line, it was already cut.
    if LINE in run.get('last_rewards', {}):
        return

    earned = run.get('last_gold', 0)
    if earned <= 0:
        return
    cut = earned * PENALTY_PERCENT // 100
    if cut <= 0:
        return
    run['gold'] = max(0, run['gold'] - cut)
    run['last_gold'] = earned - cut
    # The reward screen lists these lines, with the note beside it, as it
    # does for the game's challenge level penalty.
    run.setdefault('last_rewards', {})[LINE] = -cut
    run.setdefault('last_reward_notes', {})[LINE] = [f'-{PENALTY_PERCENT}%', '']