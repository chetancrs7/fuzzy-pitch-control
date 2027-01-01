# Scaling and normalisation

The fuzzy system works only with values from -1 to 1. This document explains how physical values are converted to this range and back, and why the constants have their values.

## 1. Equations

**Inputs** (`src/fis/normalizeFuzzyInputs.m`):

```
speed error         e  = omega − omega_ref                 (rad/s)
error rate          de = d(e)/dt                           (rad/s^2)

normalised error    e_norm  = clip(e  / E_max, −1, 1)      (no unit)
normalised rate     de_norm = clip(de / D_max, −1, 1)      (no unit)
```

**Output** (`src/fis/scalePitchRateOutput.m`):

```
pitch-rate command = normalised output × pitch-rate scale  (deg/s)
```

`clip` keeps a value between the two limits: 1.7 becomes 1, and -3 becomes -1.

## 2. Constants

| Symbol | Name in `fuzzyConfig` | Value | In everyday units | Label |
|---|---|---|---|---|
| E_max | `scaling.maxSpeedError` | 0.1267 rad/s | 1.21 rpm, or 10 % of rated speed | **Assumed** |
| D_max | `scaling.maxSpeedErrorRate` | 0.05 rad/s² | 0.48 rpm per second | **Assumed** |
| Pitch-rate scale | `scaling.pitchRateScaleDeg` | 8°/s | Fastest movement of the actuator | **Assumed**, equal to a verified limit |

**These are design choices, not NREL values.** Rated speed and the 8°/s limit come from the NREL report. Using them for scaling is a decision of this project.

### Why 10 % of rated speed

The range should cover errors that need a graded reaction. Beyond it, "as strong as possible" is the right answer anyway.

- If E_max is too **small**, the inputs are clipped most of the time, and the controller acts like an on-off switch.
- If E_max is too **large**, normal errors look like almost zero, and the controller reacts too weakly.

A published pitch controller for a 2 MW turbine also changes its behaviour at 10 %: it doubles its reaction beyond this error (Hansen et al., Risø-R-1500, 2005, p. 33). That supports the order of magnitude, but does not prove that 10 % is best here.

### Why 0.05 rad/s²

`experiments/fuzzy_system_design/runScalingRationale.m` calculates how fast the rotor speeds up right after a sudden wind change, before the blades react:

| Wind before | −2 m/s | −1 m/s | +1 m/s | +2 m/s |
|---|---|---|---|---|
| 12 m/s | -0.038 | -0.020 | +0.022 | +0.047 |
| 16 m/s | -0.046 | -0.024 | +0.026 | +0.054 |
| 20 m/s | -0.055 | -0.028 | +0.031 | +0.063 |

*(rad/s²)*

With 0.05, a sudden change of 1 m/s uses about half of the range, and a change of 2 m/s about all of it. Larger gusts are clipped.

**Cross-check with NREL's controller.** NREL's controller also reacts to the error and its trend. The ratio of its two gains says how it weighs them: 0.01883 s / 0.008069 = 2.3 s (Table 7-2, p. 27). The ratio of the constants here is E_max / D_max = 2.5 s. The scaling therefore weighs both inputs in nearly the same way as NREL. The [rules](fuzzy_rule_base.md) do not treat them equally, however: a falling trend counts less than a rising one.

### Why 8°/s

8°/s is the fastest movement of the [pitch actuator](../engineering/pitch_actuator_model.md). A larger scale would request rates that the actuator cannot deliver, so `validateFuzzyConfiguration` rejects it. A smaller scale is allowed.

**Two consequences for the closed loop:**

- **The fuzzy system cannot use the full 8°/s.** With centroid defuzzification, "Increase Fast" gives about 0.79 at most, which is **6.3°/s**.
- **The scale may be too strong.** For an error of 10 % that does not change, NREL's controller turns the blades by 5.7°/s at a pitch angle of 0°, by 3.5°/s at 3.8° and by only 1.2°/s at 23.5°. It reacts more gently at large angles, because pitch has more effect there. The fuzzy system has no such adjustment. In the [closed loop](fuzzy_controller_integration.md), the rotor speed still settles at 25 m/s, so the scale was kept.

## 3. Why normalise at all

- **Comparable inputs.** An error of 0.1 rad/s and an error rate of 0.03 rad/s² are hard to compare. "0.8 of the range" and "0.6 of the range" are easy to compare.
- **Reusable words.** The membership functions and rules do not depend on this turbine. Another turbine needs new constants only.
- **Simple tuning.** Each constant has one clear meaning. Their effects on the closed loop do depend on each other, as [fuzzy tuning by search](fuzzy_optimisation.md) shows.
- **A safe range.** A FIS is only defined within its range. Clipping guarantees that it never receives anything else.

Output scaling is the reverse step. The FIS returns a number without a unit, such as 0.25. The actuator needs degrees per second: 0.25 × 8 = 2°/s.

## 4. Error rate and rotor acceleration

The two are closely related, but not the same:

```
d(e)/dt  =  d(omega)/dt  −  d(omega_ref)/dt
error rate = rotor acceleration − change of the reference
```

- **Here they are equal**, because the reference is always 12.1 rpm.
- **They differ when the reference changes**, for example when an operator lowers the target speed. A rotor at constant speed then has zero acceleration, but its error is rising.
- **They have different sources.** The acceleration follows from the torques on the rotor, which the simulation knows exactly. A controller sees only the measured speed and must estimate the rate from its change. That estimate contains noise and arrives slightly late.

The normalisation function therefore takes the error rate as an input and does not calculate it. `updateFuzzyController` calculates it from two measurements. With a noisy sensor, most calculated values lie beyond the scale. [Sensor modelling](../engineering/sensor_measurement_modelling.md) shows the consequences.

## 5. What is clipped and what is rejected

| Situation | Reaction | Reason |
|---|---|---|
| Input larger than its constant | Clipped to ±1 | It is a real situation, such as a strong gust, and full strength is the right answer |
| Input is NaN or infinite | Error | It is a failed measurement or calculation. Clipping infinity to 1 would hide it |
| Normalised output beyond ±1 | Error | The FIS cannot produce it, so something else has been connected |
| Scaling constant zero, negative or not finite | Error | The result would be meaningless or have the wrong sign |

## 6. The actuator still applies its own limits

`scalePitchRateOutput` only changes the unit. It contains no limits and no lag. The requested rate always goes through `updatePitchActuator`, which limits the rate, adds the response lag and stops at 0° and 90°. This keeps the comparison fair, because the PID controller uses the same actuator.

## 7. Example

The rotor turns at 12.4 rpm, and its speed rises by 0.12 rpm per second:

```matlab
startup
config = fuzzyConfig();
rpmToRadPerSecond = 2 * pi / 60;
[errorNorm, rateNorm] = normalizeFuzzyInputs(config, ...
    (12.4 - 12.1) * rpmToRadPerSecond, 0.12 * rpmToRadPerSecond)   % 0.2479 and 0.2513
```

Both inputs use about a quarter of their range.
