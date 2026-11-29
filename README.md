# Sol

An idle tycoon game for Android that I made for my own phone. You tap a tower for cash, open companies and grow them, trade made-up shares and real crypto coin names, buy property, and slowly build a holding company. A normal run to £10B takes about two weeks.

<p>
  <img src="docs/screenshots/01c_earn_city.png" width="200" alt="Earn: the tower, your cash and the city your companies have built">
  <img src="docs/screenshots/03_taxi.png" width="200" alt="A taxi company: income, stage, condition and the next expansion">
  <img src="docs/screenshots/06_invest_shares.png" width="200" alt="Invest: your shares and the market">
</p>
<p>
  <img src="docs/screenshots/36_casino.png" width="200" alt="The casino lobby with your chips and the games">
  <img src="docs/screenshots/38_roulette.png" width="200" alt="Roulette with the whole number grid on screen">
  <img src="docs/screenshots/33_rebirth_tree.png" width="200" alt="The rebirth tree">
</p>
<p>
  <img src="docs/screenshots/03_taxi_landscape.png" width="610" alt="A company page with the phone turned sideways">
</p>

## What you do in it

You start with one shop. Every company has units to buy, a stage to expand to, upgrades, and a choice of Budget, Standard or Premium units. Service a company now and then and it pays a bit more for a few days; leave it alone and it pays the same as ever. Six of the early companies have their own extra, such as a night shift for the taxis or delivery contracts for the lorries.

There are 19 companies in all. Alongside them you can buy shares, property and coins (with miners), and there's a bank with savings, fixed terms and loans. Goals, golden suns, rivals and achievements keep things moving between visits.

Once you're worth £10B you can rebirth. That resets the run but gives you points for a tree of 229 upgrades, which stays for good and opens new companies, estates and a casino. The casino has 11 games, all played with chips you buy with in-game cash. Nothing in it costs real money.

It works upright or sideways, and there's a home screen widget that shows your income an hour.

What changed recently is in [CHANGELOG.md](CHANGELOG.md).

## Please read

**I made this game for myself, on my phone. It isn't meant for anyone else.**

Most of it was built with AI help and nobody has checked it for security or safety. It may have bugs or lose your progress. If you install it, you do so at your own risk, and I take no responsibility for what happens (see [LICENSE](LICENSE)). There's no support, and I can't promise it works on your phone.

It's a game. There's no real money, no real shares and no real crypto here. Companies and places are made up. Real coin names are only there to describe the coins; the game has no link to them, and their prices are a simulation. Nothing here is financial advice. There are no ads, no payments and no accounts.

## Checking it's safe

Every `Sol.apk` is built by GitHub Actions from the code in this repo, never on a personal computer, and each release links to its build log. Each APK also carries a signed GitHub stamp you can check with `gh attestation verify Sol.apk -R ytjustjosh17-cpu/MCG`. Each release lists the file's SHA-256, so you can compare it with your download, and the in-game Update does the same check before it installs anything. There's a VirusTotal link for each file too.

The app asks for three permissions:

| Permission | Why |
|---|---|
| Internet | To check this repo's releases for an update. Nothing else. |
| Vibrate | Small taps of feedback. You can turn them off in Settings. |
| Install apps | Only for the Update button, which installs a new `Sol.apk` from this repo's releases. |

Android warns about any app that isn't from the Play Store. That's normal for apps you install yourself. Only install `Sol.apk` from this repo's Releases page.

## Privacy

Your progress is saved on your phone and nowhere else. The app collects nothing about you and sends nothing. Its only network use is checking this repo's public releases and downloading an update when you tap Update. The problem report stays on your phone unless you paste it somewhere, and it doesn't include your phone's model.

## Built with

- [Godot Engine](https://godotengine.org) 4.4 (MIT)
- [Switzer](https://www.fontshare.com/fonts/switzer) and [Tanker](https://www.fontshare.com/fonts/tanker) from Fontshare (ITF Free Font License). They aren't stored here; the build downloads them.
- [Inter](https://github.com/rsms/inter) as a fallback font (SIL Open Font License 1.1), see `game/assets/fonts/LICENSE.txt`
- [Phosphor](https://github.com/phosphor-icons/core) icons (MIT), see `game/assets/icons/LICENSE-phosphor.txt`
- Coin logos from [cryptocurrency-icons](https://github.com/spothq/cryptocurrency-icons) (CC0), see `game/assets/coins/LICENSE.txt`
- Playing cards from Kenney's Boardgame Pack (CC0), see `game/assets/cards/LICENSE-kenney.txt`

## For developers

Start with [CLAUDE.md](CLAUDE.md), then the [design](docs/DESIGN.md), [balance](docs/BALANCE.md), [testing](docs/TESTING.md) and [architecture](docs/ARCHITECTURE.md) notes. `python3 tools/check_rules.py` checks the project rules, and CI runs it on every push.

## Licence

Copyright (c) 2026 the repository owner. All rights reserved.
You can read the code here, but you may not copy, change, share or sell it, or any part of it, without written permission.
Third-party parts keep their own licences, listed above.
