# Fuzzy tuning by search

The computer searched for better scales and membership functions for the fuzzy controller. The nine rules stayed the same. [How the controllers are tuned](optimisation_methodology.md) explains the score and the method.

> **Short answer:** the tuned fuzzy controller is much better in turbulence and with a noisy sensor. It is worse after sudden wind changes, and **it swings without end when the sensor signal is filtered**. The validation found this, and the search could not know it. The original values stay the default.

## 1. Selected values

| Parameter | Original | Tuned | Searched range |
|---|---|---|---|
| Speed error scale | 0.127 rad/s (10 % of rated) | **0.0381 rad/s (3 %)** | 3 to 30 % |
| Error rate scale | 0.05 rad/s² | **0.014 rad/s²** | 0.01 to 3 rad/s² |
| Output scale | 8°/s | **3.1°/s** | 2 to 8°/s |
| Speed error: half width of Zero | 0.6 | **0.31** | 0.3 to 0.9 |
| Speed error: start of Positive | 0 | **0** | 0 to 0.3 |
| Error rate: half width of Stable | 0.6 | **0.66** | 0.3 to 0.9 |
| Error rate: start of Rising | 0 | **0.01** | 0 to 0.3 |
| Output: centre of Increase | 0.4 | **0.11** | 0.1 to 0.6 |
| Output: corner of IncreaseFast | 0.8 | **0.89** | 0.5 to 0.95 |
| Score in the tuning winds, smaller is better | 1.0260 | **0.7484** (−27 %) | |
| Score in the unseen winds | 1.2324 | **1.1238** (−9 %) | |

The original values are in `config/fuzzyConfig.m` and the tuned ones in `config/tunedFuzzyConfig.m`.

![Membership functions before and after the tuning](figures/optimisation_membership_functions.png)

**In words:** the controller now takes small deviations seriously. 1.8 % too fast already counts as fully "Positive", and it was 6 % before. In return, it moves the blades gently, with at most 2.2°/s instead of 6.3°/s.

### What the search was allowed to change

- **Six numbers describe all membership functions.** They always stay symmetric, in the right order and without gaps. Separate corners for every function would be 39 numbers, and most combinations would make no sense.
- **Neighbours must cross between 0.25 and 0.75.** 14 candidates failed this check and were never simulated.
- **The corner of the inputs at 0.6 is not in the list.** Moving it has exactly the same effect as another input scale. `MembershipShapeTest` proves this. The search would have had two knobs for one thing.
- **Not changed:** the nine rules, three functions per input, five for the output, and the inference methods.

## 2. The search

The search had two steps: first the three scales, then the six shape numbers with the new scales.

![Search for fuzzy scaling constants](figures/optimisation_search_fuzzy_scaling.png)

![Search for fuzzy membership functions](figures/optimisation_search_fuzzy_shape.png)

| | Scales, seed 1 | Scales, seed 2 | Shapes, seed 1 |
|---|---|---|---|
| Candidates | 101 | 100 | 121 |
| Best score | 0.7931 | 0.7930 | 0.7458 |
| Best values | 0.0380 / 0.0141 / 3.06 | 0.0380 / 0.0147 / 3.12 | See section 1 |
| Time, with other searches in parallel | 29 min | 18 min | 18 min |

- **Both searches for the scales end at the same point.** This result is reliable for these winds.
- **The speed error scale ends at its lower bound.** The search would have gone further. The bound has a reason: at 3 %, the strongest reaction starts just outside the band of 1 % that counts as settled. With a smaller value, the controller would become a switch that is always on or off.
- The half width of Zero and the centre of Increase also end close to their bounds.
- The shape search has not been repeated with another seed. It used its complete budget and was still improving slightly. Rounding the values costs 0.3 % of the score.

## 3. Why the tuned values behave differently

### The scales only work together

| Changed | Score | Noisy: speed error | Noisy: blade travel | Exact: speed error | Exact: overshoot |
|---|---|---|---|---|---|
| Original | 1.026 | 3.45 % | 40°/min | 0.96 % | 0.95 % |
| Speed error scale only | 1.440 | 3.43 % | 78°/min | 0.89 % | 0.85 % |
| Error rate scale only | 1.091 | 3.46 % | 40°/min | 1.20 % | 0.75 % |
| Output scale only | 1.064 | 3.08 % | 7°/min | 1.45 % | 2.04 % |
| **All three scales** | **0.793** | **1.60 %** | **11°/min** | **1.04 %** | **1.18 %** |

*(Averages over the tuning cases. Exact and noisy refer to the speed sensor)*

**Each change alone makes the controller worse, and all three together make it much better.** Changing one value after the other by hand would have stopped at the first step. This is the strongest argument for a search.

- **Smaller input scales** mean: react fully to a small error. Alone, this makes the blades nervous, because the sensor noise of 2 % is larger than most real errors.
- **A smaller output scale** means: never move fast. Alone, the controller is too weak.
- **Together:** decide early, act gently. Noise still causes wrong decisions, but each one moves the blades only a little before the next one corrects it.

### The price

- **Large disturbances need fast blades.** After 2 m/s more wind, the overshoot grows from 2.7 to 3.9 %.
- **The way back is slow.** When the wind drops, the blades return at 1.1°/s instead of 3.2°/s. The rules never use "Decrease Fast", so the output scale and the centre of "Decrease" alone set this speed. The search made both smaller.
- **Steep reactions do not tolerate delay.** Section 4 shows what happens.

## 4. Validation in unseen winds

![Validation of the fuzzy controller](figures/optimisation_validation_fuzzy.png)

| Case | Score | Speed error | Overshoot | Blade travel |
|---|---|---|---|---|
| Wind falls from 20 to 13 m/s | 0.275 → 0.187 | 0.31 → 0.05 % | 0.00 → 0.01 % | 9.7 → 10.1°/min |
| Four changes in a row | 0.770 → **0.914** | 0.91 → 1.09 % | 2.58 → 3.69 % | 12.4 → 12.3°/min |
| Step from 14 to 12 m/s | 1.216 → **1.481** | 1.69 → 2.66 % | 0.62 → 0.32 % | 22.0 → 18.8°/min |
| Step from 22 to 24 m/s | 0.593 → **0.672** | 0.72 → 0.78 % | 2.32 → 3.14 % | 8.0 → 8.6°/min |
| Turbulence, 16 m/s (two winds) | 0.51 → 0.37 | 0.49 → 0.13 % | 0.47 → 0.16 % | 15.1 → 16.6°/min |
| Turbulence, 20 m/s (two winds) | 0.59 → 0.49 | 0.55 → 0.20 % | 0.65 → 0.50 % | 17.4 → 20.5°/min |
| Noise, 14 m/s | 3.111 → 1.204 | 4.58 → 2.14 % | 1.26 → 0.26 % | 64.2 → 18.6°/min |
| Noise, 22 m/s | 1.545 → 0.690 | 3.18 → 1.53 % | 0.00 → 0.00 % | 20.7 → 7.5°/min |
| **Noise with sensor filter** | 1.264 → **2.567** | 2.19 → 3.81 % | 0.00 → 2.24 % | 23.2 → 45.8°/min |
| Turbulence, noise and bias (two winds) | 2.53 → 1.74 | 4.57 → 3.38 % | 0.67 → 0.64 % | 41.3 → 21.4°/min |

Bold scores became worse.

- **Nine of 13 cases became better.** In turbulence, the speed error is about a third of its former size, for 8 to 18 % more blade movement.
- **All three cases with sudden changes became worse.**
- **The gain is much smaller than in the tuning winds**, 9 instead of 27 %. The case with the sensor filter causes this difference alone: without it, the gain would be 28 %.
- All physical checks are passed, and every signal is finite.

![Original and tuned fuzzy controller over time](figures/optimisation_response_fuzzy.png)

### Why the sensor filter causes swings

The filter averages the measured speed and delivers it about 0.6 s late. A gentle controller hardly notices. A steep one still pushes the blades in one direction when the rotor has already turned around.

`runTunedRobustnessCheck.m` tests the filter **without any noise**, in constant wind and with a start error of 1 %. Range of the rotor speed after one minute:

| Wind | Original | Scales only | Scales and shapes |
|---|---|---|---|
| 14 m/s | 0.000 rpm | 0.001 rpm | **0.54 rpm** |
| 18 m/s | 0.001 rpm | 0.009 rpm | **0.52 rpm** |
| 22 m/s | 0.001 rpm | 0.012 rpm | **0.48 rpm** |

- **With all tuned values, the rotor never comes to rest**, although nothing disturbs it.
- **With the new scales alone**, the swings die out without noise. With noise they do not: in the validation case with the filter, this version is as bad as the other one (score 2.54).
- **Both steps of the search therefore contribute.** They moved the controller towards its stability limit, and no tuning wind contained a delay that would have shown it.

### Very large wind drops

| Wind | Original, lowest speed | Scales only | Scales and shapes |
|---|---|---|---|
| 25 → 18 m/s | 10.20 rpm | 9.47 rpm | 9.32 rpm |
| 25 → 14 m/s | 8.59 rpm | 7.07 rpm | 6.78 rpm |
| 25 → 13 m/s | 8.10 rpm | **Stops** | **Stops** |
| 25 → 12 m/s | **Stops** | **Stops** | **Stops** |

"Stops" means that the rotor leaves the range of the turbine model. The tuned controller reaches this point earlier, because the blades return too slowly. The PID controller recovers in all four cases, with both settings.

## 5. Which one to use

| Situation | Recommendation |
|---|---|
| Normal use, or unknown conditions | Original values |
| Sensor filter switched on | **Original values. Never the tuned ones** |
| Sudden, large wind changes | Original values |
| Turbulence or noise, exact timing and no filter | Tuned values are clearly better |

- **The tuned values are not preferred.** The average score improved, but a controller must not become unstable because of a common sensor filter.
- **Nothing was tuned again after the validation.** The version with the scales only was examined to understand the cause. It is no alternative: it has the same weaknesses, and choosing it now would turn the unseen winds into tuning winds.

## 6. What this teaches

**A search takes away every reserve that its goal does not ask for.** Nobody told it about filters or large wind drops, so it sacrificed both for a better score. The PID search had a damping condition that protected it. For the fuzzy controller, no such formula exists, so this protection was missing.

A next round should therefore

1. include a case with the sensor filter and one with a large wind drop in the tuning,
2. use new validation winds, because the present ones are known now,
3. examine the rules in a separate experiment. Rule 1 with "Decrease Fast" would bring the blades back faster without making small reactions steeper. This has not been tested.

## 7. What changes with another goal

All stored candidates were rated again with other weights:

| Weights | Speed error scale | Error rate scale | Output scale | Speed error | Overshoot | Blade travel |
|---|---|---|---|---|---|---|
| Balanced: one third for the blades | 0.038 | 0.014 | 3.1 | 1.15 % | 0.96 % | 14.6°/min |
| Speed first: 15 % for the blades | 0.039 | 0.014 | 3.4 | 1.15 % | 0.89 % | 15.3°/min |
| Blades first: 65 % for the blades | 0.056 | 0.011 | 2.7 | 1.32 % | 1.08 % | 13.0°/min |
| *Original scales* | *0.127* | *0.05* | *8* | *1.46 %* | *0.76 %* | *21.8°/min* |

*(First step of the search, averages over the tuning cases)*

![Trade-off between speed error and blade movement](figures/optimisation_tradeoff_fuzzy_scaling.png)

The direction is the same for all three goals: smaller input scales and a smaller output scale. The original values were far from the best compromise for these winds, so speed error **and** blade movement could improve at once. The PID controller had already been designed for this turbine, and its search found a smaller improvement.

## 8. Reproduce the results

```matlab
run("experiments/controller_optimisation/runFuzzyScalingOptimisation.m")
run("experiments/controller_optimisation/runFuzzyShapeOptimisation.m")     % needs the first one
run("experiments/controller_optimisation/runParameterInfluence.m")
run("experiments/controller_optimisation/runOptimisationValidation.m")
run("experiments/controller_optimisation/runTunedRobustnessCheck.m")
```

Use the tuned controller:

```matlab
experiment = createExperiment("turbulent_wind", "fuzzy", ControllerConfig=tunedFuzzyConfig());
results = simulateExperiment(experiment);
plotClosedLoopResults(results, "Tuned fuzzy controller in turbulent wind");
```
