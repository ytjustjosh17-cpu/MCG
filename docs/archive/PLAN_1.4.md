# Sol 1.4 plan

The owner's list after trying the first PC build (v1.3.156), with their answers:
- version 1.4;
- pace may get a bit faster (target 10 to 12 days to £10B, was 14 to 16);
- a Rebirth tree of 600+ upgrades;
- on PC, each of these gets its own sidebar section: Shares, Property, Crypto, Bank, Rebirth, Achievements, Stats and Goals (daily tasks and challenges).

Free assets are allowed. Credit them only if their licence needs it.

## 1. PC look and feel
- Switches drawn smoothly (no pixel edges), at any UI scale.
- Animations run at the screen's real frame rate. The car on Earn moved at about 5 fps; only "away" mode slows the game down.
- Cash is easy to see: a bigger cash figure where the eye lands first.
- Richer scenes on PC: more movement, light and detail (it can use more of the computer). Phones keep their lighter scenes.
- Clearer pages: fewer things on screen at once, a clear main action, and details on demand (Business detail first).
- New sidebar: Earn, Business, Shares, Property, Crypto, Items, Bank, Goals, Achievements, Stats, Rebirth, Casino, Profile, plus Settings. Number keys reach the first nine.

## 2. PC settings
- Graphics: frame rate limit (30, 60, 120, 144, 240, unlimited), VSync, window mode (windowed, borderless, full screen), show FPS, anti-aliasing, and an effects level (low, normal, high).
- Interface size and Text size: a slider with a live preview and a Reset button, instead of a short list.

## 3. Pages on PC
- Shares, Property and Crypto each get a full page: market, holdings, charts and the new features in section 5.
- Bank: proper visuals, such as a savings growth chart, term ladders and a loan timeline.
- Rebirth: smooth panning and zooming with no lag (draw only what's on screen, cache the rest), mouse-wheel zoom, drag to pan, search, and a minimap.
- Items: better art for every item, either free CC0 assets or redrawn art.

## 4. Rebirth tree: 600+ upgrades
- New outer rings and branches, built on the same tree system. Existing node ids never change, so saves keep their nodes.
- Costs grow so the tree takes many rebirths to finish. New effects use existing stats, plus a few new ones where they earn their place.

## 5. Economy (phone and PC)
- Bank: savings interest and fixed terms worth using, and borrowing that helps you grow (a loan that buys a company should pay for itself).
- Shares: reasons to hold, such as dividend growth the longer you hold, portfolio bonuses and sector streaks.
- Property: upgrades and tenants that make rent grow, and property value growth.
- Crypto: mining and staking that pay back within the game's pace; clearer risk and reward.
- Pace: the pacing robot runs before and after. Target: 10 to 12 days to £10B for a normal player. The exploit persona runs again after the change.
- Saves: every new saved field gets a load default and a `_migrate()` step, with `SAVE_VERSION` bumped.

## 6. Checks before release
- All suites pass, the phone regression review approves, and the PC reviewers approve (design loop).
- README pictures refreshed. CHANGELOG gets a 1.4 section, and the release notes get a 1.4 file.
- Release as v1.4.N: the workflow's version prefix moves to 1.4.

## Not in 1.4
- Anything paid.
- Pop-ups during play, and phone notifications.
- Changes to the phone layout beyond the economy features in section 5.
