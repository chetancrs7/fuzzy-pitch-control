# Fuzzy Logic-Based Wind Turbine Pitch Control System

A MATLAB and Simulink project to design a fuzzy logic controller for wind turbine blade pitch, and to compare it fairly with a conventional PID controller.

> **Status: turbine model complete.** The reduced-order turbine model runs, is tested and has been compared with the NREL report. The pitch actuator, controllers and closed-loop simulation have **not** been implemented, so nothing regulates the turbine yet and there are no controller results.

## Overview

The project will simulate a simplified version of the NREL 5-MW reference wind turbine in strong wind. A Type-1 Mamdani fuzzy inference system, which is a set of readable IF-THEN rules, will decide how fast to turn the blades. A PID controller will solve the same task under identical conditions as the baseline.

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

## Planned technical stack

| Product | Purpose | Needed |
|---|---|---|
| MATLAB | Modelling, simulation, evaluation and tests | Required |
| Simulink | Closed-loop system model | Required by later milestones |
| Fuzzy Logic Toolbox | Mamdani fuzzy inference system | Required by later milestones |
| Control System Toolbox | PID design and control analysis | Optional |

## Planned architecture

```
Wind --> Turbine --> Rotor speed --> Speed error --> Fuzzy or PID controller
            ^                                                 |
            |                                                 v
            +------------- Blade pitch angle <-------- Pitch actuator
```

The [system architecture](docs/architecture/system_architecture.md) explains each component and the main design decisions.

## Repository structure

```
fuzzy-pitch-control/
├── main.m             Main entry point
├── startup.m          Session setup: path, output folders, product check
├── config/            Project settings, and later all parameters
├── data/              NREL reference data (raw) and generated data (processed)
├── models/            Simulink models
├── src/
│   ├── fis/           Fuzzy inference system
│   ├── controllers/   Fuzzy and PID controllers
│   ├── turbine/       Aerodynamics, rotor dynamics and power
│   ├── actuator/      Blade pitch mechanism
│   ├── simulation/    Closed loop, wind profiles and sensor effects
│   ├── evaluation/    Performance metrics and comparison
│   └── utilities/     Shared helpers
├── experiments/       Turbine verification, and later the controller experiments
├── tests/             Unit, integration and validation tests
├── results/           Generated output, not stored in Git
├── reports/           Technical report, experiment reports and presentation
└── docs/              Architecture, engineering, controller design and validation
```

Folders without content yet hold only a `.gitkeep` file, because Git does not store empty folders.

## Prerequisites

- MATLAB. The current code has been run in R2025b and R2026b.
- Simulink and Fuzzy Logic Toolbox, installed **in the same MATLAB release**, for later milestones. The turbine model needs neither.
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

## Development status

| Area | Status |
|---|---|
| Repository structure and setup code | Done |
| Requirements, architecture, assumptions and guidelines | Done |
| Reduced-order turbine model and its verification experiments | Done |
| Pitch actuator, controllers, controller experiments and Simulink models | Not started |

## Future milestones

This order is provisional:

1. Pitch actuator
2. Wind profiles, sensor effects and the closed-loop simulation
3. PID baseline
4. Fuzzy controller
5. Performance metrics and controller comparison
6. Experiments and robustness tests
7. Simulink model and its agreement test
8. Technical report and presentation

OpenFAST integration is an optional extension after these.

## Documentation

- [Project requirements](docs/engineering/project_requirements.md)
- [System architecture](docs/architecture/system_architecture.md)
- [Engineering assumptions](docs/engineering/assumptions.md)
- [Turbine model](docs/engineering/turbine_model.md), [parameters](docs/engineering/turbine_parameters.md) and [limitations](docs/engineering/model_limitations.md)
- [Turbine model validation](docs/validation/turbine_model_validation.md)
- [Development guidelines](docs/engineering/development_guidelines.md)

## Data sources

The turbine values come from the NREL report *Definition of a 5-MW Reference Wind Turbine for Offshore System Development* (NREL/TP-500-38060, 2009). The power coefficient table comes from the [ROSCO](https://github.com/NatLabRockies/ROSCO) project under the Apache License 2.0. See [the data folder](data/raw/nrel5mw/README.md).
