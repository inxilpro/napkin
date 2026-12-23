# Napkin

**[Download the latest release](https://github.com/inxilpro/napkin/releases/latest/download/Napkin.dmg)** for macOS 15 or later. Napkin updates itself after that.

A notepad calculator for macOS, in the spirit of [Soulver](https://soulver.app) and
[Numi](https://numi.app), written in [Blood](https://blood-lang.org). Type math in plain words on
the left; answers appear on the right as you type.

![A Napkin sheet with time zones, rates, unit conversion, Unix timestamps, variables and line references](Documentation/screenshot.png)

```text
# Trip budget
flights = $1,240                 $1,240.00
hotel = 4 nights * $189          $756.00
food = 30% of hotel              $226.80
flights + hotel + food           $2,222.80

5 km + 300 m in mi               3.29 mi
100 °C in °F                     212 °F
1 GiB in MiB                     1,024 MiB
```

## What it understands

- Arithmetic with `+ - * / ^ mod !`, parentheses, and the words `plus`, `minus`, `times`,
  `multiplied by`, `divided by`, `to the power of`, `squared`, `cubed`, plus `×`, `÷` and `−`.
  `2(3 + 4)`, `3x4` and `2x` (for a variable `x`) multiply.
- Solving for `what`: `40 is what % of 90` is 44.44%, `$150 is 25% on what` is $120, and
  `5% of what is 6` is 120.
- Percentages: `10% of 200`, `200 + 10%`, `10% off 200`, `10% on 200`, `0.35 as %`,
  `20 as % of 200`.
- Units of length, mass, time, data (decimal and binary), temperature, volume, area and angle,
  with conversion by `in`, `to` or `as`, and currencies (`$ € £ ¥ ₹`, `usd`, `euros`...). There
  are no exchange rates yet, so mixing currencies gives no answer.
- Rates and areas: `60 mph`, `$25/hour * 14 hours` is $350, `100 km / 2 hours` is 50 km/h,
  and `10 m × 10 m` is 100 m². `in hr min` splits a duration into parts.
- Quantities written side by side add up: `4h 54m` is `4 hr 54 min`, `5 ft 3 in` is
  `5.25 ft`, and `1h20m + 45m` is `2 hr 5 min`. Next to a time, `m` means minutes.
- Times of day: `2:47 PM`, `14:30`, `2pm`, `3p`, `noon`, `midnight` and `now`. Subtracting
  two gives the time between them (`now - 2:47pm`), and adding a duration gives a time
  (`9:30am + 1h 15m`), and `7:30 to 20:45` or `4pm to 3am` gives the time from one to the
  next. `noon` and `midnight` mean the nearest one, so at 11 pm `midnight`
  is tonight and at 1 am it was last night. Lines that use them, or `now`, stay current
  while the sheet is open.
- Multipliers (`3k`, `2.5 million`, `2 dozen`), constants (`pi`, `e`) and functions (`sqrt`,
  `cbrt`, `round`, `floor`, `ceil`, `abs`, `ln`, `log`, `sin`...).
- Variables, including multi-word names (`monthly rent = $1,200`), `prev` for the line above, and
  `sum`/`total` and `average` over the block of lines above (up to a blank line or heading).
- Notes stay out of the way: other words are commentary (`3 apples + 4 apples`), and `label:`,
  `// comments`, `"quoted text"` and `# headings` are ignored.
- Dates: `today`, `tomorrow`, `friday`, `next friday`, `last friday`, `Dec 25`, `25 May 2027`
  and `2027-01-05`. `Dec 25 - today` and `days until Dec 25` count days, and
  `March 12 + 3 weeks`, `Jan 31 + 1 month`, `3 days ago`, `2 weeks from now` and `in 3 days`
  give dates. A date without a year is the nearest one, so in December `Jan 5` is next month.
- Time zones: `now in Tokyo`, `time in London`, `3pm PST in Paris` and `9am ET to PT`. Places
  and `ET`, `CT`, `MT`, `PT` follow daylight saving time; abbreviations such as `PST` and
  `CEST` are fixed (`IST` is India, `CST` the US).
- Unix timestamps, only when asked for so a long number stays a number: `1735000000 as date`,
  `unix 1735000000` (milliseconds work too), and `today as unix` or `now as unix`.
- Programmer numbers: `0xFF`, `0b1010`, `0o17`, `in hex`, `in binary`, `in octal`, and `&`,
  `|`, `xor`, `<<`, `>>` on whole numbers.
- Inflation in US dollars, from the BLS consumer price index since 1913: `$100 in 1990` is
  what $100 then is worth now, `$100 in March 2025` works by month, and another `in`
  (`$100 in 1990 in 2000 dollars`) says the amount in that year's dollars. The data ships with
  the app, and Napkin fetches newer months in the background once they're published.
- Lists: `attendees = [200, 250, 300]`, `[1...5]` or `[$10 to $50 by $20]`. Every line that
  reads a list, directly or through other lines, shows one answer per value in rows numbered
  `3a`, `3b`, ..., and two lists give every combination. `line 3b` is one of those answers,
  and `food where attendees = 250` picks one value. Click `▾` beside a line to fold its rows.
- `line 3` is line 3's answer.
- `clipboard` is the answer of whatever text you've copied (its first line), so a sheet can
  show a calculation on anything you copy in another app. Lines that use it update within
  half a second of each copy.
- Lines Napkin could read more than one way have no answer rather than a wrong one:
  `Dec 25 + 3`, `next week`, `1,5`, `1 < 2`, and mixed currencies. A line that looks like a
  calculation but has no answer says why in dim text (`can't add km and kg`).

Typing the first three letters of a variable defined above shows the rest of its name;
Tab or Right accepts it.

Line numbers run down the left gutter. Hovering over a reference (`line 3`) gently
highlights the line it points at.

Long lines wrap at word boundaries, and their continuation rows are indented slightly. Drag
the divider between the text and the answers to resize the answer column; Napkin remembers the
width.

Click an answer to copy it, or drag it onto another line to insert a reference to it
(`line 3`), drawn as a pill. References follow their lines when lines are added or removed
above them. Typing `+`, `*`, `/` or `^` at the start of an empty line under an answer brings
that answer down (`line 3 + `); `-` stays a minus sign.

The sheet saves itself to `~/Library/Application Support/Napkin/Sheet.txt`. Press
Cmd-Shift-C to copy a picture of the lines on screen, down to the last one with text, as a
rounded card with a soft shadow, ready to paste into a chat or document (also Edit > Copy as
Picture). Edit > Copy as Markdown (Opt-Cmd-C) copies the sheet as text, with line numbers and
answers lined up. Folded drawers and the answer column's width are remembered.

## Build and run

Install Blood (Apple silicon, macOS 15+, Xcode command line tools):

```sh
curl -fsSLO https://raw.githubusercontent.com/anomalyco/blood/HEAD/tools/install/install.sh
sh install.sh --version 0.0.19   # the `toolchain` pinned in package.blood
export PATH="$HOME/.blood/bin:$PATH"
```

Then:

```sh
blood pkg fetch                 # once, on a fresh checkout
blood test src/                 # the engine and editor tests
blood run                       # build and run the bare binary (no updater)
scripts/build-app.sh            # build/Napkin.app, ad hoc signed, Sparkle embedded
open build/Napkin.app
```

To teach Napkin new words, units or syntax, see
[Documentation/EXTENDING.md](Documentation/EXTENDING.md).

## Releases and updates

Pushing a `vX.Y.Z` tag builds, signs, notarizes, and publishes the app to GitHub Releases, and
installed copies update themselves through Sparkle. See
[Documentation/RELEASING.md](Documentation/RELEASING.md) for setup and the required secrets.
