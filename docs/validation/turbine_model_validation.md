# Turbine model validation

This document records what was checked, how, and with which result. All results come from running the code in MATLAB R2026b.

**In short:** the model reproduces the published steady pitch angles within 0.45°, and the equations are implemented as documented. Its behaviour over time has *not* been compared with a more detailed simulation or with measurements.

## 1. How to repeat it

From the project folder in MATLAB:

```matlab
run("experiments/turbine_verification/runAllTurbineExperiments.m")
results = runtests("tests", "IncludeSubfolders", true)
assertSuccess(results)
```

Figures are written to `results/figures`, data to `results/simulations` and the table below to `results/tables`.

## 2. Comparison with the NREL report

For each wind speed, the model searches for the pitch angle that holds 12.1 rpm at rated torque. The report publishes the same angle, calculated with a more detailed code. The published angles were not used to build or adjust the model.

| Wind speed (m/s) | Report (°) | Model (°) | Difference (°) | Time constant (s) |
|---|---|---|---|---|
| 12 | 3.83 | 3.60 | -0.23 | 19.5 |
| 13 | 6.60 | 6.50 | -0.10 | 13.5 |
| 14 | 8.70 | 8.60 | -0.10 | 9.7 |
| 15 | 10.45 | 10.37 | -0.08 | 7.4 |
| 16 | 12.06 | 11.96 | -0.10 | 6.2 |
| 17 | 13.54 | 13.43 | -0.11 | 4.9 |
| 18 | 14.92 | 14.79 | -0.13 | 4.2 |
| 19 | 16.23 | 16.11 | -0.12 | 3.6 |
| 20 | 17.47 | 17.35 | -0.12 | 3.3 |
| 21 | 18.70 | 18.55 | -0.15 | 2.7 |
| 22 | 19.94 | 19.73 | -0.21 | 2.5 |
| 23 | 21.18 | 20.83 | -0.35 | 2.4 |
| 24 | 22.35 | 21.93 | -0.42 | 2.0 |
| 25 | 23.47 | 23.02 | -0.45 | 1.8 |

The *time constant* is a result of this model and is not in the report. It is the time after which about 63 % of a small speed error has disappeared without a controller.

| Other checks | Model | Report |
|---|---|---|
| Aerodynamic power at 11.4 m/s | 5.221 MW | 5.297 MW |
| Wind speed at which rated power is reached | 11.46 m/s | 11.4 m/s |
| Highest power coefficient | 0.466 | 0.482 |
| Power change with pitch at 12 m/s | -0.31 MW/° | -0.76 MW/° |

The last row is a real difference, not a rounding effect. [Model limitations](../engineering/model_limitations.md) explains it.

## 3. Experiments

None of these experiments contains a controller. The pitch angle is fixed at 8.60° in experiments A to C, which balances a wind speed of 14 m/s.

### A: constant wind of 14 m/s

Three runs start at 11.0, 12.1 and 13.2 rpm. All reach 12.10 rpm within 80 s, with 5.297 MW and a power coefficient of 0.253.

**What it shows:** the rotor returns to its equilibrium by itself. If it turns too fast, the aerodynamic torque falls below the generator torque and the rotor slows down, and the other way round.

### B: wind step from 14 to 15 m/s

| | Before | Right after the step | After 80 s |
|---|---|---|---|
| Aerodynamic power | 5.297 MW | 6.612 MW | 6.207 MW |
| Aerodynamic torque | 4.180 MN·m | 5.218 MN·m | 4.180 MN·m |
| Rotor speed | 12.10 rpm | 12.10 rpm | 14.18 rpm |

**What it shows:** 7 % more wind immediately gives 25 % more torque, while the rotor speed needs tens of seconds to follow. The torque then returns to its old value, but at a speed 17 % above rated.

### C: wind ramp from 14 to 16 m/s in 60 s

| Time | Wind | Aerodynamic power | Aerodynamic torque | Rotor speed |
|---|---|---|---|---|
| 20 s | 14 m/s | 5.297 MW | 4.180 MN·m | 12.10 rpm |
| 50 s | 15 m/s | 6.381 MW | 4.489 MN·m | 13.57 rpm |
| 80 s | 16 m/s | 7.334 MW | 4.486 MN·m | 15.61 rpm |
| 130 s | 16 m/s | 7.076 MW | 4.181 MN·m | 16.16 rpm |

**What it shows:** the rotor lags behind the wind. At 50 s the wind has reached 15 m/s, but the speed is still below the 14.18 rpm at which it settles in experiment B.

### D: pitch angle from 0° to 25° at rated speed

| Wind speed | Power at 0° | Highest power | Steady pitch angle | Power at 25° |
|---|---|---|---|---|
| 12 m/s | 6.01 MW | 6.01 MW at 0.0° | 3.60° | -10.85 MW |
| 16 m/s | 10.65 MW | 10.92 MW at 1.8° | 11.96° | -9.45 MW |
| 20 m/s | 12.91 MW | 14.84 MW at 5.4° | 17.35° | -5.93 MW |

**What it shows:** near the operating points, more pitch always means less power. Tests confirm this from each steady angle up to 30°, for every whole wind speed from 12 to 25 m/s. It is **not** true everywhere: at 20 m/s, power first rises until 5.4°, because the blades are partly stalled at small angles. A controller that starts there would first make things worse.

Negative power means that the blades push the air and brake the rotor.

## 4. Automated tests

| File | What it checks |
|---|---|
| `tests/unit/TurbineParametersTest.m` | Units, agreement of related values, unusable input, damaged data files |
| `tests/unit/AerodynamicsTest.m` | Governing equations, Betz limit, standstill, invalid input, effect of pitch |
| `tests/unit/RotorDynamicsTest.m` | Torque balance and signs, wind profiles, solver accuracy, repeatability, table limits |
| `tests/validation/ReferenceOperatingPointsTest.m` | Agreement with the NREL report within fixed tolerances |

## 5. Not validated

- Behaviour over time, compared with OpenFAST or measurements.
- Any wind speed above 25 m/s or far below rated.
- Quick pitch changes, where the airflow needs time to adapt.
- Any controller, because none exists yet.
