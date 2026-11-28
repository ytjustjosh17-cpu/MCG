# Plan: version 1.3, businesses that feel different

> **Shipped differently (1.3.0):** twists start on "Normal" (exactly 1.2's
> pay); "well kept" is a bonus of up to +20% earned only by a Service tap,
> fading over about three days, never a penalty; managers never service;
> twist and job upsides are doubled; the food truck twist is "Where to
> trade". Live numbers: `docs/BALANCE.md`, "effort pays more".

Goal: every business plays a little differently, so running it is a real
choice and the effort pays off. Never hard work: nothing breaks for good,
nothing is lost while you are away, and managers can do the upkeep for you.

## Rules for every new mechanic

**It's a clicker game: ignoring it must be fine.** Every twist starts on
"Auto", which earns what the business earns today. Making good choices is a
bonus on top (about +10% to +25%), never a must. A player who never opens a
business page loses nothing compared with 1.2.

**Low upkeep.** A Standard unit takes about 3 to 4 days to drop to 70%, where
pay starts to fall. One "Service all" tap on Earn fixes the whole empire;
with a manager at a company it is done for you. At most one new tap a visit.

From design research (see the end):

1. **A choice, not a chore.** Every new tap must be a decision (which car,
   which route, which show). If it is not a choice, a manager or a single
   "Service all" button does it.
2. **Gentle decay.** Things wear slowly, over days, not minutes. Worn units
   still earn: at worst 60% of full pay. Nothing ever stops for good.
3. **Away is safe.** Wear and timers use the same 8-hour away cap as income.
   Coming back after a holiday is never a disaster.
4. **Ups and downs beat a flat middle.** Contracts, events and good days give
   peaks worth coming back for.
5. **Managers automate.** A hired manager services, restocks and re-picks
   for its usual cut, so late-game players aren't swamped.
6. **Old saves keep working.** Units you already own become the middle model,
   brand new. Save version goes up with a migrate step.
7. **Pace stays the same.** The pacing robot must still put 90% at about
   33 days and £10B at about 20 for a normal player.

## Shared system: models and wear (all 19 businesses)

- When you buy a unit, you pick one of **three models**: Budget, Standard,
  Premium.
  - Budget: cheap, earns a little, wears fast.
  - Standard: the middle; today's unit.
  - Premium: dear, earns more per slot, wears slowly.
  - At full condition each pays back in about the same time, so the
    choice is about slots and upkeep, not a trap.
- **Condition** (100% to 0%) falls slowly with time.
  - Above 70% a unit earns full pay.
  - Below 70% pay slides down to 60% of full.
- **Service**: one button per company restores every unit to 100% for a
  small cost (a few hours of that company's income). Head office gets a
  "Service all" for the whole empire.
- **Trade in**: sell a worn unit for part of its price to swap it for a
  better model.
- **Manager**: services automatically once condition drops below 75%.
- **Screen**: each company page shows its units as a small row of cards
  (model, condition bar), with "Buy", "Service" and a model picker.

## Each business: its own twist

One extra idea per business, on top of models and wear.

| Business | Units (Budget / Standard / Premium) | Twist |
|---|---|---|
| Shop | Kiosk / Corner shop / Superstore | **Product focus** per outlet: Snacks (steady), Gadgets (more pay, needs restock every day), Seasonal (big on weekends). Restock is one tap or a manager. |
| Food trucks | Cart / Van / Kitchen truck | **Pitch**: park each truck at Offices (busy weekday lunch), Market (steady), Festival (big, but only some days). Uses the real day and time. |
| Taxi company | Hatchback / Saloon / Executive EV | **Mileage**: cars wear with fares. EVs cost more but wear slower and cost less to service. **Night shift** switch: more fares at night, more wear. |
| Shipping | Van / Rigid lorry / Articulated | **Contracts board**: pick 1 to 3 deliveries (short and small, or long and big). Paid on arrival, on top of normal income. |
| Factory | Manual line / Semi-auto / Robot line | **Product**: Parts (steady), Electronics (more pay, more wear). Robot lines never need staff but cost most. |
| Construction | Small crew / Builders / Heavy plant | **Projects**: pick a build (house, offices, tower). Crews work on it for hours or days and it pays a lump sum when done. |
| Car dealer | Used lot / Main dealer / Luxury showroom | **Stock**: buy cars in, they sell over time at a markup. Demand for each type drifts week to week. |
| Gym chain | Studio / Gym / Premium club | **Members** grow when equipment is in good condition and fall when it is worn. A class timetable gives morning and evening peaks. |
| IT company | Juniors / Mixed team / Seniors | **Clients**: take on projects with a deadline. Seniors finish faster. A missed deadline pays less, never nothing. |
| Hotel | Standard / Suites / Penthouse | **Occupancy** changes by day of the week. Housekeeping (service) keeps reviews up, and good reviews mean more guests. |
| TV station | Local / National / Premium channel | **Shows**: commission a drama, quiz or sport. Ratings start high and fade over weeks; renew or replace. |
| Bank | Branch / City branch / Private bank | **Lending style**: Careful, Normal or Bold. Bold pays more but has rare bad weeks. Change any time. |
| Sports club | Youth / Pros / Stars | **Squad**: players have a rating and slowly age. A weekly match day pays prize money by squad strength. |
| Mining | Pit / Shaft / Deep mine | **Seams run out**: each shaft slowly empties. Survey to open a new rich seam (ore price moves like the market). |
| Oil and gas | Onshore well / Platform / Deepwater rig | **Wells deplete**, and the oil price moves. Drill new wells when old ones run low. |
| Airline | Regional jet / Airliner / Wide-body | **Routes**: put planes on Short (often, small) or Long haul (big, slow). Planes need a check every few days. |
| Space launch | Small rocket / Medium / Heavy reusable | **Missions**: schedule launches for satellite customers. Reusable rockets wear but save money. |
| Fusion plant | Test reactor / Plant / Star core | **Output dial**: Safe, Normal or Push. Push pays more but wears much faster. |
| Orbital yards | Small dock / Yard / Mega dock | **Orders**: build ships to order over days. Bigger orders pay more per day but tie up docks. |

## Build order

Too big for one go, so in three releases:

- **1.3.0: the shared system plus the first six businesses** (Shop, Food
  trucks, Taxi, Shipping, Factory, Construction). These are where players
  spend the first weeks, so they matter most.
- **1.3.1**: Car dealer, Gym, IT, Hotel, TV, Bank, Sports club.
- **1.3.2**: Mining, Oil and gas, Airline, Space, Fusion, Orbital.

Each release: save migration, smoke tests for wear, service and the
twist, pacing robot before and after, screenshots, release notes.

## Decided

- Low effort first (owner: "it's a clicker game"): Auto by default,
  choices are a bonus, service every few days, one "Service all" tap.
- Three releases (1.3.0, 1.3.1, 1.3.2), six or seven businesses each.

## Research used

- [What should we do with mediocre gameplay depth in management games? (Game Developer)](https://www.gamedeveloper.com/design/what-should-we-do-with-mediocre-gameplay-depth-in-management-games-):
  ups and downs are more interesting than sitting in a stable middle; design
  from the situations you want players to have.
- [The role of busywork in game design (Unity forum)](https://discussions.unity.com/t/the-role-of-busywork-in-game-design/562327):
  actions with no decision should be automated or replaced by real choices.
- [Why upkeep phases matter in game design](https://minifiniti.pages.dev/blogs/game-talk/why-upkeep-phases-matter-in-game-design/):
  merge upkeep steps; let skipped upkeep have mild later effects.
- [Transport Fever 2 discussion on maintenance](https://steamcommunity.com/app/1066780/discussions/0/2872668209264027820):
  flat upkeep costs stop mattering as income grows; tie them to age or income.
- [Idle Car Dealer Tycoon](https://apps.apple.com/us/app/id6477862069) and
  [Auto World Tycoon](https://store.steampowered.com/app/1510730): shifting
  car demand and depreciation as gameplay.
