# PID tuning

This document explains how the PID gains were found, how the turbine behaves with them, and how far the result can be trusted.

> **The gains are tuned, not optimal and not validated.** They were derived from the turbine model and checked in simulations without noise or turbulence. Other gains may be better.

[PID controller](pid_controller.md) explains the controller itself.

## 1. Status of the gains

| Set | Kp | Ki | Kd | Status |
|---|---|---|---|---|
| Initial test gains | 20 | 1.0 | 32 | Calculated for 18 m/s, used for development |
| **Tuned gains** | **34** | **1.8** | **67** | **In use**, `gainStatus = "tuned"` |
| Gains from a search with noise and turbulence | 37 | 1.9 | 56 | Better with a noisy sensor and worse with an exact one. With a filter time of 0.26 s instead of 0.1 s. Not the default, see [PID tuning by search](pid_optimisation.md) |
| Final validated gains | – | – | – | **Do not exist.** All checks use the same turbine model |

*(Units: °/s per rad/s, °/s per rad, °/s per rad/s²)*

## 2. Two terms that are needed

- **Natural frequency:** how fast the speed reacts to a disturbance. A high value means a quick reaction and much blade movement.
- **Damping ratio:** how quickly swings die out. At 1, there is no swing at all. At 0.4, each swing has about 6 % of the size of the previous one. At 0, the rotor swings forever, and below 0 the swings grow.

The targets are a natural frequency of **0.6 rad/s** and a damping ratio of **0.7**. NREL used the same values for the pitch controller of this turbine (pp. 22–25 of the report).

## 3. Why no generic tuning formula

Recipes such as Ziegler-Nichols increase the gain until the system swings and then derive all three gains. They do not fit this task:

- They assume a system that always reacts in the same way. Here, the effect of pitch depends strongly on the wind.
- They assume the usual roles of P, I and D. In this project they are shifted by one place, as the [controller document](pid_controller.md) explains.

MATLAB's `pidtune` needs Control System Toolbox, which is not installed and is optional for this project. The calculation is short enough to do it directly, and then every step can be explained.

## 4. Tuning procedure

### Step 1: measure the turbine

`linearizeTurbine` changes speed and pitch by a tiny amount and observes the acceleration of the rotor:

| Wind | Pitch angle in balance | Rotor corrects itself within | Effect of 1° of pitch |
|---|---|---|---|
| 12 m/s | 3.60° | 19.5 s | 0.053 rpm per second |
| 14 m/s | 8.60° | 9.7 s | 0.114 rpm per second |
| 18 m/s | 14.79° | 4.2 s | 0.195 rpm per second |
| 25 m/s | 23.02° | 1.8 s | 0.314 rpm per second |

**This is the core of the problem.** At 25 m/s, the same movement of the blades has 5.9 times more effect than at 12 m/s. One fixed set of gains is always a compromise.

### Step 2: calculate initial gains

Close to its balance, the rotor follows a simple equation. `calculatePidGains` solves it for the gains that give the chosen natural frequency and damping. The integral gets a recovery rate of 0.06 per second, ten times slower than the natural frequency, so that it does not disturb the other two parts.

The first calculation used 18 m/s, the middle of the wind range. Rounded, it gives the initial test gains of 20, 1.0 and 32.

### Step 3: check every wind speed

`calculateLoopDamping` calculates the damping at any wind speed. It includes what step 2 leaves out: the lag of the actuator, the derivative filter and the time between two updates.

![Damping of the closed loop](figures/pid_tuning_damping.png)

The initial gains are good in the middle and too weak in low wind, where the damping is only 0.23. The proportional part alone is poor everywhere. P and I without D are even unstable at 12 and 14 m/s, with a damping of −0.05 and −0.02.

### Step 4: find the best compromise

The same calculation for other design wind speeds:

| Designed for | Kp | Ki | Kd | Lowest damping from 12 to 25 m/s |
|---|---|---|---|---|
| 13 m/s | 44.3 | 2.33 | 89.2 | 0.36, at 25 m/s |
| **14 m/s** | **34.4** | **1.81** | **66.8** | **0.40, at 12 m/s** |
| 15 m/s | 28.6 | 1.50 | 53.3 | 0.34, at 12 m/s |
| 16 m/s | 24.8 | 1.31 | 44.8 | 0.30, at 12 m/s |
| 18 m/s | 20.1 | 1.06 | 32.5 | 0.23, at 12 m/s |

Higher gains help in low wind and harm in high wind. **14 m/s gives the best worst case**, because both ends are then almost equally good. Rounded to two digits, this gives 34, 1.8 and 67. More digits would suggest a precision that does not exist.

### Step 5: simulate

The calculation is valid for small deviations only. The complete model checks it with sudden wind changes of 1 m/s:

![Tuning steps](figures/pid_tuning_steps.png)

| Gains | Wind | Highest | Lowest | Within 1 % | Blade travel |
|---|---|---|---|---|---|
| P only | 12.5 → 13.5 m/s | +4.01 % | −3.67 % | Not within 40 s | 21.57° |
| Initial | 12.5 → 13.5 m/s | +2.70 % | −1.23 % | 11.3 s | 5.04° |
| Designed for 13 m/s | 12.5 → 13.5 m/s | +1.57 % | −0.21 % | 2.7 s | 3.78° |
| **Tuned** | 12.5 → 13.5 m/s | **+1.85 %** | **−0.40 %** | **3.5 s** | **3.93°** |
| P only | 24 → 25 m/s | +2.55 % | −1.29 % | 6.7 s | 3.29° |
| Initial | 24 → 25 m/s | +1.64 % | −0.17 % | 2.3 s | 1.25° |
| Designed for 13 m/s | 24 → 25 m/s | +1.08 % | −0.07 % | 0.9 s | 1.97° |
| **Tuned** | 24 → 25 m/s | **+1.22 %** | **−0.09 %** | **1.2 s** | **1.62°** |

The gains designed for 13 m/s hold the speed even better. They were not chosen, because they move the blades 22 % more at 25 m/s and have less damping left there. This is a decision and not a proof.

### Step 6: check the integral

More integral reduces the error while the wind rises, and it costs damping. Ki = 1.8 removes 85 % of this error and keeps the damping above 0.4. The [controller document](pid_controller.md) shows the table.

## 5. Tuning assumptions

- **The turbine model is correct.** In this model, pitch has less effect than in the NREL report, as the [turbine model](../engineering/turbine_model.md) explains. On a turbine with a stronger effect, these gains would react more strongly than intended.
- **The actuator has a lag of 0.3 s** (A-15 in the [assumptions](../engineering/assumptions.md)).
- **The wind stays between 12 and 25 m/s.**
- **The measured speed is exact.** There is no noise and no delay.
- **The worst wind speed counts.** Another goal, such as the least blade movement, would lead to other gains.

## 6. Observed behaviour

### The scenarios

These scenarios were **not** used for tuning. In software terms, the wind changes of 1 m/s were the training data and the scenarios are the test data.

| Scenario | Highest speed | Lowest speed | Within 1 % | Electrical power |
|---|---|---|---|---|
| Constant 18 m/s, starts 5 % too fast | 12.705 rpm (start) | 12.053 rpm (−0.39 %) | after 2.7 s | 4.980 to 5.250 MW |
| Step from 14 to 16 m/s | 12.466 rpm (+3.03 %) | 12.060 rpm (−0.33 %) | 3.1 s after the step | 4.983 to 5.151 MW |
| Ramp from 13 to 20 m/s in 40 s | 12.205 rpm (+0.87 %) | 12.046 rpm (−0.45 %) | always | 4.978 to 5.044 MW |
| Ramp from 20 to 13 m/s in 40 s | 12.184 rpm (+0.70 %) | 12.047 rpm (−0.44 %) | always | 4.978 to 5.035 MW |

The commands stay between −0.43 and 3.58°/s, so neither the controller nor the actuator reaches a limit.

A fifth scenario with several changes in a row was added later. [Simulation scenarios](../engineering/simulation_scenarios.md) describes it.

![Wind step](figures/closed_loop_wind_step_pid.png)

![Wind ramp down](figures/closed_loop_wind_decrease_pid.png)

**The last part takes long.** At the end of the runs, the speed is between 12.087 and 12.116 rpm and not exactly 12.1. The remaining error fades with a time constant of about 16 s. This is the recovery rate chosen in step 2 and not a numerical error.

### Across the wind range

Sudden changes of 2 m/s:

| Wind | Highest | Lowest | Within 1 % |
|---|---|---|---|
| 12 → 14 m/s | +3.95 % | −0.68 % | 4.1 s |
| 14 → 12 m/s | +1.78 % | −3.42 % | 13.5 s |
| 18 → 20 m/s | +2.63 % | −0.23 % | 2.3 s |
| 20 → 18 m/s | +0.24 % | −2.51 % | 2.5 s |
| 23 → 25 m/s | +2.45 % | −0.19 % | 1.7 s |
| 25 → 23 m/s | +0.19 % | −2.38 % | 1.9 s |

Low wind is the hardest case, because the blades have the least effect there.

### With another actuator

| Response time | Damping at 13 m/s | Damping at 25 m/s |
|---|---|---|
| 0.20 s | 0.60 | 0.54 |
| **0.30 s** (assumed) | **0.58** | **0.45** |
| 0.45 s | 0.52 | 0.38 |
| 1.20 s (four times the assumption) | 0.17 | 0.25 |

The rotor settles in all eight simulations. At 1.2 s, the swings last clearly longer.

### With another time step

Half the time step changes the speed after the wind step by at most 0.0009 rpm, and eight times the time step by 0.015 rpm. The time step is therefore not critical.

### Can the calculation be trusted?

For P alone at 18 m/s, `calculateLoopDamping` predicts a damping of 0.09. The swings of the complete simulation fade with the same value. `PidClosedLoopTest` repeats this check.

## 7. Limitations

- **Not optimal.** The procedure compares a few designs along one line. A [later search](pid_optimisation.md) examined more combinations.
- **Tuned without noise and turbulence.** The derivative gain of 67 is high. The [experiments with a noisy sensor](../engineering/sensor_measurement_modelling.md) show the price: the command is often at its limit.
- **One set of gains for every wind speed.** The damping ranges from 0.41 at 12 m/s to 0.83 at 15 m/s.
- **Extreme wind changes are not covered by the calculation.** It ignores all limits.
- **No loads.** More blade movement means more wear, and this model cannot measure it.
- **Different tuning effort.** These gains were calculated for this turbine, and the original fuzzy controller was not tuned. The [tuned versions](optimisation_methodology.md) of both controllers come from the same kind of search.

## 8. Future tuning opportunities

1. **Gain scheduling:** reduce the gains as the pitch angle grows, as NREL does. This addresses the main weakness, the different effect of pitch. It is proposed as a second baseline (P-03 in the [assumptions](../engineering/assumptions.md)).
2. **Filter time and derivative gain** together, with sensor noise. Done in [PID tuning by search](pid_optimisation.md).
3. **A faster integral** for a shorter last part, in exchange for more overshoot.
4. **A systematic search** with a clearly defined goal, which weighs speed error against blade movement. Done, see point 2.

## 9. Reproduce the results

```matlab
run("experiments/pid_controller/runAllPidExperiments.m")
```

| Script | Content |
|---|---|
| `runGainCalculation.m` | Steps 1 to 4 |
| `runTuningSteps.m` | Steps 5 and 6, and the proportional part alone |
| `runPidScenarios.m` | The five scenarios, with two figures each |
| `runDerivativeFilterCheck.m` | Benefit and price of the filter |
| `runAntiWindupCheck.m` | Large wind drops with and without protection |
| `runPidRobustnessCheck.m` | Wind range, actuator lag and time step |

No toolbox is needed.
