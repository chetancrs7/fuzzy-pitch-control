# System architecture

This document describes the intended design of the complete project. **The closed loop exists today with both controllers, turbulent wind and an inexact speed sensor. A search can tune either controller, and a comparison rates both under identical conditions.** The [closed-loop architecture](closed_loop_architecture.md) explains the existing loop in detail. The [turbine model](../engineering/turbine_model.md), the [pitch actuator](../engineering/pitch_actuator_model.md) and the [fuzzy controller](../controller_design/fuzzy_controller_integration.md) have their own documents.

## 1. The feedback loop

```
Wind Input
    |
    v
Turbine Aerodynamic Model <-----------+
    |  aerodynamic torque             |
    v                                 |
Rotor Dynamics                        |
    |  rotor speed                    |
    v                                 |
Rotor Speed Measurement               |
    |  measured speed                 |
    v                                 |
Error Calculation                     |
    |  speed error and its trend      |
    v                                 |
Fuzzy Controller / PID Controller     |
    |  pitch command                  |
    v                                 |
Pitch Actuator                        |
    |                                 |
    v                                 |
Blade Pitch Angle --------------------+
```

The loop is what makes this a control problem. A controller output is not an answer to be checked on its own: it moves the blades, which changes the torque, which changes the rotor speed that the controller sees next. A controller that looks sensible in isolation can still make the loop oscillate.

## 2. Component responsibilities

| Component | Responsibility | Location |
|---|---|---|
| Experiment description (exists) | Collects wind, start values, time step and the settings of every part in one structure that can be stored and repeated | `src/simulation` |
| Wind input (exists) | Supplies wind speed over time, with optional turbulence. The controller cannot influence it, so it is called a *disturbance* | `src/simulation` |
| Turbine aerodynamic model (exists) | Converts wind speed, rotor speed and pitch angle into aerodynamic power and torque | `src/turbine` |
| Rotor dynamics (exists) | Calculates how rotor speed changes when aerodynamic and generator torque are not balanced. Also provides electrical power | `src/turbine` |
| Rotor speed measurement (exists, without delay) | Turns the true speed into what a sensor would report, with optional noise, bias and filter | `src/simulation` |
| Error calculation (exists) | Calculates measured speed minus rated speed, and how quickly that error is changing | `src/controllers` |
| Fuzzy controller (exists) | Turns the error and its trend into a pitch-rate command using readable rules | `src/fis`, `src/controllers` |
| PID controller (exists) | Conventional baseline that solves the same task | `src/controllers` |
| Pitch actuator (exists) | Moves the blades towards the command within angle and rate limits, with a lag | `src/actuator` |
| Evaluation (exists) | Plots recorded signals, and calculates metrics, statistics and a score from them. It is outside the loop and never affects it | `src/evaluation` |
| Comparison (exists) | Gives several controllers the same wind and the same sensor errors, checks that the conditions were identical, and collects the metrics of every run. It calculates no metric itself | `src/comparison` |
| Parameter search (exists) | Proposes parameters for one controller, runs the existing simulation and keeps the best ones. It knows no details of the controllers and never changes their original configuration | `src/optimisation` |

The sign convention is that a **positive error means the rotor is too fast**. A larger pitch angle captures less energy, so a positive error should normally lead to a positive pitch rate.

### One interface for both controllers

Both controllers receive the same measurements and send the same kind of command to the same actuator. `simulateClosedLoop` accepts any controller with the fields `name`, `initialState` and `update`, so it can swap one for the other without any other change, which is what makes the comparison fair.

Both controllers send a requested pitch *rate* in deg/s. The pitch actuator limits it, applies the response lag and integrates it into the actual pitch *angle*. `createController` chooses the controller by its type. Because the actuator keeps the angle and stops at the limits, no controller has to store an angle command that could run away. See P-01 in the [assumptions](../engineering/assumptions.md).

## 3. Module dependencies

```
config ------> supplies parameters to every module

experiments -> simulation -> turbine, actuator, controllers -> fis
experiments -> evaluation
experiments -> optimisation -> simulation, fis, evaluation
experiments -> comparison -> simulation, controllers, evaluation

experiments/turbine_verification -> turbine
experiments/actuator_verification -> actuator
experiments/fuzzy_system_design -> fis, turbine
experiments/fuzzy_rule_base -> fis, turbine
experiments/fuzzy_closed_loop -> simulation, controllers, evaluation, models
experiments/pid_controller -> simulation, controllers, turbine, evaluation
experiments/closed_loop_validation -> simulation, turbine, actuator, evaluation
experiments/controller_optimisation -> optimisation, controllers, simulation, evaluation
experiments/controller_comparison -> comparison, simulation, evaluation
models -> turbine, actuator, fis, simulation
```

- The turbine and actuator do not know which controller is running.
- Controllers see only measurements, never the turbine's internal state.
- Evaluation sees only recorded signals, so both controllers are described by the same code. There are two exceptions: `checkPhysicalConsistency` and `calculatePerformanceMetrics` also need the rated values and limits of turbine and actuator, and `calculateLoopDamping` is a design tool for the PID gains that uses the turbine model instead of a simulation.
- `src/utilities` holds small helpers that any module may use. It depends on none of them.

## 4. How MATLAB and Simulink will coexist

| | MATLAB code | Simulink model |
|---|---|---|
| Purpose | Reference implementation, tests and batch experiments | Visual system model and block-level inspection |
| Location | `src` | `models` |
| Parameters | Functions in `config` | The same functions in `config` |
| Fuzzy controller | FIS object created in `src/fis` | The same FIS object |
| Equations | Implemented here | Standard blocks |

The main risk of having two versions is that they slowly drift apart. Three rules prevent that:

1. **Shared parameters.** Models load values from `config` and never contain typed-in numbers.
2. **Models as code.** `models/buildClosedLoopModel.m` creates the model, so every change is visible in Git.
3. **An agreement test.** `tests/integration/SimulinkAgreementTest.m` runs the same scenarios in both and fails when the results differ by more than a documented tolerance.

The first plan was to call the MATLAB functions from Simulink. Standard blocks were chosen instead, because they make the model an independent check: a mistake in the MATLAB code is not repeated automatically.

The model needs a release with Simulink and Fuzzy Logic Toolbox. It has been tested in R2026b.

## 5. Key decisions

### Initialise through `startup.m`

- **What it does:** finds the project folder from its own location, adds the source folders to the path and checks for missing products.
- **Why it is necessary:** MATLAB can call a function only when its folder is on the path. It has no import statement like Python or Java.
- **Later use:** every experiment and test starts from the same initialised session. A new module needs only one new line in `projectConfig.m`.
- **Alternative:** hardcoded paths would break on any other computer. Calling `savepath` would permanently change MATLAB for unrelated projects.

### Use functions instead of scripts for `startup.m` and `main.m`

- **What it does:** keeps their variables in a private workspace, and lets `startup` return information.
- **Why it is necessary:** a script writes its variables into the user's workspace and may overwrite existing ones.
- **Later use:** tests can call `startup` and check what it returns.
- **Alternative:** scripts would work, but leftover variables can hide bugs by making broken code appear to run.

### Keep configuration separate from code

- **What it does:** `config` holds values, and `src` holds behaviour.
- **Why it is necessary:** a parameter used in several places must have a single source.
- **Later use:** sensitivity experiments can change one value and pass it through the whole simulation. `createExperiment` already accepts changed copies of every configuration.
- **Alternative:** with numbers scattered through the code, the two controllers could end up running with different turbine parameters, which would invalidate the comparison.

### Check products by installation, not by licence

- **What it does:** a product counts as available only when it is installed, its key function is found and a licence is listed.
- **Why it is necessary:** MATLAB's licence test can return true for a toolbox that is not installed. This happened during development.
- **Later use:** a missing toolbox is reported at startup, not halfway through an experiment.
- **Alternative:** relying on the licence test alone would report missing toolboxes as available.

### Keep experiments and tests off the path

- **What it does:** `startup` adds only `config`, `models` and the modules in `src`.
- **Why it is necessary:** MATLAB functions on the path share one global namespace, and the first match wins. Experiments are likely to reuse file names such as `runExperiment.m`.
- **Later use:** experiments are run by their file path, so there is no doubt about which one is running.
- **Alternative:** adding everything could silently run the wrong experiment.

### Use plain folders instead of MATLAB namespaces

- **What it does:** modules are ordinary folders such as `src/turbine`, not namespace folders such as `+turbine`.
- **Why it was chosen:** it follows the project specification and keeps function calls short.
- **Cost:** function names must be unique across the project and must not hide MATLAB functions. A unit test checks for conflicts with MathWorks functions.
- **Alternative:** namespaces remove that risk, but every call becomes longer. They are worth reconsidering only if name conflicts become a real problem.
