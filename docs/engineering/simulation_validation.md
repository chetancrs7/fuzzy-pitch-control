# Simulation validation

This document collects the evidence that the closed-loop simulation calculates what it is supposed to calculate. It also lists the problems that were found, and what the simulation cannot show.

> **Two different questions.** *Is the calculation right?* is answered here. *Does the model behave like a real turbine?* is a separate question. The model agrees with the steady values of the NREL report, as the [turbine model validation](../validation/turbine_model_validation.md) shows, but it was never compared with measurements. It does not represent the full physical behaviour of an NREL 5-MW turbine.

## 1. Procedure

| Level | Question | How |
|---|---|---|
| Configuration | Can the described experiment be simulated? | `validateExperiment`, before every run |
| Data | Is every signal complete, finite and equally long? | `validateResults`, after every run |
| Physics | Does the run obey its own laws? | `checkPhysicalConsistency`, `runPhysicalChecks.m` |
| Numerics | Is the motion calculated precisely? | `runNumericalChecks.m`, Simulink version |
| Software | Does every part still work after a change? | Automatic tests |

All ten runs, which are five scenarios with two controllers, reached their end and passed every check.

## 2. Physical consistency

`checkPhysicalConsistency` examines the recorded signals of a run:

| Check | Result of the ten runs |
|---|---|
| Energy flowing into the rotor minus energy leaving it equals the change of its kinetic energy | Mismatch at most 0.051 % |
| Acceleration times inertia equals the sum of the torques | Passed |
| The power coefficient stays below the Betz limit of 0.593, the most that any rotor can capture | Passed |
| The pitch rate stays within 8°/s | Passed |
| The pitch angle changes without jumps | Passed |
| The pitch angle stays between 0° and 90° | Passed |
| The pitch rate always moves towards the command | Passed |

The energy mismatch is below 0.001 % in runs without a sudden wind change. At a jump, the recorded data do not show whether the change happened at the beginning or the end of a step. This uncertainty of the *check* causes the 0.05 %, and not the simulation.

### Does the controller push in the right direction?

A rotor that is more than 1 % too fast and still speeds up needs blades that turn towards feather. A rotor that is too slow and slows down needs the opposite. **Neither controller violated this rule in any sample of the ten runs.**

### What happens without a controller?

With blades that never move, the gust from 14 to 16 m/s lets the rotor reach 13.9 rpm after 5 s and 16.1 rpm after 40 s. This is 33 % above rated speed. The speed then levels off, because the torque of the wind falls when the rotor turns faster. With a controller, the overshoot stays at about 3 %. The comparison proves that the controllers, and not the model, keep the speed near its reference.

### How much power does one degree of pitch remove?

There is no single answer. The table starts at the pitch angle that balances the wind, and adds one degree after the other:

| Wind | Steady pitch | 1st degree | 2nd | 3rd | 4th | 5th |
|---|---|---|---|---|---|---|
| 12 m/s | 3.60° | −0.34 MW | −0.40 | −0.46 | −0.52 | −0.58 |
| 14 m/s | 8.60° | −0.70 MW | −0.75 | −0.81 | −0.86 | −0.90 |
| 18 m/s | 14.79° | −1.16 MW | −1.20 | −1.24 | −1.27 | −1.31 |
| 25 m/s | 23.02° | −1.85 MW | −1.89 | −1.92 | −1.94 | −1.95 |

Two things follow:

- **The same movement has five times more effect in strong wind than near rated wind.** This is the main nonlinearity that both controllers must cope with.
- **Near rated wind, the effect of each further degree grows.** The fifth degree at 12 m/s removes 70 % more power than the first one.

During the ten runs, one degree removed between 0.49 and 1.35 MW.

### When does more pitch *increase* the torque?

When the rotor is much too slow. Its blades then meet the air at a steep angle and the flow separates, which is called *stall*. Turning them towards feather attaches the flow again. At 12 m/s:

| Rotor speed | Torque at 0° | at 2° | at 4° | at 6° |
|---|---|---|---|---|
| 12.1 rpm | 4.74 MNm | 4.51 | 4.08 | 3.46 |
| 10 rpm | 5.03 MNm | 4.90 | 4.56 | 4.06 |
| 9 rpm | 4.69 MNm | 4.83 | 4.67 | 4.30 |
| 8 rpm | 4.12 MNm | 4.41 | 4.51 | 4.37 |

*(The generator needs 4.18 MNm to hold the speed.)*

At 8 rpm, fully open blades deliver less torque than blades at 4°. A controller that keeps opening the blades then makes things worse. This does not happen in the five scenarios, where the rotor never turns slower than 11.5 rpm. It is the reason why the fuzzy controller loses the rotor after a drop from 25 to 12 m/s.

## 3. Numerical accuracy

Three independent comparisons:

| Comparison | Largest difference of the rotor speed |
|---|---|
| Same method with a step 128 times shorter | 0.000002 rpm |
| `simulateTurbine` with `ode45`, which receives the recorded pitch angles | 0.0013 rpm |
| Simulink version, fuzzy controller, all five scenarios | 0.000007 rpm |

The second value mainly shows the limits of that comparison: `ode45` chooses its own steps and can pass a sudden wind change slightly late. Without sudden changes, the difference is at most 0.0006 rpm.

[Closed-loop simulation](closed_loop_simulation.md) shows how the error depends on the time step, and at which step the loop becomes unstable.

**Discontinuities:** rotor speed and pitch angle never jump. Aerodynamic power, torque and acceleration *do* jump at a sudden wind change, because the model assumes that the airflow adapts instantly. A real rotor needs seconds.

## 4. Automatic tests

```matlab
results = runtests("tests", "IncludeSubfolders", true)
```

| Topic | Examples | Test file |
|---|---|---|
| Initialisation | Start values are the first row, controllers start without memory | `ScenarioSimulationTest`, `ClosedLoopEngineTest` |
| Time integration | Half the step gives a quarter of the error, no tiny last step, invalid steps are rejected | `ClosedLoopEngineTest` |
| Wind profiles | Jumps and ramps in sequence, unusable sequences are rejected | `WindProfileTest` |
| Experiments | Every option reaches the simulation, nothing else is read, errors name the field | `ExperimentConfigurationTest` |
| Controller integration | Both types in all scenarios, same conditions, commands counter a growing error | `ScenarioSimulationTest`, `FuzzyClosedLoopTest`, `PidClosedLoopTest` |
| Actuator | Limits, movement towards the command, replay of the commands | The same files |
| Logging and storage | Every signal is described, damaged data are found, files are never replaced, a stored run gives the identical result | `SimulationStorageTest` |
| Checks themselves | Each physical check finds the damage that it is made for | `ClosedLoopEvaluationTest` |
| Failures | A broken controller and an early stop are reported clearly | `ClosedLoopEngineTest`, `SimulationStorageTest` |

Result of the last complete run:

| MATLAB release | Passed | Skipped | Failed |
|---|---|---|---|
| R2026b | 614 | 0 | 0 |
| R2025b, without Simulink and Fuzzy Logic Toolbox | 417 | 197 | 0 |

Passing tests show that the tested cases work. They do not prove stability.

## 5. Problems found in this milestone

| Problem | Effect | Solution |
|---|---|---|
| A wind jump between two controller updates was moved by up to half a step | Error of 0.0019 rpm at 0.0125 s, and 0.016 rpm at 0.2 s. No earlier scenario was affected, because all of them jump exactly at an update | The engine divides the step at the jump |
| The controller checks read the actuator limit from the project settings, also for another actuator | A stored experiment with a faster actuator could not be repeated | The checks use the actuator of the experiment |
| Stored results contained the default settings, not the ones used, and a new run replaced the old one | A run with changed values could not be repeated | `saveSimulationResult` |
| The path of the power coefficient table contained the folder of this computer | A stored experiment did not work elsewhere | The path now starts at the project folder |
| A controller that returned NaN or several values caused an error message about something else | The cause was hard to find | The engine names the controller and the time |

**Weaknesses of the controllers were documented and not changed:**

- The fuzzy controller lets the rotor become too slow after sudden wind changes, by up to 4.4 %.
- The PID controller removes the last part of the error slowly. After 15 to 25 s, up to 0.24 % remained in the scenario with several changes.
- The fuzzy controller loses the rotor after a sudden drop from 25 to 12 m/s. This case is outside the five scenarios. [Fuzzy controller integration](../controller_design/fuzzy_controller_integration.md) analyses it.

## 6. Known limitations

- **No limit of the actuator was reached in the five scenarios.** They say nothing about behaviour at the limits. The tests of both controllers and `runAntiWindupCheck.m` cover it separately.
- **Ideal measurements.** The controllers receive the exact rotor speed.
- **Above-rated wind only**, and one wind speed for the whole rotor.
- **The range of the aerodynamic data ends** at a pitch angle of 30° and at tip-speed ratios of 2 and 14.5. A run that leaves it stops, and its file name says so.
- **The pitch effect is weaker than in the NREL report**, and the airflow reacts instantly. [Model limitations](model_limitations.md) explains both.
- **Simulink covers only the fuzzy controller.**
- **Repeatability depends on the data file** of the power coefficients and on the code. Both are in Git, and every stored run names its Git version.

## 7. Reproduce the checks

```matlab
run("experiments/closed_loop_validation/runAllValidationExperiments.m")
```

| Script | Content |
|---|---|
| `runScenarios.m` | Five scenarios with both controllers, stored data and figures |
| `runNumericalChecks.m` | Accuracy of the method, comparison with `ode45`, long time steps |
| `runPhysicalChecks.m` | Consistency, pitch effect, stall, and the turbine without a controller |
