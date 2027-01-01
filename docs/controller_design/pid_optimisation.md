# PID tuning by search

The computer searched for better PID gains. This document shows what it found, why these values behave differently, and when they should be used. [How the controllers are tuned](optimisation_methodology.md) explains the score and the method.

> **Short answer:** the tuned PID controller is clearly better with a noisy speed sensor and slightly worse with an exact one. It is a specialist and not a general improvement, so the original gains stay the default.

## 1. Selected values

| Parameter | Unit | Original | Tuned | Searched range |
|---|---|---|---|---|
| Proportional gain Kp | °/s per rad/s | 34 | **37** | 6 to 150 |
| Integral gain Ki | °/s per rad | 1.8 | **1.9** | 0.3 to 8 |
| Derivative gain Kd | °/s per rad/s² | 67 | **56** | 5 to 300 |
| Derivative filter time | s | 0.1 | **0.26** | 0.025 to 1 |
| Lowest damping ratio, 12 to 25 m/s | – | 0.41 | 0.30 | At least 0.30 |
| Score in the tuning winds, smaller is better | – | 0.7473 | **0.6496** (−13 %) | |
| Score in the unseen winds | – | 0.9154 | **0.7575** (−17 %) | |

The original values are in `config/pidConfig.m` and the tuned ones in `config/tunedPidConfig.m`.

**Where the ranges come from:** NREL's design goal gives Kp from 12 to 73, Ki from 0.7 to 3.9 and Kd from 11 to 152, depending on the wind speed. The search may go about twice as far in both directions. The shortest filter time is two time steps. At 1 s, the derivative would come too late to help.

**Not searched:** the limits of the actuator, the limit of the integral and the anti-windup.

## 2. The search

![Search for PID parameters](figures/optimisation_search_pid.png)

Each point is one candidate that was simulated. All four values change at the same time.

| | Main search, seed 1 | Repetition, seed 2 |
|---|---|---|
| Candidates | 547 | 493 |
| Rejected before a simulation | 415 | 396 |
| Kp / Ki / Kd / filter time | 36.9 / 1.91 / 55.8 / 0.261 s | 37.8 / 1.54 / 55.6 / 0.268 s |
| Score | 0.6493 | 0.6478 |
| Time, with three searches in parallel | 19 min | 15 min |

- **Most candidates are rejected** because their swings would not die out quickly enough. Random gains rarely fit together.
- **Both searches end in the same place**, although they started from different candidates. Only Ki differs.
- **Ki hardly matters here.** With Ki = 0.9 instead of 1.9, the score is 0.6479 instead of 0.6496. The tuning winds last about a minute, and the integral works slowly.
- **The repetition is better by 0.2 %.** The selected values still come from the main search, as planned before. An earlier, shorter search (200 samples and 60 refinements, seed 2) even found 0.6452. Differences this small have no practical meaning. They do show that the result is *a* good point and not *the* optimum.

## 3. Why the tuned values behave differently

The table changes one value at a time. *Exact* and *noisy* refer to the speed sensor.

| | Score | Lowest damping | Noisy: speed error | Noisy: at the limit | Exact: overshoot | Exact: blade travel |
|---|---|---|---|---|---|---|
| Original | 0.747 | 0.41 | 0.98 % | 64 % | 1.29 % | 10.9°/min |
| Filter time 0.26 s only | 0.663 | 0.28 | 0.46 % | 26 % | 1.36 % | 12.0°/min |
| Kd = 56 only | 0.743 | 0.32 | 0.88 % | 58 % | 1.40 % | 11.4°/min |
| Kp = 37 only | 0.738 | 0.38 | 0.96 % | 64 % | 1.26 % | 11.2°/min |
| **All four** | **0.650** | **0.30** | **0.40 %** | **20 %** | **1.42 %** | **12.8°/min** |

*(Averages over the tuning cases)*

- **The filter time does almost all the work.** The derivative looks at how quickly the speed changes. With noise, the measured speed jumps at every step, and the derivative turns each jump into a strong command. A longer filter time averages more jumps.
- **Why less noise also means less speed error:** the original controller asks for more than 8°/s for 64 % of the time. A command that is always cut off carries little information, so the rotor is controlled badly.
- **The price is damping.** An average is always a little late. The reaction to a real change comes later too, and the swings last longer. In strong wind, the damping falls from 0.45 to 0.28.
- **Kd and Kp repair a part of it.** A smaller Kd raises the damping in strong wind, and the four values together meet the limit of 0.30 again.

### The damping limit decides the result

The best candidates of both searches have a damping ratio of exactly 0.30, the smallest value that is allowed. The search would have gone further. **The selected values are therefore as much a result of this limit as of the winds.** A stricter limit would give a calmer controller with a worse score.

## 4. Validation in unseen winds

![Validation of the PID controller](figures/optimisation_validation_pid.png)

| Case | Score | Speed error | Overshoot | Blade travel | At the limit |
|---|---|---|---|---|---|
| Wind falls from 20 to 13 m/s | 0.336 → 0.334 | 0.33 → 0.31 % | 0.70 → 0.73 % | 10.1 → 10.4°/min | 0 % |
| Four changes in a row | 0.638 → **0.700** | 0.64 → 0.66 % | 2.86 → 3.29 % | 10.6 → 12.2°/min | 0 % |
| Step from 14 to 12 m/s | 0.983 → **1.178** | 1.14 → 1.29 % | 1.78 → 2.42 % | 18.3 → 24.5°/min | 0 % |
| Step from 22 to 24 m/s | 0.387 → **0.462** | 0.42 → 0.47 % | 2.41 → 2.83 % | 4.9 → 6.8°/min | 0 % |
| Turbulence, 16 m/s (two winds) | 0.52 → **0.55** | 0.48 → 0.49 % | 1.05 → 1.10 % | 13.7 → 14.9°/min | 0 % |
| Turbulence, 20 m/s (two winds) | 0.61 → **0.65** | 0.54 → 0.55 % | 1.35 → 1.38 % | 16.2 → 17.8°/min | 0 % |
| Noise, 14 m/s | 1.591 → 0.982 | 1.20 → 0.52 % | 2.02 → 2.03 % | 32.0 → 28.4°/min | 64 → 20 % |
| Noise, 22 m/s | 1.426 → 0.876 | 0.75 → 0.39 % | 1.87 → 0.92 % | 34.5 → 28.9°/min | 64 → 21 % |
| Noise with sensor filter | 0.719 → 0.693 | 0.48 → 0.53 % | 1.84 → 1.53 % | 21.9 → 20.0°/min | 0 % |
| Turbulence, noise and bias (two winds) | 1.95 → 1.23 | 1.85 → 1.21 % | 3.16 → 0.89 % | 34.1 → 31.9°/min | 64 → 20 % |

Bold scores became worse.

- **The improvement with noise also holds in unseen cases**, at other wind speeds and with other random numbers.
- **Seven of the eight cases with an exact sensor became worse**, by 5 to 20 %. The largest loss is the step to low wind, where the blades have the least effect and the rotor now swings more.
- **With a sensor filter, little is left of the advantage.** The filter of the sensor already removes the noise, so the derivative does not have to.
- All physical checks are passed, and every signal is finite. The blades never exceed 8°/s or leave the range from 0° to 90°.

![Original and tuned PID controller over time](figures/optimisation_response_pid.png)

### With a slower actuator and large wind drops

`runTunedRobustnessCheck.m` tests situations beyond the tuning and the validation. Time until the speed stays within 1 %:

| Situation | Original | Tuned |
|---|---|---|
| 12 → 14 m/s, actuator lag 0.3 s (assumed) | 4.1 s | 6.9 s |
| 12 → 14 m/s, lag 0.6 s | 7.0 s | 7.5 s |
| 23 → 25 m/s, lag 0.3 s | 1.7 s | 1.8 s |
| 23 → 25 m/s, lag 0.6 s | 1.9 s | 3.3 s |
| 25 → 14 m/s at once | 14.4 s | 11.4 s |
| 25 → 12 m/s at once | 29.4 s, lowest speed 9.48 rpm | 28.5 s, lowest speed 9.41 rpm |

Both versions settle in all nine situations. The tuned one overshoots a little more in each of them. The smaller damping ratio costs some reserve, but the loop does not come near its stability limit here.

## 5. Which one to use

| Situation | Recommendation |
|---|---|
| Exact sensor, or small noise | Original gains |
| Strong noise, and the sensor signal is filtered | Almost equal |
| Strong noise without a filter | Tuned gains |

- **The original gains stay the default.** They have more damping and are better in seven of the eight cases without noise.
- **The better average needs care.** It follows from how many noisy cases the list contains, and from the strong noise of 0.24 rpm. NREL measures the speed at the fast shaft, where the noise is about 150 times smaller.
- After the validation, nothing was tuned again. Otherwise the unseen winds would have become tuning winds.

## 6. Limitations

- One goal and one noise level. Section 7 shows the influence of the goal.
- One set of gains for all winds. The damping limit is reached at 12 and at 25 m/s at once, so fixed gains leave little room. Gain scheduling could remove this conflict (P-03 in the [assumptions](../engineering/assumptions.md)).
- The turbine is the one of the model. Another turbine, on which the blades have more effect, would reduce the damping further.

## 7. What changes with another goal

The weights of the goal are a decision. All stored candidates were rated again with other weights:

| Weights | Kp | Ki | Kd | Filter time | Speed error | Overshoot | Blade travel |
|---|---|---|---|---|---|---|---|
| Balanced: one third for the blades | 36.9 | 1.91 | 55.8 | 0.26 s | 0.64 % | 1.28 % | 16.2°/min |
| Speed first: 15 % for the blades | 37.7 | 2.74 | 60.4 | 0.25 s | 0.63 % | 1.26 % | 16.4°/min |
| Blades first: 65 % for the blades | 15.0 | 0.55 | 32.2 | 0.21 s | 1.04 % | 1.98 % | 12.1°/min |
| *Original gains* | *34* | *1.8* | *67* | *0.10 s* | *0.76 %* | *1.46 %* | *15.2°/min* |

*(Averages over the tuning cases, main search)*

![Trade-off between speed error and blade movement](figures/optimisation_tradeoff_pid.png)

- **More weight on the speed changes little.** The damping limit leaves hardly any room for a stronger controller.
- **More weight on the blades changes a lot.** Gains of less than half the size save a quarter of the blade movement and cost about 60 % more speed error.
- **The longer filter time is part of every good candidate**, whatever the weights are. This is the most reliable result of the search.
- The refinement aimed at the balanced goal only. For the other two rows, a search of their own would find better values.

## 8. Reproduce the results

```matlab
run("experiments/controller_optimisation/runPidOptimisation.m")
run("experiments/controller_optimisation/runSearchRepetition.m")      % also the fuzzy controller
run("experiments/controller_optimisation/runOptimisationValidation.m")
run("experiments/controller_optimisation/runTunedRobustnessCheck.m")
```

Use the tuned controller:

```matlab
experiment = createExperiment("sensor_noise", "pid", ControllerConfig=tunedPidConfig());
results = simulateExperiment(experiment);
plotClosedLoopResults(results, "Tuned PID controller with sensor noise");
```
