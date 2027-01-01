# PID controller

This document explains the PID pitch controller: what each part does, how it is protected against windup, and how it is configured.

> **The PID controller is the conventional baseline of this project.** It regulates the simulated turbine from 12 to 25 m/s. Its gains are tuned but not proven to be optimal, and nothing here compares it with the fuzzy controller. The [evaluation report](../../reports/experiment_reports/performance_evaluation.md) does that.

[PID tuning](pid_tuning.md) explains where the gains come from and shows the results.

## 1. The idea

PID stands for three simple questions about the speed error:

| Part | Question | Looks at |
|---|---|---|
| **P**roportional | How large is the error *now*? | The present |
| **I**ntegral | How much error has *added up*? | The past |
| **D**erivative | Where is the error *going*? | The near future |

Each part gives an answer in degrees per second, and the controller adds them:

`command = Kp · e + Ki · ∫e dt + Kd · de/dt`

The three gains decide how much each answer counts. Unlike the fuzzy controller, a PID controller has no rules. It always reacts in proportion, so twice the error gives twice the command.

## 2. Sign convention

`e = actual rotor speed − reference rotor speed`

| Situation | Error | Command | Blades | Effect |
|---|---|---|---|---|
| Too fast | Positive | Positive | Turn towards feather | Less torque, the rotor slows down |
| Too slow | Negative | Negative | Turn into the wind | More torque, the rotor speeds up |

Textbooks often define the error the other way round, as reference minus actual. With that definition, all gains would have to be negative here. In this project, **all gains are positive**, and `validatePidConfiguration` rejects negative ones. A wrong sign would make a fast rotor even faster.

## 3. A peculiarity: this PID commands a speed, not a position

Most textbooks describe a controller that commands a position, in this case the pitch *angle*. Both controllers of this project command a pitch *rate* instead, and the actuator adds up the movement. This adding up is an integration, and it shifts the role of each part by one place:

| Part | Effect on the pitch rate | Effect on the pitch angle |
|---|---|---|
| D | Follows the trend of the error | Acts like the **P** part of a textbook PID |
| P | Follows the error | Acts like the **I** part of a textbook PID |
| I | Follows the sum of the error | A second integration, which a textbook PID does not have |

Three things follow from this, and they differ from what you may read elsewhere:

- **D is not optional here.** It provides most of the damping. Without it, the rotor swings for a long time.
- **P alone already finds the right pitch angle** in constant wind.
- **I has a smaller job** than usual, and it must be used with care.

NREL's own controller for this turbine is a PI controller for the pitch angle. In the form used here, this corresponds to D and P without the I part.

## 4. The proportional part

`P = Kp · e`

With Kp = 34, a rotor that is 1 % too fast (0.0127 rad/s) gives a command of 0.43°/s.

**Too low or too high?** An experiment with the proportional part alone, after a wind step from 17.5 to 18.5 m/s:

| Kp | Highest speed | Lowest speed | Within 1 % | Blade travel | Behaviour |
|---|---|---|---|---|---|
| 2 | +5.63 % | −0.58 % | 15.4 s | 1.7° | **Too low:** sluggish, the rotor becomes much too fast |
| 20 | +2.92 % | −2.09 % | 17.7 s | 8.2° | Faster, but it overshoots and swings |
| 100 | +20.07 % | −17.39 % | Never | 511° | **Too high:** each swing is larger than the one before |

Why does a strong reaction cause swings? The blades keep closing as long as the rotor is too fast. When the speed is finally right, they have closed too far, so the rotor becomes too slow, and the same happens in the other direction.

**Does P alone leave a lasting error?** The usual answer is yes: a controller that commands a position needs an error to hold that position. Here, the answer depends on the wind:

- **Constant wind: no.** The blades stop only when the command is zero, and the command is zero only when the error is zero.
- **Steadily rising wind: yes.** The blades must keep turning, which needs a command, which needs an error. The next section shows the size.

## 5. The integral part

`I(k) = I(k−1) + Ki · e(k) · Δt`

The integral adds up the error over time. A small error that lasts becomes a large contribution in the end.

**Its job in this project** is the steadily changing wind. Once the integral has grown to the required pitch rate, the error can disappear:

![Contributions during a wind ramp](figures/closed_loop_wind_ramp_pid_contributions.png)

*Between 10 and 50 s the wind rises. At first the proportional part moves the blades. The integral takes over step by step, and the error disappears.*

| Ki | Average error while the wind rises from 14 to 18 m/s | Lowest damping, 12 to 25 m/s |
|---|---|---|
| 0 | +0.040 rpm | 0.44 |
| 0.9 | +0.017 rpm | 0.43 |
| **1.8** | **+0.006 rpm** | **0.41** |
| 3.6 | −0.002 rpm | 0.34 |
| 7.2 | −0.002 rpm | 0.17 |

**Its price is an unavoidable overshoot.** After a wind change, the integral must return to zero, because the blades have to rest. Its sum only becomes zero again when a phase with a positive error is balanced by a phase with a negative one. So after being too fast, the rotor must be slightly too slow for a while. With these gains, this last part fades with a time constant of about 16 s.

### Numerical method

The formula is the simplest one: error times time step, added at every update. The time step is measured from the time of the last update. In the first update, no time has passed, so the integral keeps its starting value.

The state stores the integral *after* multiplication with Ki, in °/s. Its size can then be compared directly with the other parts and the limits.

## 6. The derivative part

`D = Kd · de/dt`, with `de/dt = (e(k) − e(k−1)) / Δt`

**Why it is useful:** after a gust, the rotor accelerates at once, but the error needs time to grow. The derivative sees the acceleration and reacts first. In this figure it reaches 3°/s within 0.3 s, when the proportional part is still at 0.5°/s. As soon as the rotor begins to slow down, the derivative changes its sign and slows the blades down, long *before* the speed is back at its reference. This is what prevents the swings.

![Contributions after a wind step](figures/closed_loop_wind_step_pid_contributions.png)

**Why it is sensitive to noise:** the difference of two measurements is divided by 0.0125 s, which is the same as multiplying it by 80. One measurement that is wrong by only 0.01 rpm gives a command of 5.6°/s.

### The filter

The filter mixes each new value with the previous result:

`filtered = previous filtered + share · (new − previous filtered)`, with `share = 1 − exp(−Δt / filter time)`

This is *exponential smoothing*. The same formula is used by NREL for the measured generator speed (pp. 17–18 of the report). With a filter time of 0.1 s, each new value counts only 12 %. An error in a single measurement hardly matters, while a real trend still gets through:

![Derivative filter](figures/pid_derivative_filter.png)

**A filter always costs time.** It cannot know whether a change is real until it has lasted for a while. This delay reduces the damping in strong wind:

| Filter time | Command after one wrong measurement | Real change is seen after | Damping at 25 m/s | Blade travel, 24 to 25 m/s |
|---|---|---|---|---|
| 0 (off) | 5.61°/s | 0.01 s | 0.60 | 1.32° |
| 0.05 s | 1.24°/s | 0.13 s | 0.53 | 1.44° |
| **0.1 s** | **0.66°/s** | **0.24 s** | **0.45** | **1.62°** |
| 0.2 s | 0.34°/s | 0.46 s | 0.33 | 2.09° |
| 0.3 s | 0.23°/s | 0.70 s | 0.25 | 2.61° |

*(A single measurement is wrong by 0.01 rpm. A real change counts as seen when 90 % of it reach the output.)*

0.1 s removes 88 % of the disturbance and keeps the damping above 0.4. It is not enough for a very noisy sensor: the command then jumps between its limits. See [sensor modelling](../engineering/sensor_measurement_modelling.md).

### First step

In the first update there is no earlier error, so the derivative is zero. This also avoids a division by zero. A time that does not increase is an error with a clear message.

## 7. Output limit

The actuator turns the blades by at most 8°/s. The controller limits its command to the same value.

**Is that not the same limit twice?** The actuator remains responsible for the physical limits and still checks every command. The controller needs to *know* the limit for another reason: the integral must stop when a larger command would have no effect. To keep both consistent, the value exists only once, in `actuatorConfig`. `pidConfig` reads it from there, and a higher limit is rejected.

One consequence for later evaluations: the actuator never sees a request above 8°/s from this controller, so its signal `isRateLimited` stays false. Use `controller.isOutputLimited` instead.

## 8. Protection against windup

**The problem:** suppose the rotor is much too slow and the blades already move at full speed. The error remains, so the integral keeps growing, although a larger command changes nothing. When the speed is right again, this stored surplus must first be worked off. Until then, the controller does the wrong thing. This is called *integral windup*.

Three methods are common:

| Method | Idea | Decision |
|---|---|---|
| **Conditional integration** | Stop adding up while the output is at its limit | **Used.** It needs no additional setting and acts at once |
| **Integral clamping** | Never let the integral exceed a fixed value | **Also used**, for a case that the first method cannot see |
| Back-calculation | Reduce the integral in proportion to the surplus | Not used. It needs one more gain that would have to be tuned |

**Conditional integration** holds the integral when two things are true: the output is beyond its limit, *and* the next step would push it further. A step back is always allowed.

**The clamp** covers a second kind of saturation. When the blades have reached 0°, they cannot open further. The controller does not know the pitch angle, so its output looks normal while the integral keeps growing. The clamp of 1°/s limits the damage. The value has a reason: the integral only has to supply the pitch rate for steadily changing wind, and it needed less than 0.8°/s in the fastest ramps that were tried during the design.

### Does it work?

Two sudden wind drops, each with and without protection:

| Wind | Protection | Highest speed after the drop | Within 1 % | Integral reaches |
|---|---|---|---|---|
| 25 → 14 m/s | **Both** | **12.752 rpm** | **14.4 s** | −0.93°/s |
| | Only the clamp | 12.774 rpm | 16.8 s | −1.00°/s |
| | None | 12.879 rpm | 25.2 s | −1.43°/s |
| 25 → 12 m/s | **Both** | **12.533 rpm** | **29.4 s** | −1.00°/s |
| | Only conditional integration | 13.021 rpm | 58.7 s | −3.46°/s |
| | None | 13.197 rpm | 65.5 s | −4.62°/s |

In the first case, the command is at its limit for 1.8 s, and conditional integration makes the difference. In the second case, the blades wait at 0° for 15.5 s, and the clamp does.

![Protection against windup](figures/pid_anti_windup.png)

*The command before the limit reaches −17°/s, but the blades can only follow at 8°/s. With protection, the integral waits until the command is back in range.*

A unit test keeps the controller at its limit for a full minute. With protection, the command reacts in the same step in which the error changes its sign. Without protection, it stays at the wrong limit for more than 30 s.

## 9. State, reset and recorded signals

Like the fuzzy controller, the PID controller keeps its memory in a structure that goes in and comes out of the update function. Nothing is stored in global variables.

| Field | Unit | Needed for the next step |
|---|---|---|
| `time`, `speedError` | s, rad/s | Yes, for the derivative |
| `filteredErrorRate` | rad/s² | Yes, for the filter |
| `integralDeg` | °/s | Yes |
| `speedErrorRate` | rad/s² | No, the raw derivative |
| `proportionalDeg`, `derivativeDeg` | °/s | No |
| `unlimitedCommandDeg`, `pitchRateCommandDeg` | °/s | No, the output before and after its limit |
| `isOutputLimited`, `isIntegralHeld` | – | No |

**Reset:** start again from `controller.initialState`. There is no separate reset function, because there is nothing hidden that it could clear.

The simulation records every field in `results.controller`. All other signals have the same names for both controllers, so their results can be compared directly later.

```matlab
controller = createPidController();
state = controller.initialState;
[state, commandDeg] = controller.update(state, 1.28, 1.267, 0);        % rad/s, rad/s, s
[state, commandDeg] = controller.update(state, 1.281, 1.267, 0.0125);
state = controller.initialState;                                       % reset
```

## 10. Configuration

All values are in `config/pidConfig.m`:

| Field | Value | Meaning |
|---|---|---|
| `gains.proportional` | 34 °/s per rad/s | Kp |
| `gains.integral` | 1.8 °/s per rad | Ki |
| `gains.derivative` | 67 °/s per rad/s² | Kd |
| `gainStatus` | `"tuned"` | `"initial"`, `"tuned"` or `"validated"` |
| `derivativeFilterTime` | 0.1 s | Zero switches the filter off |
| `outputLimitDeg` | 8°/s | Read from `actuatorConfig` |
| `integralLimitDeg` | 1°/s | `Inf` switches the clamp off |
| `hasAntiWindup` | `true` | Conditional integration |
| `sampleTime` | 0.0125 s | Read from `actuatorConfig`. Used only when a previous error is given |
| `initial.integralDeg` | 0°/s | Integral at the start |
| `initial.speedError` | `NaN` | Previous error at the start. `NaN` means that there is none |

An experiment changes a copy:

```matlab
config = pidConfig();
config.gains.derivative = 0;
results = simulateScenario("wind_step", createPidController(config));
```

### Choosing the controller

```matlab
results = simulateScenario("wind_step", createController("pid"));
results = simulateScenario("wind_step", createController("fuzzy"));
results = simulateScenario("wind_step");      % uses controllerType from simulationConfig
```

The [closed-loop architecture](../architecture/closed_loop_architecture.md) explains how this works.

## 11. Files and tests

| File | Purpose |
|---|---|
| `src/controllers/createPidController.m` | Builds the controller |
| `src/controllers/updatePidController.m` | One controller step |
| `src/controllers/createPidControllerState.m` | Memory at the start |
| `src/controllers/validatePidConfiguration.m` | Checks the values once |
| `src/controllers/createController.m` | Chooses between fuzzy and PID |
| `tests/unit/PidControllerTest.m` | Every part, filter, limits, windup, memory, reset and invalid input |
| `tests/unit/PidConfigurationTest.m` | Unusable and missing values |
| `tests/unit/PidTuningTest.m` | The tools for the gain calculation |
| `tests/unit/ControllerSelectionTest.m` | Both controllers can be exchanged |
| `tests/integration/PidClosedLoopTest.m` | The complete loop in all scenarios |
