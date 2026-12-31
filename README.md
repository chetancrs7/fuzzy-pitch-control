# Fuzzy Logic-Based Wind Turbine Pitch Control System

A MATLAB and Simulink project to design a fuzzy logic controller for wind turbine blade pitch, and to compare it fairly with a conventional PID controller.

> **Status: foundation stage.** The repository structure, setup code and engineering documents exist. The turbine model, controllers and simulations have **not** been implemented, and there are no performance results yet.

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
├── data/              Reference data (raw) and generated data (processed)
├── models/            Simulink models
├── src/
│   ├── fis/           Fuzzy inference system
│   ├── controllers/   Fuzzy and PID controllers
│   ├── turbine/       Aerodynamics, rotor dynamics and power
│   ├── actuator/      Blade pitch mechanism
│   ├── simulation/    Closed loop, wind profiles and sensor effects
│   ├── evaluation/    Performance metrics and comparison
│   └── utilities/     Shared helpers
├── experiments/       Steady state, wind disturbances, turbulence, noise, sensitivity
├── tests/             Unit, integration and validation tests
├── results/           Generated output, not stored in Git
├── reports/           Technical report, experiment reports and presentation
└── docs/              Architecture, engineering, controller design and validation
```

Folders without content yet hold only a `.gitkeep` file, because Git does not store empty folders.

## Prerequisites

- MATLAB. The current setup code has been run in R2025b and R2026b.
- Simulink and Fuzzy Logic Toolbox, installed **in the same MATLAB release**, for later milestones. The foundation itself runs without them.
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

## Development status

| Area | Status |
|---|---|
| Repository structure and setup code | Done |
| Requirements, architecture, assumptions and guidelines | Done |
| Turbine, actuator, controllers, experiments and Simulink models | Not started |

## Future milestones

This order is provisional:

1. Turbine parameters and the reduced-order turbine model
2. Pitch actuator
3. Wind profiles, sensor effects and the closed-loop simulation
4. PID baseline
5. Fuzzy controller
6. Performance metrics and controller comparison
7. Experiments and robustness tests
8. Simulink model and its agreement test
9. Technical report and presentation

OpenFAST integration is an optional extension after these.

## Documentation

- [Project requirements](docs/engineering/project_requirements.md)
- [System architecture](docs/architecture/system_architecture.md)
- [Engineering assumptions](docs/engineering/assumptions.md)
- [Development guidelines](docs/engineering/development_guidelines.md)
