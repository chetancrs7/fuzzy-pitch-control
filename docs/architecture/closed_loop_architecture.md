# Closed-loop architecture

This document explains how turbine, controller and actuator work together: what they exchange, in which order they calculate, and how the simulation moves through time.

## 1. The complete system

```
                 wind speed
                     |
                     v
          +---------------------+   rotor speed    +---------------------+
   +----> |    Wind turbine     | ---------------> |     Controller      |
   |      |  aerodynamics and   |                  |  error and trend,   |
   |      |  rotor dynamics     |                  |  fuzzy or PID       |
   |      +---------------------+                  +---------------------+
   |                                                          |
   | actual pitch angle                    pitch-rate command |
   |                                                          v
   |      +-------------------------------------------------------+
   +----- |  Pitch actuator: rate limit, lag, angle limits         |
          +-------------------------------------------------------+
```

**Why this is called a closed loop:** the output of the controller changes the turbine, and the turbine changes the next input of the controller. In software terms, it is an endless cycle in which each part consumes the result of the previous one. No part can be judged alone. A sensible reaction that arrives too late can make things worse.

**Negative feedback:** too much speed leads to more pitch, which leads to less torque, which leads to less speed. The loop counteracts its own error. One wrong sign anywhere would turn it into the opposite, and the rotor would run away.

## 2. The components

| Component | Remembers (state) | Receives | Returns | Code |
|---|---|---|---|---|
| Wind turbine | Rotor speed | Wind speed, actual pitch angle | Rotor speed, torque, power | `src/turbine` |
| Fuzzy controller | Previous error and time | Rotor speed, reference, time | Pitch-rate command (°/s) | `src/controllers`, `src/fis` |
| PID controller | The same, plus integral and filtered trend | Rotor speed, reference, time | Pitch-rate command (°/s) | `src/controllers` |
| Pitch actuator | Pitch angle and pitch rate | Pitch-rate command (°/s) | Actual pitch angle (rad) | `src/actuator` |
| Simulation engine | Nothing between runs | All of the above, wind, start values | Recorded signals | `src/simulation` |

- **Turbine:** converts wind, speed and pitch into torque. The difference to the generator torque speeds the rotor up or slows it down. See [turbine model](../engineering/turbine_model.md).
- **Controller:** exactly one of the two runs in a simulation. See [fuzzy controller integration](../controller_design/fuzzy_controller_integration.md) and [PID controller](../controller_design/pid_controller.md).
- **Actuator:** turns a request into a real movement, with limits of 8°/s and 0 to 90° and a lag of 0.3 s. See [pitch actuator model](../engineering/pitch_actuator_model.md).

### Choosing the controller

`createController` builds the controller, and the engine receives the result:

```
controllerType ----> createController ----> createFuzzyController or createPidController
"fuzzy" or "pid"                                              |
                                                              v
                   simulateExperiment ----> simulateClosedLoop(..., controller, ...)
```

```matlab
results = simulateExperiment(createExperiment("wind_step"));          % as configured
results = simulateExperiment(createExperiment("wind_step", "pid"));   % chosen here
```

[Closed-loop simulation](../engineering/closed_loop_simulation.md) explains how an experiment is described and stored.

The default is `"fuzzy"`. To change it for every simulation that does not name a controller, set `controllerType` in `config/simulationConfig.m`. Upper and lower case make no difference.

**The engine does not know which controller is running.** It only needs three things: `name`, `initialState` and `update`. In object-oriented terms, this is an *interface*, and `createController` is a *factory*. This has three benefits:

- Both controllers receive the same rotor speed, reference and time at the same moment, and both send their command to the same actuator.
- There is only one simulation engine. Its calculation did not change for the PID controller.
- The engine can be tested with a trivial controller, such as "always 2°/s", for which the right answer is known.

**The results have the same format.** Every signal outside the controller has the same name for both. `results.controller` contains what is specific to the type, such as the normalised inputs of the fuzzy system or the three contributions of the PID controller.

## 3. One step of the simulation

`simulateClosedLoop` divides time into steps of Δt = 0.0125 s. For the step from t<sub>k</sub> to t<sub>k+1</sub>:

1. **Measure.** The controller reads the rotor speed at t<sub>k</sub>.
2. **Decide.** It calculates the command at t<sub>k</sub>.
3. **Record.** Every signal of t<sub>k</sub> is stored.
4. **Move the blades.** The actuator follows the command, which stays constant until t<sub>k+1</sub>.
5. **Turn the rotor.** The turbine is integrated from t<sub>k</sub> to t<sub>k+1</sub>, *with the blades moving at the same time*.
6. **Repeat** with the new rotor speed and pitch angle.

### Where a hidden delay could creep in

The order matters. Two mistakes are easy to make and hard to see:

- *Using the speed of the previous step for the decision* delays every reaction by one step.
- *Moving the rotor with the pitch angle from the start of the step* ignores the movement during the step.

Neither happens here. The controller uses the speed of the same moment, and the rotor calculation uses the pitch angle in the middle of the step. Tests check both. One delay is intentional: a command is held until the next update, as in any digital controller.

## 4. Numerical integration

*Integration* means calculating the next rotor speed from the current acceleration. Three parts need three answers:

| Part | Method | Reason |
|---|---|---|
| Controller | Evaluated once per step | It is a digital device that works at fixed moments |
| Actuator | Exact formula | The command is constant during a step, so the equation has an exact solution |
| Rotor | Midpoint method | Accurate, simple and never looks beyond the step |

### Midpoint method

1. Use the acceleration at the start to estimate the rotor speed in the *middle* of the step.
2. Calculate the acceleration there, with the wind and pitch angle of the middle.
3. Use this acceleration for the whole step.

The middle represents a step better than its start, much like the average speed of a car during a minute is closer to its speed after 30 seconds than at the beginning.

### Why this method

| Method | Largest error of the rotor speed after a wind step from 14 to 16 m/s |
|---|---|
| Euler (acceleration at the start) | 0.0066 rpm |
| Fourth-order Runge-Kutta (RK4) | 0.0015 rpm |
| **Midpoint** | **0.000006 rpm** |

*(Measured with a prototype against a precise solution with `ode45`. `runTimeStepCheck.m` repeats the comparison for the midpoint method and finds 0.0000035 rpm for its scenario.)*

The midpoint method needs a wind that changes smoothly within a step. When the wind jumps between two updates, the engine therefore divides the step at this moment. [Closed-loop simulation](../engineering/closed_loop_simulation.md) shows the accuracy for different time steps.

RK4 is normally the more accurate method. Here it reads the wind at the *end* of each step, so it sees a sudden gust one step too early. The midpoint method does not have this problem.

### Why not `ode45` for everything?

`simulateTurbine` uses `ode45`, which chooses its own steps. That is ideal for a continuous system. A digital controller, however, changes its command abruptly 80 times per second. The solver would have to stop and restart at each change. It would also try steps and discard them, which would confuse a controller that remembers its last call. A fixed step gives a clear order: one step, one decision.

The two simulations check each other. When `simulateTurbine` receives the recorded pitch angles, it arrives at the same rotor speed within 0.002 rpm, with a different method.

## 5. What happens at the edge of the model

The aerodynamic table covers pitch angles up to 30° and tip-speed ratios from 2 to 14.5. The actuator can reach 90°. The two ranges do not match, and the engine handles this openly: it stops, keeps all valid results, sets `isComplete` to false and gives the reason in `stopReason`. It never invents aerodynamic values, and it does not limit the blades to 30°, because that would hide a controller that reacts far too strongly.

## 6. Simulink version

Simulink and Fuzzy Logic Toolbox are available in MATLAB R2026b, so a basic version of the loop exists. `models/buildClosedLoopModel.m` creates it from code:

```matlab
startup
modelName = buildClosedLoopModel(simulationConfig().scenarios(2));   % wind step
open_system(modelName)
output = sim(modelName);
close_system(modelName, 0)                                           % without saving
```

![Simulink model](figures/closed_loop_simulink_model.png)

**Why from code and not as a saved file:** a Simulink file is a compressed archive, so Git cannot show what changed in it. The code can be reviewed, and the model always uses the current values from `config`.

### Subsystems

| Subsystem | Inputs | Outputs | Main blocks |
|---|---|---|---|
| Wind | None | Wind speed (m/s) | From Workspace |
| Turbine | Wind speed (m/s), pitch angle (rad) | Rotor speed (rad/s) | 2-D Lookup Table with Akima spline, Integrator |
| Fuzzy controller | Rotor speed (rad/s) | Pitch-rate command (°/s) | Zero-Order Hold, Discrete Derivative, Saturation, **Fuzzy Logic Controller** |
| Pitch actuator | Pitch-rate command (°/s) | Pitch angle (rad), pitch rate (rad/s) | Saturation, Integrator Second-Order Limited |

The **Fuzzy Logic Controller** block receives the same FIS object that `createPitchFIS` builds. It has one input port, so a Mux block joins the error and the trend in the order in which the FIS defines them.

### Agreement with MATLAB

| Scenario | Rotor speed | Pitch angle | Command |
|---|---|---|---|
| Steady state | 6.3·10⁻⁶ rpm | 2.4·10⁻⁵ ° | 1.8·10⁻⁴ °/s |
| Wind step | 5.6·10⁻⁶ rpm | 2.3·10⁻⁵ ° | 8.9·10⁻⁵ °/s |
| Ramp up | 1.7·10⁻⁶ rpm | 8.3·10⁻⁶ ° | 3.6·10⁻⁵ °/s |
| Ramp down | 7.2·10⁻⁷ rpm | 3.4·10⁻⁶ ° | 1.7·10⁻⁵ °/s |
| Multiple wind changes | 6.6·10⁻⁶ rpm | 2.5·10⁻⁵ ° | 9.7·10⁻⁵ °/s |

*(Largest difference at any controller update, from `runSimulinkComparison.m`)*

This is more than a comfort feature. The model uses standard blocks, another solver and the fuzzy block of MathWorks. An error in the order of calculations, a sign or a unit would have to occur in both versions in the same way to stay hidden.

### Which MATLAB functions need adaptation

| MATLAB | In Simulink |
|---|---|
| `evaluatePowerCoefficient` | Replaced by a lookup table. The interpolant object cannot be used in a block, but its table can |
| `updateFuzzyController` | Split into blocks. The state becomes the memory of the Discrete Derivative block |
| First step with a trend of zero | The Discrete Derivative block needs a matching initial condition |
| `updatePitchActuator` | Replaced by a limited second-order integrator |
| Early stop with `stopReason` | The lookup table stops the simulation with an error instead |

### What is still missing

The model is a basic version. It has fixed scenarios and only the fuzzy controller, and it returns only four signals. It rejects scenarios with turbulence or sensor errors. The MATLAB code remains the reference.
