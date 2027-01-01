# Simulation scenarios

Five wind situations test the closed loop. Each one asks a different question. Both controllers run all five with the same turbine, actuator, wind, start values, duration and time step.

> Experiments with turbulent wind and sensor errors are described in the [experiment framework](experiment_framework.md).

> **The tables describe behaviour. They do not rate the controllers.** They belong to the original parameters of both controllers, there is no noise, and each scenario is only one example. The [evaluation report](../../reports/experiment_reports/performance_evaluation.md) contains the formal comparison.

## 1. Overview

| Scenario | Wind | Duration | Question |
|---|---|---|---|
| `steady_state` | 18 m/s, rotor starts 5 % too fast | 40 s | Does the rotor return to its reference and stay there? |
| `wind_step` | 14 → 16 m/s at 10 s | 50 s | What happens after a sudden gust? |
| `wind_ramp` | 13 → 20 m/s from 10 to 50 s | 80 s | Can the controller follow a slow change? |
| `wind_decrease` | 20 → 13 m/s from 10 to 50 s | 80 s | Does it open the blades again? |
| `multiple_wind_changes` | 15 → 17 → 14 → 18 → 16 m/s | 130 s | Does one change disturb the reaction to the next one? |

The pitch angle and the rotor start in balance with the initial wind. Only `steady_state` starts away from the reference, because nothing would happen otherwise.

All values stay above the rated wind speed of 11.4 m/s, for which the model and the controllers were made.

## 2. Steady state

**Purpose:** the simplest test. Every controller must pass it before a changing wind makes sense.

| | Fuzzy | PID |
|---|---|---|
| Rotor speed | 11.515 to 12.705 rpm | 12.053 to 12.705 rpm |
| Within 1 % of the reference after | 7.1 s | 2.7 s |
| Speed at the end | 12.1000 rpm | 12.0918 rpm |
| Largest command | 4.68°/s | 2.15°/s |
| Pitch angle, start and end | 14.79°, 14.79° | 14.79°, 14.80° |
| Electrical power | 4.758 to 5.250 MW | 4.980 to 5.250 MW |

**What happens:** the rotor is too fast, so the blades turn towards feather. The fuzzy controller answers more strongly at first and turns the rotor below the reference before it settles. The PID controller approaches the reference with little undershoot, and its integral then removes the last 0.07 % slowly.

Electrical power follows the rotor speed exactly, because the generator torque is constant.

## 3. Wind step

**Purpose:** the hardest clear test. Real wind never jumps, but the moment of the change is known exactly, so response times can be measured.

| | Fuzzy | PID |
|---|---|---|
| Highest speed (overshoot) | 12.427 rpm (+2.71 %) | 12.466 rpm (+3.03 %) |
| Lowest speed | 11.640 rpm (−3.80 %) | 12.060 rpm (−0.33 %) |
| Largest deviation after | 4.5 s | 1.3 s |
| Back within 1 % after | 7.6 s | 3.1 s |
| Largest command, largest actual pitch rate | 3.99, 3.37°/s | 3.58, 3.05°/s |
| Pitch angle | 8.60° → 11.96° | 8.60° → 11.96° |
| Aerodynamic power | 3.05 to 8.04 MW | 4.35 to 8.04 MW |

**What happens:** the captured power jumps from 5.3 to 8.0 MW at once. The rotor speeds up, and both controllers limit the overshoot to about 3 %. Both pitch angles overshoot and return to the same final value, which depends only on the wind.

With the fuzzy controller, the largest deviation comes *after* the gust, when the rotor becomes too slow. No rule reacts to a falling speed before it has passed the reference. [Fuzzy controller integration](../controller_design/fuzzy_controller_integration.md) shows the cause in detail.

## 4. Wind ramp

**Purpose:** a slow change, which is more common than a jump. The blades must move all the time, so a small error is unavoidable for a controller that reacts to errors.

| | Fuzzy | PID |
|---|---|---|
| Rotor speed | 12.062 to 12.152 rpm | 12.046 to 12.205 rpm |
| Largest deviation | +0.43 % | +0.87 % |
| Command | −0.24 to 0.55°/s | −0.06 to 0.52°/s |
| Pitch angle | 6.50° → 17.35° | 6.50° → 17.36° |
| Aerodynamic power | 5.06 to 5.44 MW | 5.14 to 5.54 MW |

**What happens:** both stay within 1 % all the time. The command of the fuzzy controller ripples while the wind rises. This comes from its rules and not from the calculation: the ripple stays the same with half the time step. The PID controller needs time to build up its integral, and after the ramp it needs time to remove it. This causes the small deviation in the other direction.

## 5. Wind decrease

**Purpose:** the mirror image of the ramp. It shows whether the blades open again, and whether the controller is symmetric.

| | Fuzzy | PID |
|---|---|---|
| Rotor speed | 12.028 to 12.100 rpm | 12.047 to 12.184 rpm |
| Largest deviation | −0.60 % | +0.70 % |
| Command | −0.42 to 0.09°/s | −0.41 to 0.14°/s |
| Pitch angle | 17.35° → 6.50° | 17.35° → 6.50° |
| Electrical power | 4.970 to 5.000 MW | 4.978 to 5.035 MW |

**What happens:** the blades turn back by 10.85°. For both controllers, this is not the exact mirror image of the ramp. The fuzzy rules treat "too fast" and "too slow" differently on purpose. The PID controller is symmetric, but the turbine is not. With the PID controller, the largest deviation occurs near 13 m/s in both ramps, where the blades have the least effect. This is the start of the increase and the end of the decrease.

The sudden decrease is part of the next scenario.

## 6. Multiple wind changes

**Purpose:** changes that follow each other. Each direction occurs once suddenly and once gradually. The scenario shows whether anything remains from the previous change, such as an integral that is too large.

| Change | Fuzzy: lowest to highest | Within 1 % after | PID: lowest to highest | Within 1 % after |
|---|---|---|---|---|
| 15 → 17 m/s, sudden at 10 s | 11.666 to 12.412 rpm | 7.2 s | 12.065 to 12.446 rpm | 2.8 s |
| 17 → 14 m/s, from 35 to 45 s | 11.938 to 12.100 rpm | 5.7 s | 11.974 to 12.159 rpm | 9.5 s |
| 14 → 18 m/s, from 60 to 80 s | 12.056 to 12.146 rpm | always | 12.056 to 12.218 rpm | always |
| 18 → 16 m/s, sudden at 95 s | 11.564 to 12.100 rpm | 5.3 s | 11.756 to 12.118 rpm | 3.1 s |

![Multiple wind changes with the fuzzy controller](figures/multiple_wind_changes_fuzzy_overview.png)

![Multiple wind changes with the PID controller](figures/multiple_wind_changes_pid_overview.png)

**What happens:**

- **No change makes the next reaction worse.** The sudden increase causes nearly the same deviation as in `wind_step`.
- **A sudden decrease is harder than a sudden increase for the fuzzy controller**: −4.43 % against +2.58 %. For the PID controller, both are nearly equal, with −2.84 % and +2.86 %.
- **The PID controller has not settled completely** when the next change arrives. Its rotor speed is then 12.085, 12.129 and 12.072 rpm. The fuzzy controller has returned to 12.100 rpm each time.
- **The time "within 1 %" can mislead.** During the gradual decrease, the speed leaves the band by less than 0.4 % in both cases. A slightly wider band would give 0 s. It should never be read without the size of the deviation.

## 7. Configurable parameters

The scenarios are defined in `config/simulationConfig.m`:

| Field | Meaning |
|---|---|
| `name`, `title` | Folder and file name, title of the figure |
| `windType` | `"constant"`, `"step"`, `"ramp"` or `"sequence"` |
| `windSpeeds` | Initial wind speed, and the one after each change (m/s) |
| `startTime` | Moment at which each change starts (s) |
| `rampDuration` | Length of each change (s). 0 makes it sudden. Not used by a step |
| `duration` | Simulated time (s) |
| `initialSpeedRatio` | Initial rotor speed divided by rated speed |

Change a copy of a scenario for a single experiment:

```matlab
startup
scenario = findScenario("multiple_wind_changes");
scenario.name = "double_gust";
scenario.title = "Two gusts of 3 m/s";
scenario.windSpeeds = [15 18 15 18 15];      % m/s
scenario.startTime = [10 20 40 50];          % s
scenario.rampDuration = [0 5 0 5];           % s
scenario.duration = 70;                      % s
results = simulateExperiment(createExperiment(scenario, "pid"));
disp(measureWindResponses(results, scenario.startTime))
```

Each change must start after the previous one has ended. The profile rejects anything else.

Controller, time step, start values and all models can be changed as well. [Closed-loop simulation](closed_loop_simulation.md) lists the options.

## 8. Reproduce the results

```matlab
run("experiments/closed_loop_validation/runScenarios.m")
```

The script simulates all ten combinations, prints the numbers of this document, and stores the data and figures. It takes a minute or two. Fuzzy Logic Toolbox is needed for the fuzzy controller.
