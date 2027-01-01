# How the controllers are compared

This document explains how the project compares the fuzzy controller with the PID controller, and which conclusions the comparison allows. The results are in the [evaluation report](../../reports/experiment_reports/performance_evaluation.md), and the measures in [performance measures](performance_metrics.md).

> **The question is not "which controller wins?"** The question is which one has which strengths, under which conditions, and at which price. Nothing in the method expects a certain answer.

## 1. Research questions

| | Question | Answered by |
|---|---|---|
| RQ1 | Which controller holds the rotor speed more accurately in steady wind? | Experiment A |
| RQ2 | How do both react to sudden and gradual wind changes? | Experiments B, C, D |
| RQ3 | Which one is better in turbulence? | Experiment E |
| RQ4 | How sensitive are they to sensor noise and to a wrong sensor? | Experiments F, G, H |
| RQ5 | Which one moves the blades more calmly? | Blade measures in all experiments |
| RQ6 | Do the tuned settings improve on the original ones? | Comparisons C and D |
| RQ7 | Under which conditions is one of them better? | All experiments together |

## 2. Four configurations, four comparisons

| Name | Controller | Settings | Source |
|---|---|---|---|
| `fuzzy_original` | Fuzzy | Original (baseline) | `fuzzyConfig` |
| `pid_original` | PID | Original (baseline) | `pidConfig` |
| `fuzzy_tuned` | Fuzzy | Tuned (optimised) | `tunedFuzzyConfig` |
| `pid_tuned` | PID | Tuned (optimised) | `tunedPidConfig` |

In this project, "original" means the baseline settings from the design by hand, and "tuned" means the settings that the [parameter search](../controller_design/optimisation_methodology.md) selected. ("baseline" is also the name of an older experiment, so this document avoids the word.)

| Comparison | First | Second | What differs |
|---|---|---|---|
| A | Original fuzzy | Original PID | The controller |
| B | Tuned fuzzy | Tuned PID | The controller |
| C | Original fuzzy | Tuned fuzzy | The settings |
| D | Original PID | Tuned PID | The settings |

**Each comparison changes one thing only.** Tuned fuzzy against original PID would mix two causes, so it does not exist here. Every table and every figure names the settings.

**How fair are A and B themselves?**

- The original settings come from two different design methods. The PID gains follow from a calculation with the linear turbine model. The fuzzy ranges come from typical signals and expert rules. Comparison A compares two finished designs, not two principles at their best.
- In comparison B, both controllers were tuned with the same goal and the same winds. This makes B the fairer comparison of the two principles, but only for this goal.
- The effort of the two searches was similar and not equal. The PID search simulated 132 candidates with four parameters in one step. The fuzzy search simulated 208 candidates in two steps, because this controller has more parameters. Section 9 names another difference.

## 3. Identical conditions

Within one case and seed, all four configurations face exactly the same:

- turbine, actuator with its limits and delay, and time step (0.0125 s)
- start speed, start pitch angle and reference
- wind at every single moment, including turbulence
- sensor noise, sensor bias and filter

**This is checked and not assumed.** `checkIdenticalConditions` compares the descriptions of the experiments before the simulations. Afterwards, it compares the recorded wind, noise, bias, reference and start values for every time step. One different bit stops the comparison with an error.

`runComparison` uses the same simulation engine as all earlier milestones. It only selects the controller.

## 4. Experiments

| | Experiment | Cases | Length | Simulations |
|---|---|---|---|---|
| A | Steady wind | 13, 18 and 24 m/s. The rotor starts 5 % too fast, because nothing would happen otherwise | 60 s | 12 |
| B | Sudden wind change | 14 → 16, 18 → 20, 22 → 24 m/s | 70 s | 12 |
| C | Gradual wind change | 13 → 20 and 18 → 24 m/s within 40 s | 90 s | 8 |
| D | Less wind | 20 → 13 m/s within 40 s, 16 → 14 and 25 → 13 m/s at once | 70–90 s | 12 |
| E | Turbulence | Mean 17 and 20 m/s, 10 % turbulence | 600 s | 160 |
| F | Sensor noise | Weak (0.02 rpm), strong (0.24 rpm), strong with filter, at 18 m/s | 120 s | 240 |
| G | Wrong sensor | −2, −1, +1 and +2 % from 20 s on, at 18 m/s | 120 s | 16 |
| H | Combined | Mean 18 m/s with turbulence, strong noise and +1 % bias | 600 s | 80 |

Together 21 cases and 540 simulations. Ten minutes is the usual length for a turbulent wind in wind energy.

**Two choices deserve an explanation:**

- **The drop from 25 to 13 m/s is extreme,** and it was known before that the tuned fuzzy controller loses the rotor there. It is included because leaving it out would hide a weakness. It counts as one of 21 cases and not as a typical wind.
- **The lower turbulent wind was first planned with a mean of 16 m/s.** A check of the 20 winds showed a lowest value of 11.2 m/s. That is below rated wind speed (11.4 m/s), where this turbine needs another kind of control. The mean was raised to 17 m/s. The reason was the wind alone, and no complete simulation existed at that moment. Only a 20 s trial of the program had been run.

## 5. Random winds need repetition

In turbulence, one seed can suit one controller by luck. Every random case is therefore simulated with **20 seeds (301 to 320)**, and all configurations get the same 20.

- The seeds were fixed in `comparisonConfig` before the first result existed.
- They are new. The search used 101 and 102, its validation used 201 to 206, and older experiments used 1. A controller that was fitted to certain winds has no advantage here.
- All random cases use the same seeds. Winds with another mean speed then have the same shape, only larger or smaller. This makes the cases easy to compare, but they are **not independent of each other**. Three cases with the same finding are weaker evidence than three new sets of winds.
- Cases without randomness are simulated once. A repetition would give exactly the same numbers, and a test would be meaningless.

**Why 20?** It is a compromise between certainty and time. 1,500 artificial studies per difference show what the test below can find with 20 pairs. A single test finds a difference of 0.7 standard deviations in 8 of 10 studies. In the least favourable case of the correction for many tests, it must be 1.1 standard deviations. These are standard deviations of the paired differences. Smaller differences can be missed.

## 6. Three different statements

| Statement | Question | Here |
|---|---|---|
| Descriptive statistics | What was measured? | Mean, median, standard deviation, minimum, maximum |
| Statistical significance | Could it be chance? | Paired test and confidence interval |
| Practical significance | Does it matter? | Smallest relevant difference |

They are easily confused. With identical winds, a tiny difference that appears in all 20 seeds is highly significant and still irrelevant for a turbine.

### The test

Both controllers faced the same 20 winds, so their results are **paired**: one difference per seed. The wind itself, which makes one seed harder than another, cancels out.

The project uses the **Wilcoxon signed-rank test** (two-sided). It sorts the differences by size and asks whether the larger ones prefer one direction. Reasons for this test:

- It does not need normally distributed differences. Measures such as the largest error often have outliers.
- For up to 50 pairs, the exact probability can be counted. No approximation is needed.
- It uses more information than only counting which controller won how often.

It assumes that the pairs are independent and that the differences are roughly symmetric around their centre.

**Six measures are tested:** RMSE, MAE and largest error of the speed, power fluctuation, blade travel and changes of direction. With 6 measures and 6 random cases, each comparison contains 36 tests. At a 5 % level, about two of them would be "significant" by pure chance. The **Holm correction** raises the p-values so that the chance of even one false alarm among the 36 stays below 5 %.

### What counts as relevant

| Measure | Smallest relevant difference | Origin |
|---|---|---|
| RMSE and MAE of the speed | 0.1 % of rated | A tenth of the size that is ordinary for this turbine. The sizes are those of the parameter search |
| Largest speed error | 0.3 % of rated | The same |
| Power fluctuation | 0.1 % of rated | The same |
| Blade travel | 1.5° per minute | The same |
| Changes of direction | 6 per minute | One every ten seconds |

These limits are decisions of the project and no standard. They were fixed before the results.

### The findings in the tables

| Finding | Meaning |
|---|---|
| relevant | Large enough to matter and, in a random case, also significant. Only this finding names a better controller |
| small | Real, but too small to matter |
| equal | Not significant, and the confidence interval excludes a difference that matters |
| not shown | Not significant, but a difference that matters is still possible. **This does not mean "equal"** |
| stopped | At least one controller did not reach the end of the simulation |

## 7. Failures are results

Every simulation keeps its row in the tables:

| Status | Meaning |
|---|---|
| completed | Reached the end and passed all physical checks |
| stopped | The rotor left the range of the turbine model, for example because it became too slow |
| invalid | A physical check failed. This would be an error of the program |
| failed | The simulation ended with an error message |

A run that was not completed has no measures, because numbers from the time before the failure would look too good. Every summary states how many simulations were planned and how many were completed. If a random case loses seeds, the means of this case are too optimistic, and the report must say so.

## 8. How to repeat everything

All commands need an initialised session (`startup`). The scripts are in `experiments/controller_comparison`:

| Script | Content | Time |
|---|---|---|
| `runDeterministicComparisons` | Experiments A, B, C, D and G | About four minutes |
| `runTurbulenceComparison` | Experiment E | About an hour |
| `runNoiseComparison` | Experiment F | About 15 minutes |
| `runCombinedComparison` | Experiment H | About half an hour |
| `runTimingComparison` | Calculation times | About two minutes. Nothing else should run at the same time |
| `runComparisonReport` | All tables and figures from the stored results | About three minutes |
| `runCauseAnalysis` | Calculations and additional simulations that test possible reasons for the differences | About three minutes |
| `runAllComparisonExperiments` | Everything | About two hours |

The first four do not depend on each other and can run in separate MATLAB sessions. One case can be repeated with its name:

```matlab
runComparisonCases("step_14_16")
```

Results are stored in `results/comparison` with date and time in the name, so nothing is overwritten. Each file contains the settings, the seeds and the code version. `loadComparison` refuses a file when `comparisonConfig` has changed since then.

The same seeds give exactly the same numbers again, except for the calculation times.

## 9. Limits of the method

- **One turbine model.** It has one rotating mass and no bending blades, no tower and no waves. Nothing here is a validation with a real turbine.
- **One goal for the tuning.** Other weights between speed and blades lead to other tuned controllers and possibly to other winners.
- **One design per controller type.** Other rules, more membership functions or PID gains that change with the wind could behave differently.
- **Artificial disturbances.** The turbulence has a realistic spectrum, but the same wind everywhere on the rotor. Noise and bias are simple models.
- **Only wind above rated speed.** Start, stop and partial load are not part of the project.
- **20 seeds describe these six situations.** They do not represent a year of wind.
- **The two searches had slightly different conditions.** The PID search required a minimum damping at every wind speed. No simple formula exists for the fuzzy controller, so its search had no such condition.
