# Closed-loop simulation

This document explains the simulation environment as a whole: what belongs to it, how one run works, how it is described, and what it records. All later experiments use it.

Related documents: [closed-loop architecture](../architecture/closed_loop_architecture.md) for the order of calculations in one step, [simulation scenarios](simulation_scenarios.md) for the five wind situations and their results, and [simulation validation](simulation_validation.md) for the evidence that the results can be trusted.

## 1. Architecture

```
config files                       scenario name + controller type
      |                                         |
      +------------------> createExperiment <---+
                                  |
                                  v
                             EXPERIMENT          complete description, only data
                                  |
                                  v
                          simulateExperiment
        +-----------+-------------+-------------+
        v           v             v             v
     turbine     actuator   fuzzy or PID       wind
        +-----------+-------------+-------------+
                                  |
                                  v
                          simulateClosedLoop     the only engine
                                  |
                                  v
                               RESULTS
        +-----------------+-------+---------+----------------------+
        v                 v                 v                      v
 validateResults  saveSimulationResult  plotClosedLoopResults  checkPhysicalConsistency
```

| Function | Task |
|---|---|
| `createExperiment` | Collects everything that influences a run in one structure |
| `validateExperiment` | Rejects values that cannot be simulated and names the field |
| `simulateExperiment` | Builds the parts from the description and runs the engine |
| `simulateClosedLoop` | The engine. Moves time forward and records every signal |
| `describeSignals` | Lists every recorded signal with its unit |
| `validateResults` | Checks that the signals are complete, finite and equally long |
| `saveSimulationResult` | Stores description, results, units and origin in one file |
| `measureWindResponses` | Measures the reaction to each change of the wind |
| `checkPhysicalConsistency` | Checks the energy balance and other physical laws |
| `plotClosedLoopResults` | Draws the standard figure |

**There is one engine for both controllers.** It does not know which one is running. In software terms, the experiment is the input of a pure function: the same description always gives the same result.

`simulateScenario` from the earlier milestones remains as a short form for quick trials. It uses the same engine and the same scenarios.

## 2. Describe and run an experiment

```matlab
startup
experiment = createExperiment("wind_step", "pid");       % or "fuzzy"
results = simulateExperiment(experiment);
filePath = saveSimulationResult(experiment, results);
```

Everything can be changed without touching the engine:

| Value | How to change it | Default |
|---|---|---|
| Wind profile, including the initial wind speed | Scenario, see [simulation scenarios](simulation_scenarios.md) | From the scenario |
| Controller type | Second input | `simulationConfig().controllerType` |
| Duration | `Duration` (s) | From the scenario |
| Time step | `TimeStep` (s) | 0.0125 s |
| Reference rotor speed | `ReferenceRotorSpeed` (rad/s) | Rated speed |
| Initial rotor speed | `InitialRotorSpeed` (rad/s) | From the scenario |
| Initial pitch angle | `InitialPitchAngle` (rad) | The angle that balances the initial wind |
| Controller parameters | `ControllerConfig` | `fuzzyConfig` or `pidConfig` |
| Actuator parameters | `ActuatorConfig` | `actuatorConfig` |
| Turbine parameters | `TurbineConfig` | `turbineConfig` |

For example, a slower pitch actuator and a shorter run:

```matlab
slowActuator = actuatorConfig();
slowActuator.assumed.timeConstant = 0.45;      % s
experiment = createExperiment("wind_step", "pid", ActuatorConfig=slowActuator, Duration=30);
results = simulateExperiment(experiment);
```

**The description is sufficient.** `simulateExperiment` reads no other setting. A test replaces all project settings with functions that cause an error, and the run still gives the identical result. The only thing outside the description is the file with the power coefficient table, which is part of the repository.

## 3. State variables

A *state* is a value that the simulation must remember to calculate the next moment. Everything else follows from the states and the wind.

| State | Owner | Unit | Start value |
|---|---|---|---|
| Rotor speed | Turbine | rad/s | Configured |
| Pitch angle | Actuator | rad | Configured |
| Pitch rate | Actuator | rad/s | 0 |
| Previous speed error and its time | Both controllers | rad/s, s | None, so the first trend is 0 |
| Integral | Only PID | °/s | 0 |
| Filtered trend | Only PID | rad/s² | 0 |

The engine keeps the states and hands them to each part. No part has hidden memory, such as a global or persistent variable. Two runs therefore cannot influence each other.

## 4. The simulation loop

For every time step from t<sub>k</sub> to t<sub>k+1</sub>:

1. The controller reads the rotor speed at t<sub>k</sub> and calculates the command.
2. The engine checks that the command is one finite number.
3. The command stays constant until t<sub>k+1</sub>, as in a real digital controller.
4. Blades and rotor move *together* to t<sub>k+1</sub>.
5. The new rotor speed, pitch angle and pitch rate are recorded at t<sub>k+1</sub>.

**Every state belongs to the same moment.** The controller never receives an old speed, and the rotor never turns with an old pitch angle. The [architecture document](../architecture/closed_loop_architecture.md) shows which mistakes would cause a hidden delay, and tests check for both.

## 5. Numerical integration

### Which method is used?

| Part | Method |
|---|---|
| Controller | One evaluation per time step |
| Actuator | Exact solution for a constant command |
| Rotor speed | Explicit midpoint method, which is also called second-order Runge-Kutta |

The midpoint method estimates the rotor speed in the middle of the step, calculates the acceleration there, and uses it for the whole step.

### Why does it suit this model?

- **The model has one slow mechanical state.** Rotor and generator weigh so much that the speed changes over seconds. A simple method with short steps is accurate enough.
- **The step is fixed**, as the time step of a digital controller is. One step means one decision.
- **It looks only inside the step.** A method that also uses the end of the step would see a sudden wind change too early.
- **The actuator needs no approximation.** Its equation has an exact solution while the command is constant, including both limits.

### How does the time step affect accuracy?

Half the time step gives a quarter of the error. This is the definition of a *second-order* method:

| Time step | Ramp | Jump at an update | Jump between two updates |
|---|---|---|---|
| 0.2 s | 5.0·10⁻⁴ rpm | 2.1·10⁻⁴ rpm | 2.0·10⁻⁴ rpm |
| 0.1 s | 1.3·10⁻⁴ rpm | 5.2·10⁻⁵ rpm | 5.0·10⁻⁵ rpm |
| 0.05 s | 3.1·10⁻⁵ rpm | 1.3·10⁻⁵ rpm | 1.3·10⁻⁵ rpm |
| 0.025 s | 7.8·10⁻⁶ rpm | 3.2·10⁻⁶ rpm | 3.2·10⁻⁶ rpm |
| **0.0125 s** | **2.0·10⁻⁶ rpm** | **8.0·10⁻⁷ rpm** | **7.9·10⁻⁷ rpm** |

*(Largest error of the rotor speed for a fixed plan of commands, from `runNumericalChecks.m`.)*

The time step has a second and much larger effect: it decides how often the controller acts. [Simulation methodology](simulation_methodology.md) shows both effects.

### An improvement in this milestone

The right column was not always that good. When the wind jumped *between* two updates, the old engine used the wind of the middle for the whole step. At 0.0125 s, this moved the jump by up to half a step and caused an error of 0.0019 rpm. The error shrank only in proportion to the time step.

All configured scenarios jump exactly at an update, so no earlier result was affected. Other transition times, and later measured or turbulent wind, would have been. **The engine now divides a step wherever the wind profile jumps or bends**, and calculates the parts one after the other. The controller still acts once per step. The method itself did not change.

### How do controller and actuator interact?

The command is a *request*. In each step, the actuator

1. limits it to 8°/s,
2. moves its pitch rate towards it with a lag of 0.3 s, so after one step of 0.0125 s only 4 % of a new command has arrived, and
3. turns the blades with this rate, and stops them at 0° and 90°.

The rotor calculation uses the angle in the middle of the step. The controller does not see the pitch angle at all. It notices the effect of its command only through the rotor speed, and this is what makes the loop demanding.

### How can it become unstable?

There are two different causes:

- **The calculation itself.** An explicit method overshoots when the step is long compared to the reaction time of the system. At 25 m/s, the rotor corrects itself with a rate of 0.54 1/s, so the midpoint method alone would fail only above about 3.7 s. The exact actuator solution cannot fail at any step.
- **The feedback.** A long step makes the controller act on old information. This happens much earlier:

| Time step | Fuzzy, swing after 40 s | PID, swing after 40 s |
|---|---|---|
| 0.0125 to 0.2 s | 0.000 rpm | 0.003 rpm |
| 0.3 s | 0.002 rpm | 0.003 rpm |
| 0.5 s | 0.148 rpm | 0.034 rpm |
| 0.75 s | 0.748 rpm | 1.715 rpm |
| 1 s | 1.487 rpm | Leaves the model range |
| 1.5 s | Leaves the model range | Leaves the model range |

*(Step from 23 to 25 m/s, range of the rotor speed in the last 15 s. The 0.003 rpm of the PID controller are its slowly fading error and no swing.)*

**The time step of 0.0125 s is about 25 times shorter than the first problems.** Use at most 0.1 s, and never compare runs with different time steps.

## 6. Controller selection

```matlab
fuzzyExperiment = createExperiment("wind_ramp", "fuzzy");
pidExperiment = createExperiment("wind_ramp", "pid");
```

The two structures differ only in `controllerType` and `controllerConfig`, and a test checks this. Without a second input, `controllerType` in `config/simulationConfig.m` decides. Upper and lower case make no difference.

To add a third controller, write a function that returns `name`, `initialState` and `update`, and add it to `createController`, `validateExperiment` and `describeSignals`. The engine stays as it is.

## 7. Data logging

Every signal is a column with one value for each time. Row k of every signal belongs to `results.time(k)`. The first row is the initial state, and the last row is the end.

| Group | Signals |
|---|---|
| System | Time, wind speed, rotor speed, reference, speed error, rotor acceleration |
| Controller | Type, output before its limit, command after the limit, and the inner signals below |
| Actuator | Requested rate, actual rate, actual angle, rate limit reached, angle limit reached |
| Turbine | Aerodynamic power and torque, electrical power, generator torque, tip-speed ratio, power coefficient |

```matlab
disp(describeSignals("pid"))      % name, unit, group and meaning of every signal
```

**What is not available, and why:**

| Quantity | Reason |
|---|---|
| Proportional, integral and derivative contribution of the fuzzy controller | Its rules have no such parts. The fields do not exist, and no zeros are filled in |
| Normalised inputs and output of the PID controller | It works with physical values |
| A separate output limit of the fuzzy controller | Its output cannot exceed the actuator limit. `controllerOutputDeg` and `pitchRateCommandDeg` are therefore equal |
| Measured rotor speed | `measuredRotorSpeed`, and `filteredRotorSpeed`, which the controller receives. Both equal the actual speed while the sensor is ideal. See [sensor modelling](sensor_measurement_modelling.md) |
| Bending, tower movement, loads | The model has no such states |

## 8. Saving and repeating

`saveSimulationResult` writes one file per run:

```
results/simulations/wind_step/wind_step_pid_20270101_121038.mat
                    scenario   scenario_controller_date_time
```

| Variable in the file | Content |
|---|---|
| `experiment` | Complete description: wind, start values, time step, and the settings of controller, actuator and turbine |
| `results` | Every signal |
| `signals` | Table with the unit and meaning of each signal |
| `metadata` | Identifier, date, MATLAB release and Git version |

- **An existing file is never replaced.** A second run within the same second receives a number.
- A run that left the range of the model ends in `_stopped`.
- Git ignores the files, because the code can create them again.

Repeat a stored run and compare it:

```matlab
experiment = createExperiment("steady_state", "pid");
filePath = saveSimulationResult(experiment, simulateExperiment(experiment));
stored = load(filePath);
isequal(simulateExperiment(stored.experiment), stored.results)   % true
```

Exactly equal numbers can be expected only from the same code and the same MATLAB release. The metadata name both.

## 9. Standard figure

`plotClosedLoopResults` draws eight panels: wind speed, rotor speed with its reference, speed error, pitch angle, controller output, pitch-rate command with the actual movement, aerodynamic power and electrical power.

**The axes are the same in every figure.** Two figures can be laid side by side, and the same height means the same value. A limit moves only when a signal would be cut off. The option `AxisLimits="fitted"` enlarges small movements for a single run. Such figures must not be compared by eye.

## 10. Extensions

Milestone 09 added turbulent wind and an inexact speed sensor. The [experiment framework](experiment_framework.md) explains both. The next ones do not exist yet. The table shows where each one fits in.

| Extension | Where it connects |
|---|---|
| Measurement delay | In `updateSpeedSensor`, after the noise |
| Parameter sensitivity | `TurbineConfig` and `ActuatorConfig` |
| Controller tuning | `ControllerConfig` |
| Quantitative comparison | Stored files with identical signal names, and `measureWindResponses` as a start |
