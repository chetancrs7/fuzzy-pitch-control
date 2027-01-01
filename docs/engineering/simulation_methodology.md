# Simulation methodology

This document explains the choices behind the closed-loop simulations: assumptions, start values, time step, wind and the meaning of the recorded data. Its purpose is that somebody else can repeat every result and judge what it is worth.

[Closed-loop simulation](closed_loop_simulation.md) describes the software, [simulation scenarios](simulation_scenarios.md) the five wind situations, and [simulation validation](simulation_validation.md) the checks.

## 1. Simulation assumptions

| Assumption | Consequence |
|---|---|
| The wind stays above the rated speed of 11.4 m/s | Below it, the rotor cannot hold 12.1 rpm at rated torque. The results say nothing about weak wind |
| One wind speed for the whole rotor | Real gusts often hit only a part of it |
| The generator torque is constant | Power is proportional to rotor speed. A real turbine reduces the torque when the rotor is too slow |
| The controller knows the exact rotor speed, unless an experiment changes the sensor | The five wind scenarios have no noise, no bias and no filter. Real measurements are worse. See [sensor modelling](sensor_measurement_modelling.md) |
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

In balance, nothing happens until the wind changes. That makes the reaction to the change easy to see, but it would make a run with constant wind useless. **The scenario with constant wind therefore starts 5 % too fast.**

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

`createWindProfile` supports four types:

| Type | Example | Meaning |
|---|---|---|
| `"constant"` | `createWindProfile("constant", 18)` | 18 m/s all the time |
| `"step"` | `createWindProfile("step", [14 16], StartTime=10)` | Jumps from 14 to 16 m/s at 10 s |
| `"ramp"` | `createWindProfile("ramp", [13 20], StartTime=10, RampDuration=40)` | Rises evenly between 10 and 50 s |
| `"sequence"` | `createWindProfile("sequence", [14 17 15], StartTime=[10 30], RampDuration=[0 15])` | Jumps at 10 s and falls evenly between 30 and 45 s |

A lower second value describes decreasing wind. The five scenarios are defined in `config/simulationConfig.m`, and [simulation scenarios](simulation_scenarios.md) describes each one with its results.

**Why these values:**

- 18 m/s is in the middle of the above-rated range.
- A sudden change of 2 m/s nearly fills the range of the trend input, as the [scaling document](../controller_design/scaling_and_normalization.md) explains.
- The two ramps are mirror images. Because the rules are not symmetric, comparing them is informative.
- Wind never jumps in reality. A step is a deliberately hard test with a clear start.
- In the sequence, the rotor has 15 to 25 s to settle before the next change, so that each reaction can be seen on its own.

Seven further experiments contain turbulent wind and sensor errors. The [experiment framework](experiment_framework.md) describes them.

## 5. Simulation procedure

1. `createExperiment` combines a scenario, a controller type and all settings in one description.
2. `simulateExperiment` checks it, creates the wind profile, the models and the controller, and starts the engine.
3. `simulateClosedLoop` sets the start values and runs the loop. The [closed-loop architecture](../architecture/closed_loop_architecture.md) explains each step.
4. It calculates power and torque from the recorded states. `validateResults` checks that every signal is complete and finite.
5. `saveSimulationResult` stores the description together with the results.

```matlab
startup
results = simulateExperiment(createExperiment("wind_step", "fuzzy"));   % or "pid"
```

For a quick trial, the engine can also be called directly:

```matlab
wind = createWindProfile("step", [15 18], StartTime=5);
results = simulateClosedLoop(getTurbineParameters(), getPitchActuatorParameters(), ...
    createFuzzyController(), wind, 40);
```

## 6. Data logging

`results` contains one column per signal. **Row k of every signal belongs to the same moment, `results.time(k)`.** The first row is the initial state and the last row is the end of the simulation.

| Group | Fields |
|---|---|
| Time and wind | `time` (s), `windSpeed`, `meanWindSpeed`, `turbulence` (m/s), `turbulenceIntensity` |
| Actual rotor | `rotorSpeed`, `referenceRotorSpeed`, `speedError` (rad/s), `rotorSpeedRpm`, `referenceRotorSpeedRpm` (rpm), `angularAcceleration` (rad/s²) |
| Speed sensor | `sensorNoise`, `sensorBias`, `measuredRotorSpeed`, `filteredRotorSpeed`, `measurementError` (rad/s), `isFilterActive`, and both speeds in rpm |
| Controller output | `controllerOutputDeg` before the limit of the controller, `pitchRateCommandDeg` after it (°/s) |
| Blades | `pitchRateDeg` (°/s), `pitchAngleDeg` (°), `pitchAngle` (rad), `isRateLimited`, `isAngleLimited` |
| Power and torque | `aerodynamicPower`, `electricalPower` (W), `aerodynamicTorque`, `generatorTorque` (N·m), `tipSpeedRatio`, `powerCoefficient` |
| Inside both controllers | `controller.speedErrorRate` (rad/s²) |
| Only fuzzy | `controller.speedErrorNorm`, `controller.errorRateNorm`, `controller.pitchRateCommandNorm` and more |
| Only PID | `controller.proportionalDeg`, `controller.integralDeg`, `controller.derivativeDeg`, `controller.unlimitedCommandDeg` (°/s), `controller.filteredErrorRate` (rad/s²), `controller.isOutputLimited`, `controller.isIntegralHeld` |
| About the run | `isComplete`, `stopReason`, `controllerName` |

Four details matter when reading the data:

- **`speedError` is the actual error of the rotor.** `controller.speedError` is the error that the controller saw. They differ when the sensor is not exact.
- **The command in row k acts after `time(k)`.** The blades respond from row k + 1.
- **The limit flags in row k** describe the step that *ended* at `time(k)`.
- **`controller.speedErrorRate`** is the trend that the controller calculated from two measurements. `angularAcceleration` is the true value at that moment. The first lags behind by half a time step.

`describeSignals` returns the complete list with units. The stored files and their names are described in [closed-loop simulation](closed_loop_simulation.md).

## 7. Known limitations

- **No proof of stability.** The loop settles in every tested case with above-rated wind and changes of up to 2 m/s. Other cases may behave differently.
- **Five short scenarios** are not a complete evaluation. There are no performance metrics and no comparison of the two controllers yet.
- **Ideal measurements** in the five wind scenarios. Noise matters a lot, because the controller calculates a trend from two values that are 0.0125 s apart. The [experiment framework](experiment_framework.md) shows by how much.
- **Extreme wind changes leave the range of the model.** With the fuzzy controller, a sudden drop from 25 to 12 m/s slows the rotor down until the simulation stops. See [fuzzy controller integration](../controller_design/fuzzy_controller_integration.md).
- **The model is a simplified turbine.** A controller that works here has passed a first test only.

## 8. Reproduce the experiments

```matlab
run("experiments/fuzzy_closed_loop/runAllClosedLoopExperiments.m")
```

| Script | Content |
|---|---|
| `runWindScenarios.m` | The five scenarios with one figure each, enlarged to show small movements |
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

`experiments/closed_loop_validation` runs every scenario with both controllers, stores the data and checks the simulation itself:

```matlab
run("experiments/closed_loop_validation/runAllValidationExperiments.m")
```
