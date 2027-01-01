# Pitch actuator model

This document explains the blade pitch actuator: what it does in a real turbine, how the model represents it, and how the controllers will use it.

**Status:** implemented in `src/actuator` and tested alone. There is no controller yet, so nothing regulates the rotor speed.

## 1. Purpose

An *actuator* is the part of a control system that turns a decision into movement. In a wind turbine, hydraulic cylinders or electric motors in the hub turn the blades about their long axis.

A controller can only *ask* for movement. What the turbine feels is what the actuator *delivers*:

```
Controller --requested pitch rate (deg/s)--> Pitch actuator --actual pitch angle (rad)--> Turbine model
```

The two differ for three reasons, and the model contains all three:

| Reason | Effect |
|---|---|
| **Rate limit** | The blades cannot turn faster than 8°/s |
| **Response lag** | The blades need time to speed up and slow down |
| **Angle limits** | The blades cannot turn beyond 0° or 90° |

## 2. Pitch angle and sign convention

The *pitch angle* β describes how far the blades are turned about their long axis. At 0° they are set to capture the most energy in weak wind. Near 90°, called *feather*, their edge faces the wind and they catch almost none.

| Request | Blade movement | Effect near the operating point |
|---|---|---|
| Positive | Towards feather, β increases | Less aerodynamic power and torque |
| Zero | Comes to rest | None |
| Negative | Towards 0°, β decreases | More aerodynamic power and torque |

This is the convention of the [turbine model](turbine_model.md). A test sends actuator movement into the turbine model and confirms both directions.

### Units

Controllers send **deg/s**, because rules such as "turn at 2°/s" are easy to read. The turbine model needs **radians**. `updatePitchActuator` converts the request once, when it arrives, and works in radians from there on. Its output can go directly to the turbine model, so no other code has to convert anything. The turbine model did not need any change.

## 3. Angle limits

$$\beta_{min} \le \beta(t) \le \beta_{max}$$

| Symbol | Meaning | Value |
|---|---|---|
| β | Actual blade pitch angle | |
| β<sub>min</sub> | Smallest angle. The turbine uses it to capture the most energy in weak wind | 0° |
| β<sub>max</sub> | Largest angle, very close to feather | 90° |

**Why they exist:** below 0°, the blades would move towards stall, where the airflow separates and loads rise. Beyond 90° there is nothing to gain, because the blades already catch almost no wind. Real mechanisms also have end stops.

**What happens at a limit:** the blades stop at the limit and their rate becomes zero. While the request keeps pushing, `isAngleLimited` is true and nothing moves. When the request changes direction, the blades start to move back in the next time step.

That last point matters. In a poor design, the unfulfilled requests would add up in the background. The blades would then stay at the limit until the whole surplus had been worked off. This is called *windup*. The model avoids it by keeping only the real blade angle and the real rate.

## 4. Rate limit

$$-\dot\beta_{max} \le \dot\beta(t) \le \dot\beta_{max}$$

| Symbol | Meaning | Value |
|---|---|---|
| β̇ | Actual pitch rate, which is the speed of the blade rotation | |
| β̇<sub>max</sub> | Highest pitch rate in both directions | 8°/s |

**Why it exists:** each blade of this turbine is about 60 m long and weighs almost 18 tonnes. Turning it faster needs more force, a stronger mechanism and more energy, and it increases the loads on the blade.

**The difference between the two limits:** the angle limit says *how far* the blades can turn, and the rate limit says *how fast*. A car has the same two kinds of limits: the end of the road and its top speed.

A request beyond 8°/s is reduced to 8°/s, and `isRateLimited` is true.

## 5. Response lag

$$\tau_\beta \frac{d\dot\beta}{dt} = \dot\beta_{perm} - \dot\beta \qquad \frac{d\beta}{dt} = \dot\beta$$

| Symbol | Meaning | Unit |
|---|---|---|
| β̇<sub>perm</sub> | Permitted rate: the request after the rate limit | rad/s |
| β̇ | Actual pitch rate | rad/s |
| β | Actual pitch angle | rad |
| τ<sub>β</sub> | Time constant, 0.3 s | s |

**In words:** the larger the gap between permitted and actual rate, the faster the actual rate changes. The gap closes quickly at first and slowly at the end. This is called a *first-order lag*. A car behaves in a similar way after you press the accelerator.

**What the time constant means:** after one time constant, the actual rate has made up 63 % of the gap. After three, it has made up 95 %.

**Why it is needed:** a blade is heavy, valves and motors need time to react, and the turbine's pitch system has its own internal control loop. Without a lag, the model would react faster than any real machine, and a controller tuned with it could become unstable on a real one.

### Why the lag acts on the rate

Actuators are often described by an *angle* command that the blades follow with a lag. The controllers of this project produce a *rate*, so there were two ways to build the model:

| | Option A, used here | Option B |
|---|---|---|
| Steps | Limit the rate, apply the lag to the rate, integrate to an angle | Integrate the rate to an angle command, then follow it with a lag |
| Memory | Actual angle and actual rate | Actual angle and commanded angle |
| At an angle limit | Nothing can build up | The commanded angle runs away and needs extra protection |

Between the angle limits, both options give the same movement when they start at rest. Option A is simpler at the limits. **The lag must be applied only once.** Adding a second lag for the angle would make the actuator slower than intended.

### Order of the steps

1. Limit the request to ±8°/s.
2. Apply the lag.
3. Integrate the rate to get the angle.
4. Limit the angle, and set the rate to zero if a limit stopped the blades.

The rate limit comes before the lag. The actual rate then always lies between its previous value and a permitted value, so it can never exceed the limit.

## 6. Calculation in time steps

The model moves in time steps of Δt = 0.0125 s. The request is held constant during each step, as a digital controller would do.

The simplest method is an *Euler step*, β<sub>k+1</sub> = β<sub>k</sub> + β̇<sub>k</sub> Δt. It assumes that the rate stays constant during the step, which is only approximately true. Because the request *is* constant during the step, the equations have an exact solution, and the model uses it:

$$\dot\beta_{k+1} = \dot\beta_{perm} + (\dot\beta_k - \dot\beta_{perm})\, e^{-\Delta t/\tau_\beta}$$

$$\beta_{k+1} = \beta_k + \dot\beta_{perm}\,\Delta t + (\dot\beta_k - \dot\beta_{perm})\,\tau_\beta\,(1 - e^{-\Delta t/\tau_\beta})$$

The angle limits are applied afterwards. This costs no more than an Euler step, cannot become unstable, and gives the same result for any time step as long as the blades stay between the angle limits.

`ode45`, which the turbine model uses, is not needed here. The closed-loop simulation advances the actuator and the controller together, step by step.

## 7. Functions

| Function | Purpose |
|---|---|
| `actuatorConfig` | All values in degrees, with their sources |
| `getPitchActuatorParameters` | Checks the values and converts them to SI units |
| `createPitchActuatorState` | Actuator at rest at a given angle |
| `updatePitchActuator` | Moves the blades for one time step |
| `simulatePitchActuator` | Runs the actuator alone for a sequence of requests |

**State:** `pitchAngle` (rad) and `pitchRate` (rad/s). This is everything the actuator remembers.

**Status:** `isRateLimited` and `isAngleLimited` describe the latest step.

```matlab
actuator = getPitchActuatorParameters();
state = createPitchActuatorState(actuator, deg2rad(10));
[state, status] = updatePitchActuator(actuator, state, 3);   % request 3 deg/s for one step
```

NaN, Inf, a time step of zero or less, and unusable configuration values cause an error.

## 8. Parameters

| Parameter | Value | Unit | Label | Source |
|---|---|---|---|---|
| Minimum pitch angle | 0 | ° | **Verified** | NREL report, Table 7-2, p. 27 |
| Maximum pitch angle | 90 | ° | **Verified** | NREL report, Table 7-2, p. 27 |
| Maximum pitch rate | 8 | °/s | **Verified** | NREL report, Table 7-2, p. 27 |
| Time constant | 0.3 | s | **Assumed** | See below |
| Time step | 0.0125 | s | Setting | NREL's FAST model, p. 29 |
| Initial pitch angle | 0 | ° | Setting | Angle used up to rated wind speed, p. 26 |

*Verified* means that the value was checked against the report. The report itself calls its rate limit "speculated" (p. 26), because 5-MW turbines were still rare. ROSCO uses 10°/s for the same turbine.

The angle limits are stored in `turbineConfig` only, and `actuatorConfig` reads them from there. The report gives one rate limit for both directions, so the model has no separate negative limit.

### Where the time constant comes from

**The NREL report has no realistic value.** Its main model has no actuator dynamics, and its second model uses a 30 Hz actuator that was made very fast on purpose (p. 26). These sources were used instead:

| Source | Turbine | Published values | Equivalent time constant |
|---|---|---|---|
| Bindner, Risø-R-920, 1999, p. 18 | Vestas WD34, 400 kW, **measured** | First order, 0.3 s | 0.30 s |
| Hansen et al., Risø-R-1500, 2005, p. 45 | Tjæreborg, 2 MW, **fitted to the real servo** | Second order, 0.8 Hz, damping 0.8 | 0.32 s |
| Hansen et al., Risø-R-1500, 2005, p. 33 | 2 MW design study | First order, 0.2 s | 0.20 s |
| Mahdizadeh et al., arXiv:1906.07550, 2019, Table 1 | NREL 5-MW | Second order, 2π rad/s, damping 0.70 | 0.22 s |
| ROSCO input file for the NREL 5-MW turbine | NREL 5-MW, switched off by default | First order, 3.14 rad/s | 0.32 s |

For the second-order models, the equivalent time constant is 2ζ/ω<sub>n</sub>, the delay with which they follow a steadily moving command. ROSCO also offers a second-order version, which gives 0.45 s.

The value of 0.3 s was chosen because both real turbines support it. It is still an assumption for this turbine, so controller results must later be repeated with other values between 0.2 and 0.45 s.

Links: [Risø-R-920](https://www.osti.gov/etdeweb/servlets/purl/687897), [Risø-R-1500](https://backend.orbit.dtu.dk/ws/files/7710881/ris_r_1500.pdf), [arXiv:1906.07550](https://arxiv.org/abs/1906.07550), [ROSCO file](https://github.com/NatLabRockies/ROSCO/blob/9d6c0a763abe7a9f9d8100f85fe9e5517de143ae/Examples/Test_Cases/NREL-5MW/DISCON.IN). The NREL report is linked in [turbine parameters](turbine_parameters.md).

## 9. Experiments

These results come from MATLAB R2026b. To repeat them:

```matlab
run("experiments/actuator_verification/runAllActuatorExperiments.m")
```

| Experiment | Request | Result |
|---|---|---|
| A: positive request | +3°/s for 4 s, from 20° | Moves to 31.10°, and the rate settles at +3°/s |
| B: negative request | -3°/s for 4 s, from 20° | Moves to 8.90°, an exact mirror image of A |
| C: rate limit | +15 and -15°/s for 4 s | Never faster than 8°/s. Moves 29.6° instead of 60° |
| D: angle limits | ±5°/s towards each limit, from 10° away | Stops exactly at 90° and 0° after 2.30 s. Moves back as soon as the request is reversed at 5 s |
| E: changing requests | 0, +4, 0, -6, 0, +12, 0°/s | Follows smoothly. The rate never changes by more than 0.33°/s in one time step |
| F: time constant | Step to 5°/s with 0.1, 0.3 and 0.5 s | See below |

| Time constant | 63 % of the rate after | 95 % after | Angle behind an ideal actuator |
|---|---|---|---|
| 0.1 s | 0.10 s | 0.30 s | 0.50° |
| 0.3 s | 0.30 s | 0.90 s | 1.50° |
| 0.5 s | 0.50 s | 1.50 s | 2.49° |

**What F shows:** the lag does not reduce the final rate. It leaves the blades behind by *rate × time constant*, and they stay behind for as long as they move. For the same reason, they *coast* by this amount after a request for zero, as experiment E shows: after 4°/s, the blades continue for another 1.2°.

The automated tests are in `tests/unit/PitchActuatorParametersTest.m`, `tests/unit/PitchActuatorTest.m` and `tests/integration/ActuatorTurbineInterfaceTest.m`.

## 10. Why this matters for the controllers

**The actuator limits what any controller can achieve.** The steady pitch angle is 3.60° at 12 m/s and 17.35° at 20 m/s. Moving between them takes at least 13.75 / 8 + 0.3 = 2.0 s. During a sudden gust, the rotor speeds up in the meantime, however good the controller is.

**It affects each quality measure:**

- *Overshoot* grows, because the correction arrives late.
- *Settling time* grows, and the speed can oscillate if a controller reacts strongly to old information.
- *Pitch use* depends on it, because small and quick requests are smoothed by the lag.

**How large is the lag?** NREL's pitch controller is designed for changes at about 0.6 rad/s. A lag of 0.3 s delays such changes by about 10° of a full 360° cycle. That is noticeable but manageable. A controller designed to react several times faster would lose much more.

**It keeps the comparison fair.** The fuzzy and PID controllers use the same actuator. A controller that requests 30°/s gains nothing over one that requests 8°/s. `isAngleLimited` shows how often the blades stop at 0° or 90°. `isRateLimited` stays false for both controllers, because neither requests more than 8°/s: the scaled fuzzy output ends there, and the PID controller limits itself so that its integral can stop in time. Its recorded signal `isOutputLimited` shows how often that happens.

### Connecting a controller

Both controllers must return a **pitch rate in deg/s**.

- The *fuzzy controller* produces a rate directly from its rules.
- A *PID controller* usually produces an angle. In this project it produces a rate as well. This shifts the role of its three parts, as the [PID controller](../controller_design/pid_controller.md) document explains.

In both cases, the actuator does the integration and stops at the limits. The controller does not need its own copy of the pitch angle, which removes the most common cause of windup.

```matlab
% The main idea of one step in the closed loop
[controllerState, requestedPitchRateDeg] = controller.update( ...
    controllerState, rotorSpeed, referenceRotorSpeed, time);
[state, status] = updatePitchActuator(actuator, state, requestedPitchRateDeg);
```

The [closed-loop architecture](../architecture/closed_loop_architecture.md) explains the complete step.

## 11. Assumptions and limitations

- **One angle for all blades.** NREL's controller also turns them together. Faults of a single blade cannot be studied.
- **The time constant is assumed** and does not change with load, temperature or wear.
- **First order only.** Real actuators can overshoot slightly or show a short dead time before they move.
- **No forces.** Wind loads on the blades, friction and play in the gears are not modelled. The model cannot show whether the motor is strong enough.
- **Sudden stop at an angle limit.** A real actuator slows down before the end of its range.
- **The two models have different ranges.** The actuator can reach 90°, but the power coefficient table ends at 30°. Beyond that, the turbine model stops with an error. An artificial actuator limit of 30° was rejected, because it would hide a controller that reacts far too strongly. The steady pitch angle at 25 m/s is 23°, so sensible controllers should stay within the table.
- **No filters.** The speed measurement will be filtered once for both controllers (P-04 in the [assumptions](assumptions.md)). A second filter in the actuator would only add delay.
- **Time steps longer than the time constant** can miss a short contact with an angle limit within one step. The angle still never exceeds the limit at the end of a step.

## 12. How the model maps to Simulink

`models/buildClosedLoopModel.m` contains this version of the actuator:

| MATLAB step | Simulink |
|---|---|
| Convert the request to rad/s | Gain block |
| Rate limit | **Saturation** block with ±8°/s in rad/s |
| Lag and integration | Sum block and Gain block of 1/τ<sub>β</sub>, followed by an **Integrator, Second-Order Limited** block |
| Angle limits | Limits on `x` in the same Integrator block, with *Reinitialize dx/dt when x reaches saturation* switched on |

The Integrator, Second-Order Limited block holds both the angle and the rate. The Sum block subtracts the actual rate from the permitted rate.

Two common blocks need care:

- A **Rate Limiter** block limits how quickly its input *changes*. It fits an angle signal. Here the signal is already a rate, so this block would limit the *acceleration*, which is a different model. A Saturation block is the right choice.
- A **Transfer Fcn** block with 1/(τ<sub>β</sub>s + 1), followed by a limited **Integrator**, gives the same result between the limits. At an angle limit, however, the rate would not return to zero, so the blades would leave the limit late.

`SimulinkAgreementTest` compares the pitch angle with the MATLAB results in the closed loop. The blades do not reach an angle limit in these scenarios, so the behaviour at the limits has not been compared yet.
