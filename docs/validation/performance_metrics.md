# Performance measures

`calculatePerformanceMetrics` turns one simulation into numbers. This document says what each number means, how it is calculated and when it means nothing. The results are in the [evaluation report](../../reports/experiment_reports/performance_evaluation.md).

> **No single number says which controller is better.** A small speed error can be bought with restless blades. Speed, power, blades and requests must always be read together.

## 1. Rules for all measures

- **The truth counts, not the sensor.** All speeds are the actual speed of the rotor. A controller with a wrong sensor cannot look good by believing its own measurement.
- **Percent of rated.** Speed errors are divided by the reference of 12.1 rpm, and powers by the rated 5 MW. An error of 1 % is 0.121 rpm or 50 kW.
- **Evaluation starts at the disturbance.** Everything before it is ignored, because nothing happens there.
- **Every value counts for the time around it.** Means use the time steps as weights, and integrals use the trapezoidal rule. Results with unequal time steps are therefore treated correctly.
- **Nothing missing is replaced with zero.** Zero would look like perfect control.

| Problem in the data | Reaction |
|---|---|
| A needed signal is missing | Error `missingSignal` |
| NaN or Inf in a signal | Error `nonFiniteValue` |
| Signals with different lengths | Error `sizeMismatch` |
| Time does not increase | Error `invalidTime` |
| No data after the disturbance | Error `emptyRange` |
| The simulation has no electrical power | All power measures are NaN, the others are complete |
| The simulation stopped early | Warning `incompleteSimulation` and `isComplete = false`. The comparison then shows no measures at all for this run |

## 2. Speed

The error is `e = 100 · (actual speed − reference) / reference`. Positive means too fast.

| Measure | Formula | Unit | What it tells |
|---|---|---|---|
| RMSE | `√(mean of e²)` | % | Typical error. One error of 4 % counts more than four errors of 1 % |
| MAE | `mean of abs(e)` | % | Typical error, with the same weight for all errors |
| IAE | `∫ abs(e) dt` | % · s | Like the MAE, but not divided by the time |
| ISE | `∫ e² dt` | %² · s | Like the RMSE, but not divided by the time |
| Largest error | `max of abs(e)` | % | The worst moment |
| Mean error | `mean of e` | % | Is the rotor too fast or too slow on average? |

- **RMSE and MAE together show the kind of error.** When the RMSE is much larger than the MAE, a few large errors dominate.
- **IAE and ISE grow with the length of a simulation.** They can only be compared between runs of the same length. Within one case, they rank the controllers exactly like MAE and RMSE, so they add no independent evidence.
- **The mean error hides swinging.** A rotor that is 3 % too fast and then 3 % too slow has a mean error of zero.

## 3. Reaction to a disturbance

| Measure | Definition |
|---|---|
| Overshoot | Largest speed above the reference after the disturbance (%) |
| Undershoot | Largest speed below the reference (%) |
| Rise time | Time in which a start error shrinks from 90 % to 10 % of its size (s) |
| Peak time | Time from the disturbance to the largest error (s) |
| Settling time | Time from the disturbance until the speed stays within ±1 % (s) |
| Recovery time | Time from the **end** of the disturbance until the speed stays within ±1 % (s) |

If the rotor already starts away from its reference, overshoot is counted from the first moment at the reference. Otherwise the start value would be counted, which no controller can change.

### When they have a meaning

These measures come from tests in which a system moves from one steady state to another. Some of them make no sense in other situations, so `keepMeaningfulMeasures` removes them:

| Situation | Rise time | Overshoot, undershoot | Peak time | Settling time | Recovery time |
|---|---|---|---|---|---|
| Starts too fast in constant wind | ✓ | ✓ | – | ✓ | – |
| Wind changes at once | – | ✓ | ✓ | ✓ | ✓ (equal) |
| Wind changes gradually | – | ✓ | ✓ | – | ✓ |
| Turbulence, noise, wrong sensor | – | – | – | – | – |

- **Rise time** normally describes how quickly an output follows a new reference. The reference never changes here. Only the start at a wrong speed is similar.
- **Turbulence and noise never end,** so nothing can settle. The largest error describes the extremes instead.
- **A rotor that has not settled has no settling time.** It is then NaN and not the length of the simulation.

## 4. Power

The deviation is `p = 100 · (electrical power / 5 MW − 1)`.

| Measure | Formula | Unit |
|---|---|---|
| Power RMSE | `√(mean of p²)` | % |
| Mean and largest deviation | `mean of p`, `max of abs(p)` | % |
| Fluctuation | Standard deviation of the power | % |
| Integrated deviation | `∫ abs(p) dt` | % · s |

**Electrical power, not aerodynamic power.** Aerodynamic power is what the rotor captures from the wind, and it follows every gust. Electrical power is what the generator delivers. Rated electrical power (5 MW) is a published value of the turbine, so no reference had to be invented.

**These measures add little in this model.** The generator torque is constant above rated wind speed, so electrical power is proportional to rotor speed. Its RMSE repeats the RMSE of the speed. Only the fluctuation is different, because it ignores a constant offset. A model with variable torque would change this.

## 5. Blades

Requests and movements are different things. A controller may ask for 20°/s, but the blades never turn faster than 8°/s.

| Measure | Meaning | Unit |
|---|---|---|
| Blade travel | Distance turned in both directions | ° |
| Blade travel per minute | The same for runs of different lengths | °/min |
| Fastest, mean and RMS pitch rate | How quickly the blades really turn | °/s |
| Standard deviation of the pitch angle | How far the blades move around their mean. Mostly decided by the wind | ° |
| Changes of direction per minute | How restless the movement is | 1/min |
| Time at the fastest pitch rate | Share of the time with at least 99 % of 8°/s. With its delay, the actuator never reaches the limit completely | % |
| Time at an angle limit | Share of the time at 0° or 90° | % |
| Requests at or above 8°/s | Share of the time in which the controller wants more than the actuator can do | % |
| RMS and travel of the requests | What the blades would do if they followed every request | °/s, °/min |

### Changes of direction need a tolerance

A rounding error also changes the direction. `countPitchReversals` therefore counts a movement in the other direction only when it is larger than **0.1°**, measured from the last turning point. This is the furthest that the blades can turn within one time step (8°/s · 0.0125 s). Another tolerance gives other numbers, so the count is only useful for comparisons with the same tolerance.

**Travel and changes of direction are signs of wear and not wear itself.** Real wear depends on forces in the bearings, which this model does not contain.

## 6. Calculation time

| Measure | How it is measured |
|---|---|
| Time per controller update | `measureControllerTime` gives the controller all measurements of a simulation once more, without turbine and actuator |
| Time per simulation | The complete loop for 60 s of turbulent wind |

Both are repeated ten times after one round of warming up, and the configurations take turns. The times depend on the computer, on MATLAB and on other programs. They compare two programs of this project. They do **not** show how fast a controller runs on the hardware of a turbine.

## 7. Repeated simulations

`calculateTrialStatistics` describes a measure over several random winds:

| Number | Meaning |
|---|---|
| Mean, median | The typical result. A large distance between them shows outliers |
| Standard deviation | How much one run differs from another |
| Minimum, maximum | The best and the worst run |
| 95 % confidence interval | Where the mean of very many such runs probably is. It uses Student's t distribution: `mean ± t · standard deviation / √n` |

The interval describes the uncertainty of the **mean**. Single runs lie outside it much more often. It assumes that the runs are independent, which different seeds ensure, and that their mean is roughly normally distributed, which is reasonable for 20 runs without extreme outliers.

How two controllers are compared with these numbers is explained in the [comparison method](controller_comparison_methodology.md).

## 8. How the calculations are checked

`PerformanceMetricsTest` uses signals with a known result. A constant error of 2 % must give an RMSE of exactly 2 %, and a sine with a height of 3 % must give `3/√2` and an MAE of `3 · 2/π`. `TrialStatisticsTest` compares the statistics with published tables and with cases that can be counted by hand.
