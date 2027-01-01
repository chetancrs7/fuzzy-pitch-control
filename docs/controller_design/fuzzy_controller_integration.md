# Fuzzy controller integration

This document explains how the fuzzy system became a working controller, and how the turbine behaves with it.

> **The controller works in this model, within limits.** In all five wind scenarios it brings the rotor back to 12.1 rpm. It also has clear weaknesses: the rotor becomes too slow after every gust, and a very large sudden loss of wind stops it. These are simulation results from a simplified turbine without measurement noise. They do not prove stability.

Related documents: [closed-loop architecture](../architecture/closed_loop_architecture.md) for the order of calculations, and [simulation methodology](../engineering/simulation_methodology.md) for scenarios and assumptions.

## 1. Controller architecture

The fuzzy system answers one question: *how fast should the blades turn, for this error and this trend?* It does not know the rotor speed, has no memory and works without units. The controller adds what is missing:

```
rotor speed ──> error ──> normalise ──┐
                  │                   ├──> fuzzy system ──> scale ──> command in °/s
                  └──> trend ──> normalise ┘
                        ^
                        └── previous error and time (the memory)
```

| File | Purpose |
|---|---|
| `src/controllers/createFuzzyController.m` | Builds the controller from the configuration |
| `src/controllers/createFuzzyControllerState.m` | Empty memory for the start of a simulation |
| `src/controllers/updateFuzzyController.m` | One controller step, from rotor speed to command |

`normalizeFuzzyInputs`, `createPitchFIS` and `scalePitchRateOutput` from the earlier milestones are used without changes.

## 2. Input and output signals

| Signal | Unit | Direction |
|---|---|---|
| Actual rotor speed | rad/s | In |
| Reference rotor speed, normally 12.1 rpm | rad/s | In |
| Time of the measurement | s | In |
| Pitch-rate command | °/s | Out, to the pitch actuator |

The controller sees nothing else. It does not know the wind speed or the pitch angle.

**Why it commands a rate and not an angle:** a steady wind of 20 m/s needs 17° and one of 13 m/s needs 6.5°. A controller that commands angles would have to know the wind. A controller that says "faster" or "slower" only needs to continue until the error is gone. The actuator adds up all these movements, so in balance the command is zero and the blades rest at whatever angle is right. This adding up is the *integral action* that control engineers use to remove a lasting error.

## 3. The calculation, step by step

### Error

`e = actual rotor speed − reference rotor speed`

Positive means too fast.

### Trend of the error

`de/dt = (e − previous e) / (time − previous time)`

- **The time step is measured, not assumed.** The controller remembers when it last ran, so the trend stays correct if the interval changes.
- **First step:** there is no previous error, so the trend is zero. Guessing anything else would give a false command.
- **Division by zero** cannot happen. A time that does not increase is an error with a clear message.
- **Noise:** dividing by 0.0125 s multiplies every measurement error by 80. This is harmless here because the simulated speed is exact. [Sensor modelling](../engineering/sensor_measurement_modelling.md) shows the strong effect of noise and what a filter can do.

### Normalisation, inference and scaling

| Step | Calculation | Limits |
|---|---|---|
| Normalise the error | divided by 0.1267 rad/s (1.21 rpm) | −1 to 1 |
| Normalise the trend | divided by 0.05 rad/s² (0.48 rpm per second) | −1 to 1 |
| Fuzzy system | `evalfis` with nine rules, see [inference process](fuzzy_inference_process.md) | −0.40 to 0.79 |
| Scale the output | multiplied by 8°/s | −3.2 to 6.3°/s |

The command goes to the pitch actuator, which limits it again and follows it with a lag. **Nothing bypasses the actuator.**

One update takes about 0.2 ms on the development computer, and the controller runs every 12.5 ms.

## 4. Controller state

*State* is what must survive from one step to the next. The controller keeps it in one structure:

| Field | Needed for the next step | Recorded for analysis |
|---|---|---|
| `time`, `speedError` | Yes, for the trend | Yes |
| `speedErrorRate`, `speedErrorNorm`, `errorRateNorm` | No | Yes |
| `pitchRateCommandNorm`, `pitchRateCommandDeg` | No | Yes |

The update is a function without side effects. The old state goes in, and the new state comes out:

```matlab
controller = createFuzzyController();
state = controller.initialState;
[state, commandDeg] = controller.update(state, 1.28, 1.267, 0);        % rad/s, rad/s, s
[state, commandDeg] = controller.update(state, 1.281, 1.267, 0.0125);
```

This is the same idea as a *reducer* in software: no global variables, no hidden memory. It has three advantages:

- One controller can serve many simulations, because each one has its own state. A test runs two alternately and checks that they do not mix.
- The same run always gives exactly the same result.
- The states of controller, actuator and turbine are separate. No module can change the memory of another.

`NaN` in a new state means "no update yet". NaN or Inf in an *input* is an error, because it would hide a failed measurement.

## 5. What happens after a sudden gust

The wind jumps from 14 to 16 m/s at 10 s:

| Time | Rotor speed | Trend | Command | Pitch angle | Wind torque | What happens |
|---|---|---|---|---|---|---|
| 10.00 s | 12.100 rpm | 0 | 0 | 8.60° | 152 % | The wind has jumped, but the speed has not changed yet |
| 10.01 s | 12.106 rpm | +0.47 rpm/s | +3.2°/s | 8.60° | 152 % | The *trend* gives the alarm. The error is almost zero |
| 10.60 s | 12.342 rpm | +0.29 rpm/s | +4.0°/s | 9.76° | 132 % | Error and trend are both high |
| 11.20 s | 12.427 rpm | 0 | +2.5°/s | 11.64° | 100 % | **Highest speed.** The torques balance, but the blades keep closing |
| 12.56 s | 12.092 rpm | −0.38 rpm/s | 0 | 14.25° | 58 % | Back at the reference, with blades 2.3° too far closed |
| 14.50 s | 11.640 rpm | 0 | −1.8°/s | 12.38° | 101 % | **Lowest speed** |
| 20.00 s | 12.060 rpm | +0.02 rpm/s | 0 | 11.89° | 102 % | Slowly back to the reference |

*(Wind torque as a share of the generator torque. Above 100 %, the rotor speeds up.)*

The table shows why the trend input is valuable: it starts the reaction one step after the wind has changed. It also shows the main weakness. At 12.56 s the speed is right, but the wind delivers only 58 % of the required torque. The rotor *must* become too slow.

## 6. Results of the scenarios

| Scenario | Highest speed | Lowest speed | Within 1 % | Pitch angle | Electrical power |
|---|---|---|---|---|---|
| Constant 18 m/s, starts 5 % too fast | 12.705 rpm (start) | 11.515 rpm (−4.84 %) | after 7.1 s | 14.79° → 14.79° | 4.76 to 5.25 MW |
| Step from 14 to 16 m/s | 12.427 rpm (+2.71 %) | 11.640 rpm (−3.80 %) | 7.6 s after the step | 8.60° → 11.96° | 4.81 to 5.14 MW |
| Ramp from 13 to 20 m/s in 40 s | 12.152 rpm (+0.43 %) | 12.062 rpm (−0.32 %) | always | 6.50° → 17.35° | 4.98 to 5.02 MW |
| Ramp from 20 to 13 m/s in 40 s | 12.100 rpm | 12.028 rpm (−0.60 %) | always | 17.35° → 6.50° | 4.97 to 5.00 MW |

- **All runs end at 12.100 rpm**, with the pitch angle that the turbine model calculates for a perfect balance.
- **Gradual changes are handled well.** The speed stays within 0.6 %.
- **Sudden changes cause a swing**, first too fast and then too slow.
- **The actuator limits were never reached** in these scenarios.
- **For comparison:** with fixed blades, a step from 14 to only 15 m/s makes the rotor settle 17 % too fast.

A fifth scenario with several changes in a row was added later. [Simulation scenarios](../engineering/simulation_scenarios.md) describes it.

![Constant wind](figures/closed_loop_steady_state_fuzzy.png)

![Wind step](figures/closed_loop_wind_step_fuzzy.png)

![Wind ramp up](figures/closed_loop_wind_ramp_fuzzy.png)

![Wind ramp down](figures/closed_loop_wind_decrease_fuzzy.png)

*During a ramp, a small error remains. The blades must keep turning, and the controller only commands a movement when it sees an error.*

## 7. Unexpected behaviour and its causes

### Undershoot and ripple have the same cause

Two things needed an explanation: the rotor becomes too slow after a gust, and its speed ripples by about ±0.01 rpm while the wind rises.

The ripple is not a numerical error. It stays the same with half the time step and with ten times more output points in the fuzzy system.

**The cause is rule 4: Zero and Falling → Hold.** When the rotor slows down towards its reference, no rule opens the blades until it is already too slow. The lag of the actuator adds to the delay. A diagnosis with only this rule changed to *Decrease* confirms it:

| | Project rules | Rule 4 changed |
|---|---|---|
| Lowest speed after the wind step | 11.640 rpm | 12.077 rpm |
| Back within 1 % | 7.6 s after the step | 2.5 s after the step |
| Ripple during the ramp, 38 to 48 s | 0.0198 rpm | 0.0005 rpm |

![Diagnosis](figures/closed_loop_falling_trend_diagnosis.png)

Without actuator lag, the ripple also fades quickly, to 0.0024 rpm.

**The rule was not changed in the project.** The change was tested in two scenarios without noise, which is enough to explain a cause, but not to approve a new design. It is the first candidate for tuning.

### A very large wind drop stops the rotor

| Sudden change | Result |
|---|---|
| 20 → 13 m/s | Lowest speed 9.90 rpm, recovers |
| 25 → 14 m/s | Lowest speed 8.59 rpm, recovers |
| 25 → 12 m/s | **Rotor slows down until the simulation stops after 23 s** |

The obvious explanation would be that the blades open too slowly. It is only half the truth. Six seconds after the drop, the wind torque is back at 103 % of the generator torque:

| After the drop | Rotor speed | Pitch angle | Wind torque | Most torque possible |
|---|---|---|---|---|
| 6 s | 7.56 rpm | 5.37° | 103 % | 104 % at 4.7° |
| 8 s | 7.56 rpm | 0.00° | 92 % | 104 % at 4.7° |
| 16 s | 6.53 rpm | 0.00° | 76 % | 94 % at 6.9° |

The rotor is still far too slow, so the rules keep saying "Decrease". The blades open *past* the best angle. The air no longer follows their surface, which is called *stall*, and the torque falls again. **The controller does not know that opening further has stopped helping.** Blades that open equally fast but stop at 3.60° let the rotor recover.

Such a drop is extreme. The constant generator torque of this model also makes it worse, because a real turbine reduces its torque when the rotor is too slow.

## 8. Which predictions came true?

The [control surface analysis](fuzzy_control_surface_analysis.md) predicted weaknesses before the loop existed:

| Prediction | Closed loop |
|---|---|
| 1. The rotor turns too slowly on average | **Confirmed.** In wind that swings by ±1 m/s, the average is 0.31 % below rated speed, and 0.73 % for ±2 m/s |
| 2. A slowing rotor gets no early reaction | **Confirmed.** It causes the undershoot and the ripple |
| 3. A growing trend can weaken the command | Not examined separately |
| 4. The reaction may be too strong in high wind | **Not confirmed.** The loop is calmest at 25 m/s. See below |
| 5. The blades rarely rest | Confirmed with sensor noise. The rotor also turns too slowly. See [sensor modelling](../engineering/sensor_measurement_modelling.md) |
| 6. No stronger reaction beyond 6 % error | Not reached in the scenarios |

**Low wind is the harder case.** Near 12 m/s, pitch has little effect on the power, and the rotor corrects itself less. The deviations are therefore larger, and a slow actuator is more dangerous:

![Deviation across the wind range](figures/closed_loop_wind_range_fuzzy.png)

| Response time of the actuator | 13 m/s | 25 m/s |
|---|---|---|
| 0.20, 0.30 and 0.45 s (plausible range) | Settles | Settles |
| 1.20 s (four times the assumed value) | **Keeps swinging by 0.47 rpm** | Settles |

This does not mean that high wind is safe. In this model, pitch acts more weakly than in the NREL report, as the [model limitations](../engineering/model_limitations.md) explain.

## 9. Tests

| Test file | Checks |
|---|---|
| `tests/unit/FuzzyControllerTest.m` | Single updates: error, trend, first step, invalid input, separate memories |
| `tests/unit/ClosedLoopEngineTest.m` | The simulation engine with simple controllers whose result is known |
| `tests/unit/WindProfileTest.m` | Wind profiles and scenario settings |
| `tests/integration/FuzzyClosedLoopTest.m` | All scenarios: signals, scaling, limits, feedback, and the results in section 6 |
| `tests/integration/SimulinkAgreementTest.m` | The same motion in an independent Simulink model |

## 10. Reproduce the results

```matlab
startup
results = simulateScenario("wind_step", createFuzzyController());
plot(results.time, results.rotorSpeedRpm)
```

All figures and numbers of this document:

```matlab
run("experiments/fuzzy_closed_loop/runAllClosedLoopExperiments.m")
```

The table in section 5 shows recorded values of `results` from the first example.
