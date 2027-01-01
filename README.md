# Fuzzy Logic-Based Wind Turbine Pitch Control System

A MATLAB and Simulink project to design a fuzzy logic controller for wind turbine blade pitch, and to compare it fairly with a conventional PID controller.

> **Status: the fuzzy and the PID controller have been compared in 540 simulations with identical conditions. Neither is better everywhere.** PID is better after sudden wind changes and with a noisy speed sensor. The tuned fuzzy controller is more accurate in turbulence and gradual wind changes, as long as the sensor is exact. The results are valid for this simplified model only. See the [evaluation report](reports/experiment_reports/performance_evaluation.md).

## Overview

The project simulates a simplified version of the NREL 5-MW reference wind turbine in strong wind. A Type-1 Mamdani fuzzy inference system, which is a set of readable IF-THEN rules, decides how fast to turn the blades. A conventional PID controller solves the same task with the same turbine and actuator, as the baseline.

## Engineering problem

Above its rated wind speed, a turbine receives more wind energy than it is designed to convert. It turns, or *pitches*, its blades to capture less of that energy and hold rotor speed and electrical power near their rated values.

This is difficult for three reasons:

- The wind changes constantly and cannot be controlled.
- The effect of a pitch change depends on the wind speed, so the system is nonlinear.
- The blades move at a limited speed, and excessive movement wears the mechanism.

## Objectives

- Build a reduced-order turbine model and check it against published reference values.
- Design an explainable fuzzy pitch controller.
- Implement a properly tuned conventional baseline.
- Test both controllers with wind steps, ramps, turbulence, sensor noise and changed parameters.
- Report measured results, including any cases where the conventional controller performs better.

## Technical stack

| Product | Purpose | Needed |
|---|---|---|
| MATLAB | Modelling, simulation, evaluation and tests | Required |
| Simulink | Second version of the closed loop, as an independent check | Required for this part |
| Fuzzy Logic Toolbox | Mamdani fuzzy inference system | Required |
| Control System Toolbox | Control analysis. Not used so far, the PID controller does not need it | Optional |

## Architecture

```
Wind --> Turbine --> Rotor speed --> Speed error --> Fuzzy or PID controller
            ^                                                 |
            |                                                 v
            +------------- Blade pitch angle <-------- Pitch actuator
```

The [closed-loop architecture](docs/architecture/closed_loop_architecture.md) explains the existing loop, and the [system architecture](docs/architecture/system_architecture.md) the complete plan with its main design decisions.

## Repository structure

```
fuzzy-pitch-control/
├── main.m             Main entry point
├── startup.m          Session setup: path, output folders, product check
├── config/            Project, turbine, actuator, controller and simulation settings
├── data/              NREL reference data (raw) and generated data (processed)
├── models/            Code that builds the Simulink model
├── src/
│   ├── fis/           Fuzzy inference system
│   ├── controllers/   Fuzzy and PID controllers
│   ├── turbine/       Aerodynamics, rotor dynamics and power
│   ├── actuator/      Blade pitch mechanism
│   ├── simulation/    Closed loop, wind, turbulence and speed sensor
│   ├── experiments/   Runs, stores and reports experiments
│   ├── evaluation/    Performance metrics, statistics, tables and plots
│   ├── comparison/    Runs all controllers in identical conditions
│   ├── optimisation/  Search for better controller parameters
│   └── utilities/     Shared helpers
├── experiments/       Checks of every module and closed-loop experiments
├── tests/             Unit, integration and validation tests
├── results/           Generated output, not stored in Git
├── reports/           Technical report, experiment reports and presentation
└── docs/              Architecture, engineering, controller design and validation
```

Folders without content yet hold only a `.gitkeep` file, because Git does not store empty folders.

## Prerequisites

- MATLAB. The current code has been run in R2025b and R2026b.
- Fuzzy Logic Toolbox, for the fuzzy system. The turbine, the actuator and the PID controller run without it.
- Simulink, installed **in the same MATLAB release**, for the Simulink version of the loop.
- Git.

To see what a MATLAB installation contains, run:

```matlab
ver
which simulink -all
which mamfis -all
which evalfis -all
```

## Setup

1. Clone the repository.
2. Open MATLAB and change the current folder to the repository.
3. Run the project:

   ```matlab
   main
   ```

4. Run the tests:

   ```matlab
   results = runtests("tests", "IncludeSubfolders", true)
   assertSuccess(results)
   ```

`main` should end with `Project foundation: READY` and list any missing products. To set up a session without the full report, run `startup`. Its path changes last only until MATLAB closes.

## Fuzzy or PID? The comparison

Four configurations faced the same 21 wind situations with the same random numbers: both controllers, each with its original and its tuned settings. Speed error (root mean square) in % of rated speed, where smaller is better:

| Situation | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|
| Sudden increase, 14 to 16 m/s | 0.87 | **0.53** | 1.11 | 0.58 |
| Sudden drop, 25 to 13 m/s | 12.7 | **5.0** | rotor lost | 5.2 |
| Gradual increase, 13 to 20 m/s | 0.15 | 0.31 | **0.03** | 0.29 |
| Turbulence, mean 20 m/s | 0.50 | 0.50 | **0.16** | 0.51 |
| Strong sensor noise | 3.29 | 1.05 | 1.61 | **0.34** |
| Strong noise with a filter | 2.06 | **0.38** | 3.98 | 0.59 |
| Turbulence, noise and sensor bias | 4.66 | 1.93 | 3.88 | **1.21** |

*(Mean of 20 seeds for the situations with turbulence or noise)*

![Tuned fuzzy against tuned PID](reports/experiment_reports/figures/comparison_overview_B.png)

- **The advantage in turbulence comes from a stronger reaction, not from fuzzy logic itself.** A PID controller with the same strength was just as accurate there, and useless with noise.
- **Noise makes both fuzzy controllers hold a wrong speed,** because their rules treat rising and falling speed differently.
- **The fuzzy controller needs about 25 times as much calculation time** in MATLAB. Both are far below the time step.

Repeat everything, which takes about two hours:

```matlab
run("experiments/controller_comparison/runAllComparisonExperiments.m")
```

The [evaluation report](reports/experiment_reports/performance_evaluation.md) contains all results with their statistics and limits. [How the controllers are compared](docs/validation/controller_comparison_methodology.md) explains the method, and [performance measures](docs/validation/performance_metrics.md) every number.

## Closed-loop simulation

Describe an experiment, run it and store it with everything needed to repeat it:

```matlab
startup
experiment = createExperiment("wind_step", "fuzzy");     % or "pid"
results = simulateExperiment(experiment);
plotClosedLoopResults(results, experiment.title);
filePath = saveSimulationResult(experiment, results);
```

Only the controller changes between `"fuzzy"` and `"pid"`. Turbine, actuator, wind, start values and time step stay the same.

![Closed loop with several wind changes](docs/engineering/figures/multiple_wind_changes_fuzzy_overview.png)

Lowest and highest rotor speed in the five scenarios, with a reference of 12.100 rpm:

| Scenario | Fuzzy | PID |
|---|---|---|
| Constant 18 m/s, rotor starts 5 % too fast | 11.515 to 12.705 rpm | 12.053 to 12.705 rpm |
| Sudden increase from 14 to 16 m/s | 11.640 to 12.427 rpm | 12.060 to 12.466 rpm |
| Gradual increase from 13 to 20 m/s | 12.062 to 12.152 rpm | 12.046 to 12.205 rpm |
| Gradual decrease from 20 to 13 m/s | 12.028 to 12.100 rpm | 12.047 to 12.184 rpm |
| Four changes between 14 and 18 m/s | 11.564 to 12.412 rpm | 11.756 to 12.446 rpm |

These numbers do not rate the controllers. They belong to the original parameters, the sensor is exact, and the scenarios are few. The [comparison](#fuzzy-or-pid-the-comparison) does.

Run every scenario with both controllers and check the simulation itself:

```matlab
run("experiments/closed_loop_validation/runAllValidationExperiments.m")
```

[Closed-loop simulation](docs/engineering/closed_loop_simulation.md) explains the environment, [simulation scenarios](docs/engineering/simulation_scenarios.md) the behaviour in each situation, and [simulation validation](docs/engineering/simulation_validation.md) why the results can be trusted and where they end.

## Wind and sensor disturbances

Real wind is never steady, and a real sensor is never exact. Seven experiments show what this does to both controllers:

| Experiment | What is different | Name |
|---|---|---|
| A | Nothing, as a reference | `baseline` |
| B | Turbulent wind for ten minutes | `turbulent_wind` |
| C | Random errors in the measured rotor speed | `sensor_noise` |
| D, E | A sensor that reports 1 % too much or too little | `positive_bias`, `negative_bias` |
| F | The errors of C, smoothed by a filter | `sensor_filter` |
| G | Turbulence, noise and bias together | `combined_disturbances` |

```matlab
run("experiments/runAllDisturbanceExperiments.m")         % everything, several minutes
results = simulateExperiment(createExperiment("sensor_noise", "pid"));   % one run
```

![Turbulence, noise and bias together](docs/engineering/figures/combined_disturbances_fuzzy_overview.png)

Every random number follows from a stored seed, so each experiment can be repeated exactly, and both controllers face the same wind and the same errors. The turbine always moves with its actual speed. Only the controller sees the measured one.

What the first runs show: a sensor bias shifts the rotor speed by the same amount with both controllers. Noise makes the fuzzy controller hold a speed that is 3 % too low, and drives the command of the PID controller to its limits. A filter reduces the noise and adds a delay, which can make the loop swing. The [experiment framework](docs/engineering/experiment_framework.md) contains all results, and explains why they are no ranking. The models have their own documents: [wind](docs/engineering/wind_disturbance_modelling.md) and [sensor](docs/engineering/sensor_measurement_modelling.md).

## Fuzzy controller

Run the experiments that explain its behaviour:

```matlab
run("experiments/fuzzy_closed_loop/runAllClosedLoopExperiments.m")
```

Build and open the Simulink version:

```matlab
open_system(buildClosedLoopModel(simulationConfig().scenarios(2)))
```

The rotor becomes too slow after a gust because no rule reacts early to a falling speed. An extreme drop from 25 to 12 m/s even stops the rotor. [Fuzzy controller integration](docs/controller_design/fuzzy_controller_integration.md) explains both causes.

## PID controller

The PID controller adds three reactions: to the error now, to the error added up over time, and to its trend. Its output is a pitch rate, limited to what the actuator can deliver. The integral stops growing while the output is at its limit.

```matlab
startup
results = simulateExperiment(createExperiment("wind_step", "pid"));
plot(results.time, [results.controller.proportionalDeg, ...
    results.controller.integralDeg, results.controller.derivativeDeg])
legend("Proportional", "Integral", "Derivative")
```

![PID contributions after a wind step](docs/controller_design/figures/closed_loop_wind_step_pid_contributions.png)

Run the tuning steps, all scenarios and the checks:

```matlab
run("experiments/pid_controller/runAllPidExperiments.m")
```

The gains were calculated from the turbine model and checked in simulations. They are tuned without noise, and not optimal. [PID controller](docs/controller_design/pid_controller.md) explains how it works, and [PID tuning](docs/controller_design/pid_tuning.md) shows where the gains come from and all results.

## Controller tuning

A search looks for better parameters of either controller. It weighs speed error, overshoot, settling, power and blade movement in one score. Other winds, which the search never saw, then check the result:

| | Score in the tuning winds | Score in unseen winds | Better in | Main weakness |
|---|---|---|---|---|
| PID, original → tuned | 0.747 → 0.650 | 0.915 → 0.758 | 6 of 13 cases, all with a noisy sensor except one | Less damping: 0.30 instead of 0.41 |
| Fuzzy, original → tuned | 1.026 → 0.748 | 1.232 → 1.124 | 9 of 13 cases, mainly turbulence and noise | Swings without end when the sensor signal is filtered |

*(Smaller is better. Compare each controller only with itself. The formal comparison has its own section)*

**The original parameters stay the default**, because both tuned versions lose something important. They can be used on request:

```matlab
startup
experiment = createExperiment("sensor_noise", "pid", ControllerConfig=tunedPidConfig());
results = simulateExperiment(experiment);
```

Repeat all searches and checks, which takes about two hours:

```matlab
run("experiments/controller_optimisation/runAllOptimisationExperiments.m")
```

![Validation of the PID controller](docs/controller_design/figures/optimisation_validation_pid.png)

[How the controllers are tuned](docs/controller_design/optimisation_methodology.md) explains the method. The results are in [PID tuning by search](docs/controller_design/pid_optimisation.md) and [fuzzy tuning by search](docs/controller_design/fuzzy_optimisation.md).

## Turbine model

Run every turbine experiment:

```matlab
run("experiments/turbine_verification/runAllTurbineExperiments.m")
```

Or simulate a wind step yourself:

```matlab
startup
turbine = getTurbineParameters();
wind = createInputProfile([0 20], [14 15], "previous");   % m/s, step after 20 s
pitch = findSteadyPitchAngle(turbine, 14);                % rad, balances 14 m/s
results = simulateTurbine(turbine, wind, pitch, 100);     % 100 s
plot(results.time, results.rotorSpeedRpm)
```

The model reproduces NREL's published steady pitch angles within 0.45° from 12 to 25 m/s, without any tuning. The [validation document](docs/validation/turbine_model_validation.md) shows all results, and the [limitations](docs/engineering/model_limitations.md) explain what the model cannot show.

## Pitch actuator model

Run every actuator experiment:

```matlab
run("experiments/actuator_verification/runAllActuatorExperiments.m")
```

Or request a pitch rate yourself:

```matlab
startup
actuator = getPitchActuatorParameters();
request = createInputProfile([0 1 4], [0 12 0], "previous");  % deg/s
results = simulatePitchActuator(actuator, request, 6);        % 6 s
plot(results.time, [results.requestedPitchRateDeg, results.pitchRateDeg])
```

The blades turn by at most 8°/s, stay between 0° and 90°, and follow a request with a lag of 0.3 s. The limits come from the NREL report. The lag is an assumption based on other turbines, as the [pitch actuator document](docs/engineering/pitch_actuator_model.md) explains.

## Fuzzy system

The two inputs are the rotor speed error and its rate of change. The output is a pitch-rate command.

| | Falling | Stable | Rising |
|---|---|---|---|
| **Too slow** | Decrease | Decrease | Hold |
| **Rated speed** | Hold | Hold | Increase |
| **Too fast** | Increase | Increase Fast | Increase Fast |

Evaluate all rules and draw the control surface:

```matlab
run("experiments/fuzzy_rule_base/runAllRuleBaseExperiments.m")
```

Show the reasons for the scaling and the membership functions:

```matlab
run("experiments/fuzzy_system_design/runAllFuzzyDesignExperiments.m")
```

Or ask the system yourself:

```matlab
startup
config = fuzzyConfig();
fis = createPitchFIS(config);                       % 2 inputs, 1 output, 9 rules
command = evalfis(fis, [0.5 0]);                    % too fast, at a constant speed
pitchRateDeg = scalePitchRateOutput(config, command)   % 4.7 deg/s
```

![Fuzzy control surface](docs/controller_design/figures/fuzzy_control_surface.png)

The [fuzzy system design](docs/controller_design/fuzzy_system_design.md) explains the concepts, and the [rule base](docs/controller_design/fuzzy_rule_base.md) gives the reason for each rule. The rules are a first hypothesis. The [control surface analysis](docs/controller_design/fuzzy_control_surface_analysis.md) predicts their weaknesses, and the closed loop confirms most of the important ones.

## Development status

| Area | Status |
|---|---|
| Repository structure and setup code | Done |
| Requirements, architecture, assumptions and guidelines | Done |
| Reduced-order turbine model and its verification experiments | Done |
| Pitch actuator model and its verification experiments | Done |
| Fuzzy inference system: variables, membership functions and scaling | Done |
| Fuzzy rule base and control surface analysis | Done |
| Fuzzy controller and closed-loop simulation with constant, step and ramp wind | Done |
| Simulink version of the closed loop | Basic version with the fuzzy controller done |
| PID controller with anti-windup, tuning and controller selection | Done |
| Simulation environment: repeatable experiments, five scenarios, storage and checks | Done |
| Turbulent wind, sensor noise, bias and filter, with seven repeatable experiments | Done |
| Performance metrics and controller tuning by search, with validation in unseen winds | Done |
| Formal comparison of the controllers, with statistics and causes | Done |

## Future milestones

This order is provisional:

1. Validation of the complete system, and tests with changed turbine parameters
2. Simulink model with both controllers
3. Technical report and presentation

OpenFAST integration is an optional extension after these.

## Documentation

- **[Evaluation report: fuzzy or PID?](reports/experiment_reports/performance_evaluation.md)** with its [method](docs/validation/controller_comparison_methodology.md) and its [performance measures](docs/validation/performance_metrics.md)
- [Project requirements](docs/engineering/project_requirements.md)
- [System architecture](docs/architecture/system_architecture.md) and [closed-loop architecture](docs/architecture/closed_loop_architecture.md)
- [Closed-loop simulation](docs/engineering/closed_loop_simulation.md), [scenarios](docs/engineering/simulation_scenarios.md), [validation](docs/engineering/simulation_validation.md) and [methodology](docs/engineering/simulation_methodology.md)
- [Experiment framework](docs/engineering/experiment_framework.md), [wind disturbances](docs/engineering/wind_disturbance_modelling.md) and [speed sensor](docs/engineering/sensor_measurement_modelling.md)
- [Fuzzy controller integration](docs/controller_design/fuzzy_controller_integration.md)
- [PID controller](docs/controller_design/pid_controller.md) and [PID tuning](docs/controller_design/pid_tuning.md)
- [How the controllers are tuned](docs/controller_design/optimisation_methodology.md), [PID tuning by search](docs/controller_design/pid_optimisation.md) and [fuzzy tuning by search](docs/controller_design/fuzzy_optimisation.md)
- [Engineering assumptions](docs/engineering/assumptions.md)
- [Turbine model](docs/engineering/turbine_model.md), [parameters](docs/engineering/turbine_parameters.md) and [limitations](docs/engineering/model_limitations.md)
- [Pitch actuator model](docs/engineering/pitch_actuator_model.md)
- [Fuzzy system design](docs/controller_design/fuzzy_system_design.md), [membership functions](docs/controller_design/membership_functions.md) and [scaling](docs/controller_design/scaling_and_normalization.md)
- [Fuzzy rule base](docs/controller_design/fuzzy_rule_base.md), [inference process](docs/controller_design/fuzzy_inference_process.md) and [control surface analysis](docs/controller_design/fuzzy_control_surface_analysis.md)
- [Turbine model validation](docs/validation/turbine_model_validation.md)
- [Development guidelines](docs/engineering/development_guidelines.md)

## Data sources

The turbine values come from the NREL report *Definition of a 5-MW Reference Wind Turbine for Offshore System Development* (NREL/TP-500-38060, 2009). The power coefficient table comes from the [ROSCO](https://github.com/NatLabRockies/ROSCO) project under the Apache License 2.0. See [the data folder](data/raw/nrel5mw/README.md).
