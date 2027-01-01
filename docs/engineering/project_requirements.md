# Project requirements

This document defines what the finished project must do and how well it must do it. It also separates what exists today from what is only planned.

**Current stage:** Milestone 11, performance evaluation. The original and the tuned versions of the fuzzy and the PID controller have been compared in 540 simulations with identical conditions. Neither controller is better everywhere. The [evaluation report](../../reports/experiment_reports/performance_evaluation.md) contains the results.

## 1. The problem in plain terms

A wind turbine turns wind into rotation, and rotation into electricity. Above a certain wind speed, called the *rated* wind speed, the wind carries more energy than the machine is built to handle. The turbine then has to discard some of that energy to keep its rotor speed and electrical power near their rated values.

It does this by *pitching* the blades, which means rotating each blade about its own long axis so that it catches less wind. The project builds a controller that decides how fast to pitch the blades, and compares it fairly with a conventional controller.

### Terms used in the documents

| Term | Meaning |
|---|---|
| Rated value | The value that the turbine is designed to hold in strong wind |
| Above-rated region | Wind speeds at which the turbine must limit the energy it captures |
| Torque | Turning force. Wind torque speeds the rotor up, and generator torque slows it down |
| Pitch angle, pitch rate | The blade's rotation about its own axis, and how fast that angle changes |
| Actuator | The physical mechanism that moves the blades. It has limits and reacts with a lag |
| Plant | Control engineering's word for the system being controlled, here the turbine |
| Closed loop | The controller's output changes the turbine, which changes the controller's next input |
| Fuzzy inference system (FIS) | A set of readable IF-THEN rules evaluated with degrees of truth instead of true or false |
| PID controller | A standard controller that reacts to the present error, its accumulated sum and its rate of change |
| Anti-windup | Logic that stops the accumulated error from growing while the actuator is at a limit |
| Reduced-order model | A simplified model that keeps only the behaviour that matters for the question being studied |

## 2. What exists now

| ID | Capability | Where |
|---|---|---|
| F-01 | Initialise a MATLAB session from any clone location | `startup.m` |
| F-02 | Report the project stage and readiness | `main.m` |
| F-03 | Detect missing MathWorks products | `src/utilities/checkEnvironment.m` |
| F-04 | Keep project settings in one place | `config/projectConfig.m` |
| F-05 | Test the project setup automatically | `tests/unit/ProjectFoundationTest.m` |
| F-06 | Calculate aerodynamic power and torque from wind, rotor speed and pitch | `src/turbine/calculateAerodynamics.m` |
| F-07 | Simulate the rotor speed for a given wind and pitch angle, without a controller | `src/turbine/simulateTurbine.m` |
| F-08 | Check the model against the NREL report | `tests/validation`, `experiments/turbine_verification` |
| F-09 | Move the blades within angle and rate limits, with a response lag | `src/actuator/updatePitchActuator.m` |
| F-10 | Simulate the pitch actuator alone for a sequence of requests | `src/actuator/simulatePitchActuator.m`, `experiments/actuator_verification` |
| F-11 | Build the fuzzy system with its variables, membership functions and nine rules | `config/fuzzyConfig.m`, `src/fis/createPitchFIS.m`, `src/fis/addPitchRules.m` |
| F-12 | Convert physical values to normalised fuzzy inputs, and the output to a pitch rate | `src/fis/normalizeFuzzyInputs.m`, `src/fis/scalePitchRateOutput.m` |
| F-13 | Show how the fuzzy system reacts to every combination of inputs | `experiments/fuzzy_rule_base` |
| F-14 | Calculate a pitch-rate command from the rotor speed | `src/controllers/updateFuzzyController.m` |
| F-15 | Simulate turbine, actuator and controller in a closed loop | `src/simulation/simulateClosedLoop.m`, `experiments/fuzzy_closed_loop` |
| F-16 | Describe constant, stepping, ramping and repeatedly changing wind, and five ready scenarios | `src/simulation/createWindProfile.m`, `config/simulationConfig.m` |
| F-17 | Create a basic Simulink version of the closed loop | `models/buildClosedLoopModel.m` |
| F-18 | Calculate a pitch-rate command with a PID controller, including anti-windup and a derivative filter | `config/pidConfig.m`, `src/controllers/updatePidController.m` |
| F-19 | Choose the controller through the configuration | `src/controllers/createController.m`, `config/simulationConfig.m` |
| F-20 | Derive PID gains from the turbine model and calculate their damping | `src/controllers/calculatePidGains.m`, `src/evaluation/calculateLoopDamping.m`, `experiments/pid_controller` |
| F-21 | Describe a complete closed-loop experiment in one structure and run it | `src/simulation/createExperiment.m`, `src/simulation/simulateExperiment.m` |
| F-22 | Store a simulation with its description, units and origin, without replacing earlier files | `src/simulation/saveSimulationResult.m`, `src/simulation/describeSignals.m` |
| F-23 | Check the recorded signals, the physical laws and the numerical accuracy | `src/simulation/validateResults.m`, `src/evaluation/checkPhysicalConsistency.m`, `experiments/closed_loop_validation` |
| F-24 | Measure the reaction to each wind change and draw figures with common axes | `src/evaluation/measureWindResponses.m`, `src/evaluation/plotClosedLoopResults.m` |
| F-25 | Generate repeatable turbulent wind with a Kaimal spectrum, averaged over the rotor | `src/simulation/generateTurbulence.m`, `src/simulation/addTurbulence.m` |
| F-26 | Measure the rotor speed with noise, bias and an optional filter | `src/simulation/createSpeedSensor.m`, `src/simulation/updateSpeedSensor.m` |
| F-27 | Run, store, draw and describe the seven disturbance experiments with both controllers | `config/experimentConfig.m`, `src/experiments`, `src/evaluation/plotDisturbanceResults.m`, `src/evaluation/summarizeSimulation.m` |
| F-28 | Calculate performance metrics and combine them into one score with configurable weights | `src/evaluation/calculatePerformanceMetrics.m`, `src/evaluation/calculateObjective.m` |
| F-29 | Search better parameters for either controller within bounds, and store every candidate | `config/optimisationConfig.m`, `src/optimisation`, `experiments/controller_optimisation` |
| F-30 | Change scaling and membership functions while keeping the fuzzy system valid | `src/fis/setMembershipShape.m`, `src/fis/calculateMembershipOverlap.m`, `src/optimisation/checkCandidate.m` |
| F-31 | Keep the original and the tuned parameters side by side and compare them in unseen winds | `config/tunedPidConfig.m`, `config/tunedFuzzyConfig.m`, `src/optimisation/compareConfigurations.m` |
| F-32 | Simulate both controllers under identical conditions, check that they were identical, and keep failed runs | `config/comparisonConfig.m`, `src/comparison`, `experiments/controller_comparison` |
| F-33 | Describe repeated simulations with statistics and test paired differences | `src/evaluation/calculateTrialStatistics.m`, `src/evaluation/calculateSignedRankPValue.m`, `src/evaluation/comparePairedTrials.m` |
| F-34 | Create the tables and figures of the comparison from stored simulations | `src/evaluation/createPerformanceTables.m`, `experiments/controller_comparison/runComparisonReport.m` |

## 3. Functional requirements

Functional requirements describe what the system must do. The *Status* column shows what is implemented.

| ID | The system must | Location | Done when | Status |
|---|---|---|---|---|
| FR-01 | Model a variable-speed wind turbine based on the NREL 5-MW reference turbine | `src/turbine` | Steady-state results agree with published reference values within a documented tolerance | **Done** |
| FR-02 | Simulate above-rated wind conditions | `src/simulation` | A closed-loop run covers the chosen above-rated wind range | **Done** for 12 to 25 m/s |
| FR-03 | Calculate aerodynamic power and torque | `src/turbine` | Unit tests confirm the calculations against independently known values | **Done** |
| FR-04 | Model rotor speed dynamics | `src/turbine` | The rotor accelerates, slows down and holds speed correctly for known torque balances | **Done** |
| FR-05 | Calculate generated electrical power | `src/turbine` | Drivetrain and generator assumptions are documented and tested | **Done** |
| FR-06 | Model blade pitch behaviour, including angle limits, rate limits and response lag | `src/actuator` | Tests show that the blade angle and rate never exceed their limits | **Done** |
| FR-07 | Control pitch with a Type-1 Mamdani fuzzy inference system | `src/fis`, `src/controllers` | Every rule is tested and the controller closes the loop | **Done**, with known weaknesses |
| FR-08 | Provide a PID baseline with anti-windup | `src/controllers` | It closes the loop on the same plant and actuator as the fuzzy controller | **Done**. Its gains are tuned, but not for noise |
| FR-09 | Support steady, step, ramp and turbulent wind profiles | `src/simulation` | Each profile is configurable and repeatable | **Done**, with a simplified turbulence model |
| FR-10 | Support measurement noise, bias, delay and disturbances | `src/simulation` | Each effect can be switched on independently and repeated exactly | **Done** for noise, bias and filter. A fixed measurement delay is missing |
| FR-11 | Calculate performance metrics | `src/evaluation` | Each metric is tested on a signal with a known answer | **Done** |
| FR-12 | Compare the controllers under identical conditions | `src/comparison`, `src/evaluation` | Both controllers receive the same wind, noise, plant and actuator | **Done** for 21 wind situations. Changed turbine parameters are still missing |
| FR-13 | Provide a Simulink version of the closed loop | `models` | It agrees with the MATLAB simulation within a documented tolerance | In progress: basic version with the fuzzy controller agrees, no sensor effects or PID controller |

### Performance metrics

- **Speed regulation:** root-mean-square error (RMSE), mean and integrated absolute error, maximum overshoot and settling time.
- **Power regulation:** RMSE from rated power, and fluctuation in turbulent wind.
- **Pitch use:** total blade movement, and average and maximum pitch rate.
- **Limits:** time spent at an actuator limit, and how often a controller asks for more than the actuator can deliver. The simulated actuator enforces its limits, so counting violations of the actual blade angle would always give zero.
- **Cost:** controller execution time per simulation step.

[Performance measures](../validation/performance_metrics.md) defines each one, and the [comparison method](../validation/controller_comparison_methodology.md) explains how the controllers are compared.

The project must report measured results even where the PID baseline performs better.

## 4. Non-functional requirements

Non-functional requirements describe the qualities the project must have.

| ID | Quality | What it means here | Status |
|---|---|---|---|
| NFR-01 | Modular architecture | Each module has one responsibility and its own folder | Applied to all existing modules |
| NFR-02 | Reproducible experiments | The same configuration and random seed give the same result | Applied: a stored experiment gives the identical result without any other setting. Wind, noise and search candidates come from stored seeds |
| NFR-03 | Configurable parameters | Values are changed in `config`, not inside algorithms | Applied to all existing modules |
| NFR-04 | Testability | Calculations are functions with explicit inputs and outputs | Applied to existing code |
| NFR-05 | Numerical consistency | One unit system, documented time steps, and matching MATLAB and Simulink results | Applied, and checked against Simulink |
| NFR-06 | Clear documentation | Assumptions and decisions are written down with their reasons | In place for this stage |
| NFR-07 | Maintainable MATLAB code | Code follows the [development guidelines](development_guidelines.md) | Applied to existing code |
| NFR-08 | Separation of concerns | Physical modelling, control logic and evaluation do not depend on each other's internals | Defined in the [architecture](../architecture/system_architecture.md), applied to modelling, control, evaluation and search |

## 5. Out of scope

- Below-rated operation, start-up and shutdown of the turbine.
- Full aeroelastic simulation, meaning bending blades and towers.
- Type-2 fuzzy logic, neural networks and reinforcement learning.
- Control of a real turbine. This is a simulation study.

OpenFAST integration is an optional extension after the main project is complete.
