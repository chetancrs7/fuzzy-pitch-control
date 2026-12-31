# Project requirements

This document defines what the finished project must do and how well it must do it. It also separates what exists today from what is only planned.

**Current stage:** Milestone 05, fuzzy rule base. The turbine model, the actuator model and the fuzzy system with its rules exist. The PID controller and the closed-loop simulation do not.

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

## 3. Functional requirements

Functional requirements describe what the system must do. The turbine and pitch actuator models are implemented, and the fuzzy system is partly implemented. Everything else is planned.

| ID | The system must | Location | Done when | Status |
|---|---|---|---|---|
| FR-01 | Model a variable-speed wind turbine based on the NREL 5-MW reference turbine | `src/turbine` | Steady-state results agree with published reference values within a documented tolerance | **Done** |
| FR-02 | Simulate above-rated wind conditions | `src/simulation` | A closed-loop run covers the chosen above-rated wind range | Planned |
| FR-03 | Calculate aerodynamic power and torque | `src/turbine` | Unit tests confirm the calculations against independently known values | **Done** |
| FR-04 | Model rotor speed dynamics | `src/turbine` | The rotor accelerates, slows down and holds speed correctly for known torque balances | **Done** |
| FR-05 | Calculate generated electrical power | `src/turbine` | Drivetrain and generator assumptions are documented and tested | **Done** |
| FR-06 | Model blade pitch behaviour, including angle limits, rate limits and response lag | `src/actuator` | Tests show that the blade angle and rate never exceed their limits | **Done** |
| FR-07 | Control pitch with a Type-1 Mamdani fuzzy inference system | `src/fis`, `src/controllers` | Every rule is tested and the controller closes the loop | In progress: every rule is tested, no closed loop |
| FR-08 | Provide a PID baseline with anti-windup | `src/controllers` | It closes the loop on the same plant and actuator as the fuzzy controller | Planned |
| FR-09 | Support steady, step, ramp and turbulent wind profiles | `src/simulation` | Each profile is configurable and repeatable | Planned |
| FR-10 | Support measurement noise, bias, delay and disturbances | `src/simulation` | Each effect can be switched on independently and repeated exactly | Planned |
| FR-11 | Calculate performance metrics | `src/evaluation` | Each metric is tested on a signal with a known answer | Planned |
| FR-12 | Compare the controllers under identical conditions | `src/evaluation`, `experiments` | Both controllers receive the same wind, noise, plant and actuator | Planned |
| FR-13 | Provide a Simulink version of the closed loop | `models` | It agrees with the MATLAB simulation within a documented tolerance | Planned |

### Planned performance metrics

- **Speed regulation:** root-mean-square error (RMSE), integrated absolute error, maximum overshoot and settling time.
- **Power regulation:** RMSE from rated power, and fluctuation in turbulent wind.
- **Pitch use:** total blade movement, and average and maximum pitch rate.
- **Limits:** time spent at an actuator limit, and how often a controller asks for more than the actuator can deliver. The simulated actuator enforces its limits, so counting violations of the actual blade angle would always give zero.
- **Cost:** controller execution time per simulation step.

The project must report measured results even where the PID baseline performs better.

## 4. Non-functional requirements

Non-functional requirements describe the qualities the project must have.

| ID | Quality | What it means here | Status |
|---|---|---|---|
| NFR-01 | Modular architecture | Each module has one responsibility and its own folder | Applied to the turbine, actuator and fuzzy modules, others planned |
| NFR-02 | Reproducible experiments | The same configuration and random seed give the same result | Planned, with conventions defined |
| NFR-03 | Configurable parameters | Values are changed in `config`, not inside algorithms | Applied to the turbine, actuator and fuzzy modules, others planned |
| NFR-04 | Testability | Calculations are functions with explicit inputs and outputs | Applied to existing code |
| NFR-05 | Numerical consistency | One unit system, documented time steps, and matching MATLAB and Simulink results | SI units and time step applied, Simulink planned |
| NFR-06 | Clear documentation | Assumptions and decisions are written down with their reasons | In place for this stage |
| NFR-07 | Maintainable MATLAB code | Code follows the [development guidelines](development_guidelines.md) | Applied to existing code |
| NFR-08 | Separation of concerns | Physical modelling, control logic and evaluation do not depend on each other's internals | Defined in the [architecture](../architecture/system_architecture.md), planned in code |

## 5. Out of scope

- Below-rated operation, start-up and shutdown of the turbine.
- Full aeroelastic simulation, meaning bending blades and towers.
- Type-2 fuzzy logic, neural networks and optimisation algorithms.
- Control of a real turbine. This is a simulation study.

OpenFAST integration is an optional extension after the main project is complete.
