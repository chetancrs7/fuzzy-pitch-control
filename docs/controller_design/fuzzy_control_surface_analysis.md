# Control surface analysis

The control surface shows the output of the fuzzy system for every possible input. It is the complete behaviour of the controller in one picture.

> **What this analysis can and cannot show.** It shows how the controller reacts to a given situation. It does not show what the turbine does next, so it proves neither stability nor performance. The weaknesses below are predictions that were written before the closed loop existed. [Fuzzy controller integration](fuzzy_controller_integration.md) checks them: numbers 1 and 2 were confirmed, and number 4 was not.

All numbers come from the scripts in `experiments/fuzzy_rule_base`, run in MATLAB R2026b.

## 1. The surface

![Fuzzy control surface](figures/fuzzy_control_surface.png)

The two horizontal axes are the inputs, and the height is the command. Think of it as a landscape:

- **The high plateau at the back right** is "too fast": the blades close at +6.3°/s.
- **The low plateau at the front** is "too slow": the blades open at −3.2°/s.
- **The grey band between them** is where the blades rest.
- **The slopes** are where rules blend. A steep slope means a strong reaction to a small change.

## 2. The contour plot

![Contour plot with the nine rules](figures/fuzzy_control_contour.png)

This is the same landscape from above, like a hiking map. Each line joins inputs with the same command, and lines that lie close together mean a steep slope. The nine labels show where each rule is fully true.

How to read it:

- **Moving right** (rotor faster) always leads to more orange. The controller always reacts more strongly to a larger error.
- **Moving up** (error rising) usually leads to more orange too, but the lines near a speed error of 0.5 bend. This is weakness 3 below.
- **The grey "do nothing" zone** runs from the top left through the centre and then straight down. Top left is right: too slow but recovering. The part that runs straight down is weakness 2.

## 3. Observed behaviour

| Check, 101 × 101 points | Result |
|---|---|
| Undefined values | None |
| Range of the output | −0.4000 to 0.7888, or −3.2 to +6.3°/s |
| Wrong direction when error and trend agree | None |
| Output at zero error and zero trend | Exactly 0 |
| Growing speed error | The command never becomes weaker |
| Growing error rate | **The command becomes weaker by up to 0.080** (weakness 3) |
| Jumps | None. The largest change for a step of 0.02 is 0.07 |

Selected inputs:

| Case | Error, rate | Output | Pitch rate |
|---|---|---|---|
| Tiny error, too fast | +0.01, 0 | 0.0173 | +0.14°/s |
| Tiny error, too slow | −0.01, 0 | −0.0097 | −0.08°/s |
| Just below the corner at 0.6 | +0.59, 0 | 0.7634 | +6.11°/s |
| On and beyond the corner | +0.60 and +0.61, 0 | 0.7888 | +6.31°/s |
| Too fast, but slowing down | +0.5, −0.5 | 0.3639 | +2.91°/s |
| Too fast, slowing down quickly | +1, −1 | 0.4000 | +3.20°/s |
| Too slow, but speeding up | −0.5, +0.5 | 0.0000 | 0.00°/s |
| Too slow, speeding up very quickly | −0.5, +1 | 0.0829 | +0.66°/s |
| Smallest inputs | −1, −1 | −0.4000 | −3.20°/s |
| Largest inputs | +1, +1 | 0.7888 | +6.31°/s |

The row "speeding up very quickly" is interesting: the rotor is still too slow, but the blades already start to close. The controller expects the rotor to pass its target soon. That is sensible anticipation.

![Cuts through the control surface](figures/fuzzy_response_curves.png)

*Left: reaction to the speed error for three trends. Where the dashed curve lies on another one, both are equal. Right: reaction to the trend for three speed errors.*

## 4. Potential weaknesses

### 1. The controller leans towards closing the blades

The reaction to "too fast" is about twice as strong as the reaction to "too slow": +6.3 against −3.2°/s at most, and +1.14 against −0.66°/s for an error of 1 %.

In gusty wind, the speed swings up and down around its target. The reactions do not cancel out, so the blades close a little more with every swing. The rotor then settles where both reactions are balanced, which is **below** rated speed:

| Speed swings by | Average command | Balance point |
|---|---|---|
| ±0.06 rpm | +0.17°/s | 0.20 % below rated speed |
| ±0.12 rpm | +0.32°/s | 0.41 % below |
| ±0.24 rpm | +0.56°/s | 0.85 % below |
| ±0.36 rpm | +0.78°/s | 1.27 % below |

*(Even swings with a period of 16 s, calculated without a simulation by `runReactionStrengthExperiment.m`)*

Generator torque is constant, so power falls by the same percentage. This may be an acceptable safety margin, but it should be a decision and not a side effect.

**Closed loop:** confirmed. In wind that swings by ±1 m/s, the average speed is 0.31 % below rated speed.

### 2. A slowing rotor gets no early reaction

The trend input is there to act *before* an error grows. This works only when the error rises:

- At rated speed and **rising**, the blades close at up to 3.2°/s.
- At rated speed and **falling**, they do nothing at all.
- When the rotor is too slow, "Falling" and "Stable" give the same command where the words are fully true.

The controller will therefore notice a slowdown late. Combined with the blades that are still closing when a gust ends (rule 7), the rotor will probably drop below rated speed after a gust. In the worst case, the speed keeps swinging.

**Closed loop:** confirmed. After a wind step from 14 to 16 m/s, the speed drops 3.8 % below its reference. It does not keep swinging.

### 3. A growing trend can weaken the command

With a speed error of +0.5, the situation gets worse from left to right, but the command first becomes *weaker*:

| Error rate | 0 | 0.1 | 0.2 | 0.3 | 0.4 | 0.6 |
|---|---|---|---|---|---|---|
| Output | 0.585 | 0.581 | 0.549 | 0.505 | 0.549 | 0.695 |

The largest dip is 0.080, or 0.64°/s, at an error of 0.52 and a rate of 0.30.

**The rules are not the cause.** Rules 8 and 9 both say IncreaseFast. Halfway between "Stable" and "Rising", each word is true to a degree of only 0.5. The minimum therefore limits both rules to 0.5, and the maximum counts only one of them. Two half-true rules with the same command end up weaker than one fully true rule. At the same time, rule 6 adds a pull towards the smaller "Increase".

With the same rules but multiplication and addition instead of minimum and maximum, the dip disappears. Those settings were only used to find the cause. The specified settings remain in place.

### 4. The reaction may be too strong in high wind

For a speed error that does not change:

| Speed error | Fuzzy controller | NREL, 12 m/s | NREL, 18 m/s | NREL, 25 m/s |
|---|---|---|---|---|
| +1 % | +1.14°/s | +0.36°/s | +0.17°/s | +0.12°/s |
| +5 % | +4.68°/s | +1.81°/s | +0.85°/s | +0.61°/s |
| +10 % | +6.31°/s | +3.62°/s | +1.70°/s | +1.22°/s |
| −5 % | −2.54°/s | −1.81°/s | −0.85°/s | −0.61°/s |

NREL's controller reacts more gently in strong wind, because each degree of pitch then has more effect. The fuzzy controller does not know the wind speed. At 25 m/s, it reacts up to nine times more strongly. A strong reaction together with the lag of the actuator is the classic recipe for oscillation.

**Closed loop:** not confirmed. The speed settles at 25 m/s, and the deviations are larger near 12 m/s. The pitch effect in this model is weaker than in the NREL report, so the question stays open for a real turbine.

### 5. The blades will rarely rest

The command is zero only on a thin line for most trends, and not in a wide zone. An error of 1 % (0.12 rpm) already moves the blades at 1.1°/s. Measurement noise will therefore move them all the time, which wears the mechanism.

### 6. No further increase beyond 6 % error

From an error of 0.6, which is 6 % of rated speed, the command stays the same. A larger overspeed does not get a stronger reaction. The actuator could move at 8°/s, but the controller never asks for more than 6.3°/s.

## 5. Areas for future tuning

The rules and the default values have not been changed. [Fuzzy tuning by search](fuzzy_optimisation.md) tried other scales and membership functions with the same rules. These options remain:

| Problem | Option |
|---|---|
| Too strong in high wind | Reduce `pitchRateScaleDeg`, or let it fall with the pitch angle, as in NREL's controller |
| Late reaction to a slowdown | Change rule 4 (Zero, Falling) from Hold to Decrease. A first test in the closed loop nearly removes the undershoot |
| Lean towards slow rotation | The same change, and DecreaseFast for rule 1 (Negative, Falling) |
| Dip along the trend | Product for AND and implication, and sum for aggregation |
| Blades never rest | Filter the speed (P-04), or give "Zero" a flat top |

Each change needs a comparison before and after, under the same wind.

## 6. Reproduce the figures and numbers

```matlab
run("experiments/fuzzy_rule_base/runAllRuleBaseExperiments.m")
```

The figures here are copies from `results/figures`. Replace them when the rules, shapes or settings change.
