# Tally

Compares the calories you eat with the calories you burn, and tracks your steps and morning weight.
Burned calories and steps come from Apple Health, where Hevy, Strava and your iPhone all save them.

## Install (needs Xcode 16 or later; Xcode 26 or later for on-device estimates)

1. Open `Tally.xcodeproj`. Select the Tally target, then Signing & Capabilities, and pick your Apple ID as the team.
   Do the same for the TallyWidget target.
   If the bundle identifier is taken, select the Tally project (not a target), then Build Settings, search for
   `TALLY_BUNDLE_ID` and change it there. The app, widget and their shared storage all follow it.
2. Plug in your iPhone, choose it at the top of the window, and press Run.
   Turn on Developer Mode on the phone if asked (Settings > Privacy & Security).
3. Open Tally and allow every Health item, then fill in any missing body details in Settings.

With a free Apple ID the app stops opening after 7 days. Press Run again to renew it.
Don't delete the app first: your food log is stored inside it.

## Updating from an earlier version

Install over the old app, with the same team and bundle identifier, and your food log stays. If you had changed the
identifier, put the same one in `TALLY_BUNDLE_ID`. Health asks for permission again because steps are new.

## Back up, or move to another copy of the app

Settings > Backup > Export backup saves foods, photos, weigh-ins, your goal and settings to one file. Import it in the
other copy. Importing the same file twice doesn't add anything twice. Deleting Tally deletes its log, so export first.

Settings > Automatic backup saves the same file once a day to a folder you choose, and keeps the newest 3. To get your
log back after a reinstall, use Import backup and pick the latest file.

## Keep it on the phone with SideStore

Every build on GitHub (Actions > Build) also makes `Tally-for-SideStore`, an unsigned `Tally.ipa` that SideStore signs with your
Apple ID. It installs next to the Xcode copy, with an empty log, so export a backup from the old one and import it.
SideStore has to pass on the Apple Health permission, which the official version may not do.

## Add the widget

Open Tally once, then touch and hold the Home Screen > Edit > Add Widget > Tally. There are small and medium sizes,
plus two for the Lock Screen.
There is also a walking widget: swipe across in Tally's widget list to Snail trail, where Pip crawls towards the castle, or
Nutrition goals, a small square with today's calories and nutrients against your goals. iOS decides when widgets refresh; Tally asks for every 30 minutes and whenever you leave the app.

## Training

The Training tab shows weight training with exercises and sets, and how much heavier each exercise has become.
Its Coach tab points out lifts that have stopped improving and muscles that get too few sets, and suggests what to change next session.
Apple Health can't store sets, so those come from Hevy's Export Workouts file. Choose the folder you save it in once; after that,
Import from Hevy finds the newest file there. Sharing the file to the app works too.
The Summary part adds up the Hevy workouts, and shows which muscles you trained, from the exercise names (`Tally/Training/Muscles.swift`).
Importing again adds what's new. The sessions are kept in `lifts.json` in the app and are part of every backup.

## The companion

Pip is a snail that starts each day in its shell and moves into bigger homes as you walk, reaching the castle at your
daily step goal. It resets at midnight. Change the share of the goal each home needs in `Shared/Companion.swift`, and the drawings in `Shared/SnailArt.swift`.

## The morning reminder

A notification at 7:30 every day opens the weigh-in. Change the time or turn it off in Settings > Morning weight.

## The weight goal

Settings > Weight > Weight goal takes a goal weight and a weekly pace, and works out what to eat each day: your usual burn
(resting + the last 14 days' average activity) minus the pace, at 7,700 kcal per kg. It never goes under 1,500 kcal for men or
1,200 for women, faster than 1% of your weight a week, or to a goal below BMI 18.5. The rules are in `Shared/WeightPlan.swift`.

## Protein, carbs, fat and sugar

Add food > Manual lets you type everything yourself. Built-in, packaged and guessed foods fill these in; you can change them on any food. Foods logged before this version
have none until you add them. Where the built-in figures come from is noted in `Tally/Food/FoodTable.swift`.

Day > Set nutrition goals takes a daily amount for calories and each nutrient, or suggests them from your weight and calories.
The rules are in `Tally/Core/NutritionGoal.swift`. A typed calorie goal replaces the one from Weight goal.

## Barcodes and packaged foods

Add food > Scan finds a product by its barcode: first the ones you typed in yourself, then the list in the app, then Open Food Facts online.
A product nobody has listed is filled in once from its label and kept in `products.json` and every backup.
The list in the app, `Tally/Food/foods.tsv`, holds foods sold in Singapore and Malaysia. `Data/make-foods.py` makes it from
[Open Food Facts](https://world.openfoodfacts.org), and like that database it is under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/).

## Log food with Claude

The easiest way is the connector: Claude saves what you ate straight to the app, and can read your diary if you turn that on. See [Connector](Connector/README.md). Without it:


Settings > Claude > Copy instructions for Claude, then either:

- **Automatic:** in the Shortcuts app, make a shortcut with Ask for Input, then Ask Claude (the instructions plus the
  input), then Log Food from Claude (Claude's answer). It saves straight to today, and works from Siri or a Home Screen icon.
- **From a normal chat:** paste the instructions into Claude's settings once. Copy an answer, then use Paste in Add food.

## Connect Hevy and Strava (no paid plan needed)

- **Hevy:** turn on Apple Health sync and allow Active Calories. Only new workouts sync.
- **Strava:** Settings > Manage Apps and Devices > Health > Send to Health.

## How burned calories are worked out

Resting (Mifflin-St Jeor, spread over the day) + iPhone movement outside workouts + workouts.
The Day screen groups it as workouts, running and walking; walking includes everyday movement.
A session saved by two apps counts once. If a workout has no calories, the iPhone's own figure for that time is kept.
The rules are in `Shared/EnergyMath.swift`; the built-in foods are in `Tally/Food/FoodTable.swift`.
