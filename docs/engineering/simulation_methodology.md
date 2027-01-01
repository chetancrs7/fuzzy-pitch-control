# Simulation methodology

This document explains how the closed-loop simulations are set up: assumptions, start values, time step, wind and recorded data. Its purpose is that somebody else can repeat every result and judge what it is worth.

## 1. Simulation assumptions

| Assumption | Consequence |
|---|---|
| The wind stays above the rated speed of 11.4 m/s | Below it, the rotor cannot hold 12.1 rpm at rated torque. The results say nothing about weak wind |
| One wind speed for the whole rotor | Real gusts often hit only a part of it |
| The generator torque is constant | Power is proportional to rotor speed. A real turbine reduces the torque when the rotor is too slow |
| The controller knows the exact rotor speed | No noise, no delay and no filter. Real measurements are worse, and the trend is especially sensitive |
| Airflow follows every change at once | A real rotor needs seconds to settle |
| Shaft, blades and tower are rigid | No vibrations and no loads |

The [model limitations](model_limitations.md) explain the consequences for the results in detail.

## 2. Initial conditions

| Value | Default | Reason |
|---|---|---|
| Rotor speed | 12.1 rpm (rated) | The point that the controller must hold |
| Pitch angle | The angle that balances the first wind speed | Otherwise every run would begin with an artificial disturbance |
| Pitch rate | 0 | The blades rest |
| Controller memory | Empty | The first trend is zero |

In balance, nothing happens until the wind changes. That makes the reaction to the change easy to see, but it would make a run with constant wind useless. **The constant wind scenario therefore starts 5 % too fast.**

All start values can be changed:

```matlab
results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), ...
    createFuzzyController(), createWindProfile("constant", 18), 40, ...
    InitialRotorSpeed=1.2, InitialPitchAngle=deg2rad(14));    % rad/s, rad
```

## 3. Time step

The time step is **0.0125 s**, or 80 controller updates per second. This is the time step of NREL's FAST model (p. 29 of the report), and the pitch actuator already used it.

Two different effects depend on it:

1. **Integration error:** how precisely the rotor motion is calculated between two updates. It is at most 0.0000035 rpm, so it does not matter.
2. **Reaction time of the controller:** a longer step means fewer decisions. This is a property of the controller and not a numerical error.

The second effect decides how long the step may be:

| Time step | Highest speed | Lowest speed | Largest difference |
|---|---|---|---|
| 0.00625 s | 12.4255 rpm | 11.6443 rpm | 0.005 rpm |
| **0.0125 s** | **12.4275 rpm** | **11.6399 rpm** | reference |
| 0.025 s | 12.4314 rpm | 11.6310 rpm | 0.009 rpm |
| 0.05 s | 12.4393 rpm | 11.6123 rpm | 0.029 rpm |
| 0.1 s | 12.4556 rpm | 11.5732 rpm | 0.070 rpm |
| 0.2 s | 12.4888 rpm | 11.4845 rpm | 0.163 rpm |

*(Fuzzy controller, wind step from 14 to 16 m/s, from `runTimeStepCheck.m`. [PID tuning](../controller_design/pid_tuning.md) gives the values for the PID controller.)*

Half the step changes the result by 0.005 rpm, which is about 1 % of the deviations being studied. A step of 0.0125 s is therefore short enough. **Results with different time steps must not be compared with each other.**

## 4. Wind profiles

`createWindProfile` supports three types:

| Type | Example | Meaning |
|---|---|---|
| `"constant"` | `createWindProfile("constant", 18)` | 18 m/s all the time |
| `"step"` | `createWindProfile("step", [14 16], StartTime=10)` | Jumps from 14 to 16 m/s at 10 s |
| `"ramp"` | `createWindProfile("ramp", [13 20], StartTime=10, RampDuration=40)` | Rises evenly between 10 and 50 s |

A lower second value describes decreasing wind. The four scenarios are defined in `config/simulationConfig.m`:

| Scenario | Wind | Duration | Question |
|---|---|---|---|
| `constant_wind` | 18 m/s, rotor starts 5 % too fast | 40 s | Does the rotor return to its reference? |
| `wind_step` | 14 → 16 m/s at 10 s | 50 s | How does the controller handle a sudden change? |
| `wind_ramp` | 13 → 20 m/s from 10 to 50 s | 80 s | Can it follow a slow change? |
| `wind_decrease` | 20 → 13 m/s from 10 to 50 s | 80 s | Does it open the blades again? |

**Why these values:**

- 18 m/s is in the middle of the above-rated range.
- A sudden change of 2 m/s nearly fills the range of the trend input, as the [scaling document](../controller_design/scaling_and_normalization.md) explains.
- The two ramps are mirror images. Because the rules are not symmetric, comparing them is informative.
- Wind never jumps in reality. A step is a deliberately hard test with a clear start.

Turbulent wind and sensor noise belong to a later milestone.

## 5. Simulation procedure

1. `simulationConfig` supplies the scenario and the time step.
2. `simulateScenario` creates the wind profile and the models, and starts the engine. `createController` supplies the fuzzy or the PID controller. Everything else is the same for both.
3. `simulateClosedLoop` checks the inputs, sets the start values and runs the loop. The [closed-loop architecture](../architecture/closed_loop_architecture.md) explains each step.
4. It calculates power and torque from the recorded states, and checks that every turbine signal is finite.
5. The experiment scripts draw the figures and save them with the data.

```matlab
startup
results = simulateScenario("wind_step", createController("fuzzy"));   % or "pid"
```

A new scenario needs one more entry in `simulationConfig`, or can be simulated directly:

```matlab
wind = createWindProfile("step", [15 18], StartTime=5);
results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), ...
    createFuzzyController(), wind, 40);
```

## 6. Data logging

`results` contains one column per signal. **Row k of every signal belongs to the same moment, `results.time(k)`.** The first row is the initial state and the last row is the end of the simulation.

| Group | Fields |
|---|---|
| Time and wind | `time` (s), `windSpeed` (m/s) |
| Rotor | `rotorSpeed`, `referenceRotorSpeed`, `speedError` (rad/s), `rotorSpeedRpm`, `referenceRotorSpeedRpm` (rpm), `angularAcceleration` (rad/s²) |
| Blades | `pitchRateCommandDeg`, `pitchRateDeg` (°/s), `pitchAngleDeg` (°), `pitchAngle` (rad), `isRateLimited`, `isAngleLimited` |
| Power and torque | `aerodynamicPower`, `electricalPower` (W), `aerodynamicTorque`, `generatorTorque` (N·m), `tipSpeedRatio`, `powerCoefficient` |
| Inside both controllers | `controller.speedErrorRate` (rad/s²) |
| Only fuzzy | `controller.speedErrorNorm`, `controller.errorRateNorm`, `controller.pitchRateCommandNorm` and more |
| Only PID | `controller.proportionalDeg`, `controller.integralDeg`, `controller.derivativeDeg`, `controller.unlimitedCommandDeg` (°/s), `controller.filteredErrorRate` (rad/s²), `controller.isOutputLimited`, `controller.isIntegralHeld` |
| About the run | `isComplete`, `stopReason`, `controllerName` |

Three details matter when reading the data:

- **The command in row k acts after `time(k)`.** The blades respond from row k + 1.
- **The limit flags in row k** describe the step that *ended* at `time(k)`.
- **`controller.speedErrorRate`** is the trend that the controller calculated from two measurements. `angularAcceleration` is the true value at that moment. The first lags behind by half a time step.

The experiments save the data in `results/simulations` together with all settings, the MATLAB release and the Git version.

## 7. Known limitations

- **No proof of stability.** The loop settles in every tested case with above-rated wind and changes of up to 2 m/s. Other cases may behave differently.
- **Four short scenarios** are not a complete evaluation. There are no performance metrics and no comparison of the two controllers yet.
- **Ideal measurements.** Noise is likely to matter, because the controller calculates a trend from two values that are 0.0125 s apart.
- **Extreme wind changes leave the range of the model.** With the fuzzy controller, a sudden drop from 25 to 12 m/s slows the rotor down until the simulation stops. See [fuzzy controller integration](../controller_design/fuzzy_controller_integration.md).
- **The model is a simplified turbine.** A controller that works here has passed a first test only.

## 8. Reproduce the experiments

```matlab
run("experiments/fuzzy_closed_loop/runAllClosedLoopExperiments.m")
```

| Script | Content |
|---|---|
| `runWindScenarios.m` | The four scenarios with one figure each |
| `runFallingTrendDiagnosis.m` | Cause of the undershoot and the ripple |
| `runWindRangeCheck.m` | Sudden changes of 2 m/s from 12 to 25 m/s |
| `runActuatorLagCheck.m` | Faster and slower pitch actuators |
| `runWindDropCheck.m` | Large losses of wind and the stall |
| `runSwingingWindCheck.m` | Average speed in wind that rises and falls evenly |
| `runTimeStepCheck.m` | Integration error, time step and calculation time |
| `runSimulinkComparison.m` | Differences between Simulink and MATLAB |

They are in `experiments/fuzzy_closed_loop`, and each one can be run alone. The scripts for the PID controller are in `experiments/pid_controller`, and [PID tuning](../controller_design/pid_tuning.md) lists them:

```matlab
run("experiments/pid_controller/runAllPidExperiments.m")
```
