# Fuzzy inference process

This document follows one measurement through the fuzzy system, from the rotor speed to the command for the blades.

**The example:** the rotor turns at 12.4 rpm, which is 0.3 rpm too fast, and its speed rises by 0.12 rpm per second.

```
physical values  →  normalise  →  1. fuzzify  →  2. evaluate rules  →  3. imply
                 →  4. aggregate  →  5. defuzzify  →  scale  →  command in °/s
```

Seen from outside, all of this is one ordinary function with two numbers in and one number out. The same inputs always give the same output. Nothing is random and nothing is remembered.

## Before the FIS: normalise

`normalizeFuzzyInputs` divides by the [scaling constants](scaling_and_normalization.md):

| | Physical | Normalised |
|---|---|---|
| Speed error | 0.3 rpm | 0.2479 |
| Error rate | 0.12 rpm per second | 0.2513 |

## 1. Fuzzification: from numbers to words

Each input is compared with its three words. The result is a degree between 0 and 1:

| Speed error 0.2479 | Degree | Error rate 0.2513 | Degree |
|---|---|---|---|
| Negative | 0 | Falling | 0 |
| Zero | 0.5868 | Stable | 0.5811 |
| Positive | 0.4132 | Rising | 0.4189 |

For example, "Positive" rises from 0 at 0 to 1 at 0.6, so its degree is 0.2479 / 0.6 = 0.4132.

## 2. Rule evaluation: how true is each rule?

Both conditions of a rule are joined by AND, which takes the **smaller** degree. A chain is only as strong as its weakest link.

| Rule | Calculation | Strength | Command |
|---|---|---|---|
| Zero AND Stable | min(0.5868, 0.5811) | 0.5811 | Hold |
| Zero AND Rising | min(0.5868, 0.4189) | 0.4189 | Increase |
| Positive AND Stable | min(0.4132, 0.5811) | 0.4132 | IncreaseFast |
| Positive AND Rising | min(0.4132, 0.4189) | 0.4132 | IncreaseFast |

The other five rules contain a word with a degree of 0, so their strength is 0 and they have no influence. At most four rules can be active at once, because at most two words apply to each input.

This is the main difference to ordinary IF statements: **four rules are partly true at the same time**, and all of them have a say.

## 3. Implication: from strength to shape

Each active rule cuts off the shape of its command at the height of its strength (minimum). "Hold" is a triangle with a height of 1. Here it becomes a flat-topped shape with a height of 0.5811. A weak rule leaves a low, flat shape.

## 4. Aggregation: one combined shape

All cut shapes are placed on top of each other, and the outer edge counts (maximum). The two rules for IncreaseFast do not add up. Only the stronger one counts.

## 5. Defuzzification: from shape to number

The blades need one number, not a shape. The **centroid** is the balance point of the combined shape:

```
output = sum(position × height) / sum(height)
```

MATLAB calculates this sum at 101 points between −1 and 1. In the example, the result is **0.3082**.

![From active rules to one command](figures/fuzzy_inference_examples.png)

*Blue: the combined shape of all active rules. Orange: the balance point, which becomes the command. Top: the example of this document.*

### Why the output is not the centre of the strongest word

The strongest rule in the example says Hold, whose centre is 0. The output is 0.31. The three other rules, which are almost as strong, all want to close the blades and pull the balance point to the right.

Three effects move the output away from the centre of a word:

- **Other active rules** pull towards their own commands. This is the largest effect.
- **The form of the shape.** "Increase Fast" has a slope only on its left side. Its balance point is 0.783, although its flat part is centred at 0.9.
- **The 101 points.** With more points, "Increase Fast" gives 0.783 instead of the 0.789 that MATLAB returns. Over the whole input range, the difference is at most 0.0074, or 0.06°/s, which is too small to matter.

## After the FIS: scale

`scalePitchRateOutput` multiplies by 8°/s: 0.3082 × 8 = **2.47°/s**. The blades should turn towards feather at this rate.

The [pitch actuator](../engineering/pitch_actuator_model.md) receives this request, limits it if necessary, and follows it with a lag. In the closed-loop simulation, the whole process starts again 12.5 ms later with a new measurement.

## Two more examples

| | Too fast but slowing down | Slightly too slow, constant |
|---|---|---|
| Speed error and trend | +0.60 rpm, −0.24 rpm per second | −0.36 rpm, 0 |
| Normalised | 0.4959, −0.5027 | −0.2975, 0 |
| Active rules | Increase 0.8264, Hold 0.1736 and 0.1622, IncreaseFast 0.1622 | Decrease 0.4959, Hold 0.5041 |
| Output | 0.3598 | −0.1987 |
| Command | +2.88°/s | −1.59°/s |

The second column shows a compromise: the rotor is almost equally "Negative" and "Zero", so the command lies halfway between Decrease (−0.4) and Hold (0).

## Try it

```matlab
startup
config = fuzzyConfig();
fis = createPitchFIS(config);
rpm = 2 * pi / 60;                                       % rad/s per rpm

[errorNorm, rateNorm] = normalizeFuzzyInputs(config, 0.3 * rpm, 0.12 * rpm);
[output, ~, ~, shape, strength] = evalfis(fis, [errorNorm, rateNorm]);
strength                                                 % one value per rule
commandDeg = scalePitchRateOutput(config, output)        % 2.4652 deg/s
```

`fuzzyLogicDesigner(fis)` opens the design app of the toolbox, which shows the rules and shapes interactively.

**How this was checked:** `FuzzyRuleBaseTest` repeats steps 1 to 5 in plain MATLAB, without the toolbox and without any value from the configuration. Both calculations agree at 200 random inputs.
