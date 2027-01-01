# How the controllers are tuned

Tuning means choosing the numbers inside a controller, such as the gains of the PID controller. This document explains how the project lets the computer search for better numbers, and how it avoids fooling itself. The results are in [PID tuning by search](pid_optimisation.md) and [fuzzy tuning by search](fuzzy_optimisation.md).

> **"Tuned" does not mean "best possible".** A search finds the best of the candidates that it tried, for one goal and one set of test winds. Another goal leads to other numbers.

## 1. What "better" means

A controller that holds the rotor speed perfectly sounds ideal. It would get there by moving the blades all the time, which wears out bearings and motors. So there are two sides:

| Side | Wants | Price |
|---|---|---|
| Control quality | Speed and power close to their rated values | Fast and frequent blade movement |
| Blades | Little and calm movement | The speed deviates more, and for longer |

Three effects make this more than a simple balance:

- **Strong reactions can make things worse for both sides.** The blades need about 0.3 s to follow a command. A controller that reacts too strongly corrects an error that no longer exists, and the rotor starts to swing.
- **Noise looks like a change of speed.** A controller that reacts to quick changes also reacts to random measurement errors. Good anticipation and calm blades therefore contradict each other when the sensor is poor.
- **The turbine changes with the wind.** The same pitch movement has 5.9 times more effect at 25 m/s than at 12 m/s. What is calm in low wind can be nervous in strong wind.

## 2. The measures

`calculatePerformanceMetrics` turns one simulation into numbers. It always uses the **actual** rotor speed. A controller with a wrong sensor cannot look good by believing its own measurement.

| Part of the score | Measure | Counts as 1 | Why this size | Weight |
|---|---|---|---|---|
| Speed | Root mean square error (RMSE) of the speed | 1 % | The band in which the rotor counts as settled | 0.30 |
| Overshoot | Largest speed above the reference after the disturbance | 3 % | What both original controllers show after 2 m/s more wind | 0.15 |
| Settling | Time until the speed stays within ±1 % | 10 s | NREL's design goal for this turbine gives 4 / (0.7 · 0.6 rad/s) = 9.5 s | 0.10 |
| Power | Standard deviation of the electrical power | 1 % | As for the speed | 0.10 |
| Pitch activity | Distance that the blades turn, in both directions | 15° per minute | What both original controllers need in 10 % turbulence | 0.25 |
| Limits | Time in which the controller asks for 8°/s or more, plus the time at an angle limit | 20 % of the time | Project choice | 0.10 |

More measures are recorded but do not count, for example the integral of the absolute error (IAE), the largest error and the undershoot. Counting them as well would count the same mistake several times.

### How each one is defined

- **RMSE:** square every error, average, take the root. One error of 4 % counts more than four errors of 1 %.
- **Overshoot:** counting begins at the disturbance. If the rotor already starts away from its reference, counting begins when it first reaches it. Otherwise the start value would count, which no controller can change. In wind that changes all the time, it is the largest speed above the reference in the whole run.
- **Settling time:** measured from the disturbance to the last moment outside the band. A rotor that is still outside at the end gets the complete remaining time. With turbulence or noise, the disturbance never ends, so there is no settling time. The other parts then share its weight.
- **Power:** generator torque is constant in this model, so electrical power is proportional to rotor speed. The RMSE of the power would repeat the RMSE of the speed. The standard deviation adds something new: how *uneven* the power is.
- **Limits:** the PID controller cuts its own command at 8°/s. The measure looks at the value before this cut, which is what the controller really wanted.

### Requests and violations are different things

A controller may **ask** for 20°/s. The actuator never **moves** faster than 8°/s. Requests cost points, because a controller that is always at its limit no longer controls. Real violations would mean an error in the simulation. They are checked in every run, and a candidate with a violation is thrown out.

## 3. The score

```
J = Σ weight · (measure / size that counts as 1) / Σ weight
```

Smaller is better, and 0 would be perfect.

**Why divide first?** Without it, 15 degrees per minute would weigh more than 1 % of speed error only because 15 is the larger number. After the division, a 1 always means "as large as is ordinary for this turbine". The sizes are fixed and the same for both controllers and all winds. They were set after looking at the original controllers and before the first search.

**Several winds:** the score is averaged within each kind of wind, and then over the kinds. Two noisy runs with different random numbers count as much as one wind step.

**The weights are a decision.** Two thirds for the quality of the control and one third for the blades is one reasonable choice. An operator with expensive bearings would choose differently. `runWeightSensitivity.m` therefore rates all stored candidates again with other weights. It shows how much the selected numbers depend on this choice.

## 4. Conditions that no score can replace

Some candidates are rejected before the first simulation, which takes about 0.03 s instead of several seconds:

| Condition | Controller | Reason |
|---|---|---|
| The checks of `validatePidConfiguration` and `validateFuzzyConfiguration` | Both | No negative gains, no malformed functions, no command beyond the actuator |
| Damping ratio of at least 0.3 at every wind speed from 12 to 25 m/s | PID | Each swing must shrink to about 14 % of the one before. The tuning winds cover only a part of the range, and this covers all of it |
| Neighbouring membership functions cross between 0.25 and 0.75 | Fuzzy | No gaps, and no two words with the same meaning |

There is no simple formula for the damping of the fuzzy loop. Its reserve can only be tested by simulation, which the validation does. **This gap had consequences:** the tuned fuzzy controller swings with a sensor filter, as its [document](fuzzy_optimisation.md) shows.

During the simulations, a candidate **fails** when the rotor leaves the range of the turbine model, when a signal is not a finite number, or when one of seven physical checks is not passed. Rejected and failed candidates get the score "infinite", so they can never be selected. They stay in the history with the reason.

**Never changed by a search:** the actuator limits, the turbine, the time step, the number of membership functions, the nine rules, and the anti-windup settings. The limit of the integral could not be tuned in a meaningful way, because it is hardly ever reached in these winds.

## 5. The search method

### Which methods were possible

| Method | Needs | Decision |
|---|---|---|
| Grid search | Nothing | Not used. Ten values for each of four parameters are 10,000 candidates, or about a day |
| **Random search, evenly spread** | Nothing | **Step 1** |
| **Nelder-Mead** (`fminsearch`) | Nothing, part of MATLAB | **Step 2** |
| Particle swarm, genetic algorithm | Global Optimization Toolbox, **not installed** | Not implemented |
| `tunefis` of Fuzzy Logic Toolbox | Its methods need the same missing toolbox | Not implemented |

### Step 1: look everywhere

Latin hypercube sampling divides the range of every parameter into as many parts as there are candidates, and uses each part exactly once. Think of a Sudoku: no row and no column has the same number twice. Pure chance would leave gaps and clusters.

Gains and scales are searched in **factors**. The step from 10 to 20 is as important as the step from 50 to 100, because both double the reaction.

### Step 2: improve the best one

Nelder-Mead works like a small group of hikers in fog who look for the lowest point. With four parameters, there are five hikers. They compare their heights, and the highest one walks through the middle of the others to the opposite side. If it is lower there, it goes further. If not, the group moves closer together.

The method needs no derivatives. That matters here, because a score from simulations with limits and noise has no smooth slope.

`fminsearch` does not know bounds. A candidate beyond a bound is mirrored back inside, like a ball from a wall.

### Limits of the method

- **It can end in a local valley.** The hikers see only their surroundings. Step 1 makes this less likely but does not exclude it. This is why `runSearchRepetition.m` repeats the search with other random candidates.
- **It finds no proof.** No result here is called optimal.
- **It is sensitive to many parameters.** With six parameters, 60 samples are thin.

### Computing time

Measured in R2026b, with two to four searches running in parallel:

| Search | Candidates | Simulated | Per simulated candidate | Total |
|---|---|---|---|---|
| PID, seed 1 | 547 | 132 | 8.8 s | 19 min |
| PID, seed 2 | 493 | 97 | 9.2 s | 15 min |
| Fuzzy scales, seed 1 | 101 | 101 | 17.5 s | 29 min |
| Fuzzy scales, seed 2 | 100 | 100 | 10.6 s | 18 min |
| Fuzzy shapes, seed 1 | 121 | 107 | 10.2 s | 18 min |

The first version of the PID search allowed only 260 candidates. It ended while the score was still falling, so the limit was raised to 550 before the final searches. The times differ because the number of parallel searches changed.

The [evaluation report](../../reports/experiment_reports/performance_evaluation.md) compares the tuned controllers with each other and with the original ones, in winds that no search and no validation has used.

These decisions keep the time low:

| Measure | Effect |
|---|---|
| Check the rules of section 4 first | Three quarters of the PID candidates cost almost nothing |
| Short tuning runs | 325 simulated seconds per candidate |
| Two steps for the fuzzy controller | Three and six parameters instead of nine at once |
| No candidate is simulated twice | The history is searched first |
| Every measure is stored | Other weights need no new simulation |

## 6. Tuning and validation are separate

A student who knows the exam questions in advance can get a good mark without understanding anything. The same happens to a controller that is judged by the winds it was tuned with. This is called **overfitting**.

| | Tuning cases: the search may see them | Validation cases: kept until the end |
|---|---|---|
| Constant wind | 18 m/s, rotor starts 5 % too fast | – |
| Steps | 14 → 16 m/s | 14 → 12 m/s and 22 → 24 m/s |
| Gradual changes | 13 → 20 m/s | 20 → 13 m/s, and four changes in a row |
| Turbulence | 18 m/s, 60 s, seeds 101 and 102 | 16 and 20 m/s, 120 s, seeds 201 to 204 |
| Sensor noise | 18 m/s, 40 s, seeds 101 and 102 | 14 and 22 m/s, 60 s, seeds 201 and 202 |
| Noise with sensor filter | – | 18 m/s, seed 203 |
| Turbulence, noise and bias together | – | 18 m/s, 200 s, seeds 205 and 206 |

- **A seed selects the random numbers.** The same seed always gives the same wind, so every candidate faces exactly the same conditions. Two seeds per kind keep a candidate from winning through one lucky wind.
- `ParameterSearchTest` checks that no seed and no wind appears on both sides.
- The validation ran after the parameters had been selected, and nothing was changed afterwards.
- **A better average is not enough.** Before a tuned version can replace the original, every case that became worse needs an explanation. Here, both explanations spoke against it: less damping for the PID controller, and endless swings with a sensor filter for the fuzzy controller.

**What this cannot show:** both sides use the same turbine model, actuator model and noise level. Validation here means "other winds", not "a real turbine".

## 7. From a study to a configuration

```mermaid
flowchart TD
    O[pidConfig, fuzzyConfig<br>original, never changed] --> B[runBaselineRecords]
    O --> S[searchParameters]
    C[optimisationConfig<br>goal, bounds, cases] --> S
    S --> K[checkCandidate] --> E[evaluateCandidate] --> SIM[simulateExperiment<br>the only simulation]
    SIM --> M[calculatePerformanceMetrics] --> J[calculateObjective] --> S
    S --> H[saveStudy<br>every candidate]
    H --> T[tunedPidConfig, tunedFuzzyConfig]
    T --> V[runOptimisationValidation]
    O --> V
```

| Task | Where |
|---|---|
| Goal, bounds, cases | `config/optimisationConfig.m` |
| Search and candidates | `src/optimisation` |
| Measures and score | `calculatePerformanceMetrics`, `calculateObjective` in `src/evaluation` |
| Selected parameters | `config/tunedPidConfig.m`, `config/tunedFuzzyConfig.m` |
| Stored studies | `results/optimisation/NAME`, one `.mat` file and one `.csv` table per run |

- **The originals stay in place.** `createController("pid")` still uses `pidConfig`. A tuned controller must be asked for:

  ```matlab
  experiment = createExperiment("sensor_noise", "pid", ControllerConfig=tunedPidConfig());
  results = simulateExperiment(experiment);
  ```

- **Every tuned value can be traced back.** The second output of `tunedPidConfig` and `tunedFuzzyConfig` names the study, its seed, the original values and both scores.
- **A study can be repeated.** Its file contains the goal, the bounds, all cases with their seeds, the original configuration and the code version.

## 8. Repeat the tuning

```matlab
run("experiments/controller_optimisation/runAllOptimisationExperiments.m")
```

| Script | Content |
|---|---|
| `runBaselineRecords.m` | Rates and stores both original controllers |
| `runPidOptimisation.m` | The search for the PID controller |
| `runFuzzyScalingOptimisation.m` | First step for the fuzzy controller |
| `runFuzzyShapeOptimisation.m` | Second step, starts from the result of the first |
| `runSearchRepetition.m` | The same searches with other random candidates |
| `runSearchFigures.m` | Figures of all searches, without simulations |
| `runWeightSensitivity.m` | Other weights, and the trade-off figures |
| `runParameterInfluence.m` | One tuned value at a time, to see which one causes what |
| `runOptimisationValidation.m` | Original against tuned in unseen cases |
| `runTunedRobustnessCheck.m` | Slower actuator, very large wind drops, and the delay of the sensor filter |

Another goal, other bounds or another wind need a change in `optimisationConfig.m` and nothing else.
