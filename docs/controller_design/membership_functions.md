# Membership functions

A membership function defines a word in numbers. For every possible value, it gives a degree from 0 ("the word does not fit") to 1 ("the word fits completely").

All values are defined in `config/fuzzyConfig.m`. They are **first estimates chosen for clarity**, not optimised values. [Fuzzy tuning by search](fuzzy_optimisation.md) shows other shapes that a search found, and why they are not the default. [Fuzzy system design](fuzzy_system_design.md) explains the system as a whole.

## 1. Inputs

### Speed error

![Speed error membership functions](figures/speed_error_membership_functions.png)

| Word | Meaning | Shape | Corners | Fully true from |
|---|---|---|---|---|
| Negative | Rotor below rated speed | Trapezoid | -1, -1, -0.6, 0 | 0.73 rpm too slow |
| Zero | Rotor near rated speed | Triangle | -0.6, 0, 0.6 | exactly rated speed |
| Positive | Rotor above rated speed | Trapezoid | 0, 0.6, 1, 1 | 0.73 rpm too fast |

### Error rate

![Error rate membership functions](figures/error_rate_membership_functions.png)

| Word | Meaning | Shape | Corners | Fully true from |
|---|---|---|---|---|
| Falling | Speed error decreasing | Trapezoid | -1, -1, -0.6, 0 | -0.29 rpm per second |
| Stable | Speed error almost constant | Triangle | -0.6, 0, 0.6 | no change |
| Rising | Speed error increasing | Trapezoid | 0, 0.6, 1, 1 | +0.29 rpm per second |

## 2. Output

![Pitch-rate command membership functions](figures/pitch_rate_membership_functions.png)

| Word | Meaning | Shape | Corners |
|---|---|---|---|
| DecreaseFast | Decrease blade pitch rapidly | Trapezoid | -1, -1, -0.8, -0.4 |
| Decrease | Decrease blade pitch gradually | Triangle | -0.8, -0.4, 0 |
| Hold | Keep approximately the current pitch | Triangle | -0.4, 0, 0.4 |
| Increase | Increase blade pitch gradually | Triangle | 0, 0.4, 0.8 |
| IncreaseFast | Increase blade pitch rapidly | Trapezoid | 0.4, 0.8, 1, 1 |

The output has five words and each input has three. With only three output words, the controller could choose just "up", "hold" or "down". Five words let the rules separate a gentle correction from an urgent one.

## 3. Why these shapes

**Triangles in the middle.** A triangle has one value at which the word fits perfectly, and the degree falls evenly to both sides. That suits "Zero" and "Hold", which have one ideal value. It needs only three numbers, so it is easy to read and to change.

**Trapezoids at the ends.** The outer words have no upper end. A rotor that is 0.8 rpm too fast is "Positive", and one that is 1.2 rpm too fast is just as "Positive". The flat part expresses this. It also matters for clipped inputs: everything beyond the range is placed at exactly -1 or 1, where the outer word must be completely true.

**Why not smooth curves such as Gaussian functions?** They would avoid the sharp corners, but their numbers are harder to interpret, and they never reach exactly zero, so all rules would always be slightly active. The simple shapes are the better starting point. Curves can be tried later if the corners prove to be a problem.

## 4. Overlap and coverage

The corners follow one principle: **every function starts exactly where its neighbour peaks.** This has three useful effects:

- **No gaps.** Every value fits at least one word to a degree of 0.5 or more. In a gap, no rule would apply and the controller would have no answer.
- **The degrees always add up to 1.** One word fades out exactly as fast as the next one fades in.
- **At most two words apply at once.** At most four of the nine rules are active at the same time, so a decision can be followed by hand.

Neighbouring functions cross at 0.5. With less overlap, the output would change in steps. With more, the words would become hard to tell apart.

The unit tests confirm all of this at 2,001 points per variable.

### Why the corners are at 0.6 and at 0.4 and 0.8

- **Inputs, 0.6:** more than half of the range is used for a gradual reaction, and the outer 40 % means "completely". A rotor that is 6 % too fast therefore already counts as fully "Positive", before the range ends at 10 %.
- **Output, 0.4 and 0.8:** the centres of all words are evenly spaced. "Increase" stands for about half as much as "Increase Fast".
- **Symmetry:** if nothing is wrong, the output should be exactly zero. A lopsided "Hold" would make the blades creep.

## 5. Worked example

The rotor turns at 12.4 rpm, and its speed rises by 0.12 rpm per second.

| | Physical value | Normalised | Degrees |
|---|---|---|---|
| Speed error | 12.4 − 12.1 = 0.3 rpm | 0.3 / 1.21 = 0.25 | Zero 0.59, Positive 0.41 |
| Error rate | 0.12 rpm/s | 0.12 / 0.48 = 0.25 | Stable 0.58, Rising 0.42 |

In words: *"The rotor is slightly too fast and speeding up slowly."* The [inference process](fuzzy_inference_process.md) continues this example up to the command for the blades.

## 6. Changing a membership function

1. Change the corners in `config/fuzzyConfig.m`. If one corner moves, move the neighbour that starts or ends there as well.
2. Run `validateFuzzyConfiguration(fuzzyConfig())`. It reports gaps, wrong order and values outside the range.
3. Run the tests. `PitchFISTest` also checks that the degrees add up to 1 and that the design is symmetric. If you give that up on purpose, change the test and explain the reason here.
4. Draw the plots again and copy them to `docs/controller_design/figures`:

   ```matlab
   run("experiments/fuzzy_system_design/runMembershipFunctionPlots.m")
   ```
