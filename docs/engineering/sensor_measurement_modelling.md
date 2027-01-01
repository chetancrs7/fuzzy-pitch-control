# Modelling the speed sensor

A controller never knows the true rotor speed. It knows what a sensor reports. Until Milestone 08, both were the same in this project. Now the sensor can be wrong in two ways, and a filter can repair a part of it.

## 1. Actual and measured speed

```mermaid
flowchart LR
    W[Wind] --> T[Turbine]
    T -- actual speed --> S[Sensor<br>+ noise + bias]
    S -- measured speed --> F[Filter<br>optional]
    F -- filtered speed --> C[Controller]
    C -- pitch-rate command --> A[Actuator]
    A -- pitch angle --> T
```

| Signal | Meaning | Who uses it |
|---|---|---|
| `rotorSpeed` | **Actual** speed, the physical truth | The turbine model only |
| `measuredRotorSpeed` | Actual speed + bias + noise | The filter |
| `filteredRotorSpeed` | Output of the filter. Equal to the measured speed when the filter is off | The controller only |
| `measurementError` | Filtered minus actual speed | Evaluation |
| `speedError` | **Actual** speed minus reference | Evaluation |
| `controller.speedError` | Filtered speed minus reference, the error that the controller believes in | The controller |

> **A wrong measurement never changes the rotor directly.** It changes the decision of the controller, which moves the blades, which changes the rotor. `DisturbedSimulationTest` proves this: it repeats the recorded pitch commands with an exact sensor and gets exactly the same motion.

## 2. Noise

`measured speed = actual speed + random error`

The errors follow a **normal (Gaussian) distribution**: small errors are common and large ones rare. About 68 % are smaller than the standard deviation, and 95 % smaller than twice this value. They are equally often too high and too low, so their average is close to zero.

| Setting in `sensor.noise` | Meaning | Value |
|---|---|---|
| `isEnabled` | Switches the noise on | `false`, unless an experiment changes it |
| `standardDeviation` | Typical size of an error | 0.025 rad/s, which is 0.24 rpm or 2 % of rated speed |
| `sampleTime` | Time until a new error appears | 0.0125 s, one controller step |
| `seed` | Selects the random numbers | 1 |

The size comes from a thesis on a turbine of 4.8 MW ([Esbensen and Sloth, 2009](https://projekter.aau.dk/projekter/files/19664716/Fault_Diagnosis_and_Fault-Tolerant_Control_of_Wind_Turbines.pdf), Table 3.1, p. 23). It lists two encoders:

| Sensor | Error in the source | The same error at our rotor |
|---|---|---|
| On the slow rotor shaft | 0.025 rad/s | 0.24 rpm. **Used in the experiments** |
| On the fast generator shaft | 0.0158 rad/s | 0.0016 rpm, because a gearbox with a ratio of 97 divides it |

The experiments use the worse sensor, because its effects can be seen clearly. NREL's own controller for this turbine measures the fast shaft. `runNoiseLevelComparison.m` shows the difference (18 m/s, 20 to 60 s):

| Noise at the rotor | Controller | Actual rotor speed | Spread of the command | Command at its limit |
|---|---|---|---|---|
| 0.0016 rpm | Fuzzy | 11.967 ± 0.012 rpm | 0.99 °/s | 0 % |
| | PID | 12.100 ± 0.000 rpm | 0.11 °/s | 0 % |
| 0.048 rpm | Fuzzy | 11.749 ± 0.066 rpm | 1.71 °/s | 0 % |
| | PID | 12.098 ± 0.005 rpm | 3.37 °/s | 1.5 % |
| 0.24 rpm | Fuzzy | 11.725 ± 0.162 rpm | 2.30 °/s | 0 % |
| | PID | 12.109 ± 0.107 rpm | 6.98 °/s | 64 % |

*Spread* and the value after ± are standard deviations.

### Why noise matters so much

Both controllers ask: *is the rotor getting faster or slower?* They divide the difference of two measurements by 0.0125 s, which multiplies every error by 80. With the rotor sensor, the calculated trend has a spread of 2.8 rad/s². The fuzzy controller treats 0.05 rad/s² as fast. **The trend therefore contains almost no information any more.**

### Why the fuzzy controller then holds a wrong speed

Noise has an average of zero, but the rotor turns 3 % too slowly on average. The rules explain it. 98 % of the calculated trends lie beyond the scale, so the controller sees "rising fast" and "falling fast" in turn, like the two sides of a coin:

| Actual speed | Command if the trend looks like rising | Command if it looks like falling | Average |
|---|---|---|---|
| 12.10 rpm, rated | +3.20 °/s | 0.00 °/s | **+1.60 °/s**, the blades turn out of the wind |
| 11.98 rpm | +2.54 °/s | −0.66 °/s | +0.94 °/s |
| 11.73 rpm | +1.58 °/s | −1.62 °/s | **−0.02 °/s**, balance |

The rules are deliberately stronger against a fast rotor, for safety. The rotor slows down until both reactions cancel out. This simple estimate predicts 11.73 rpm, and the simulation gives 11.730 rpm.

The PID controller treats both directions equally, and its integral part removes a remaining average error. Its average stays at 12.1 rpm. It pays in another way: its command jumps between the limits of ±8 °/s for 64 % of the time. The actuator is too slow to follow these jumps, so the blades move much less than the command.

![Noise and the fuzzy controller](figures/sensor_noise_fuzzy_overview.png)

![Five seconds of noise and the PID controller](figures/sensor_noise_pid_detail.png)

### Independent or related errors

| Kind | Meaning | In this project |
|---|---|---|
| Independent per sample | Each error says nothing about the next | Used. It is the simplest model and the hardest one for a calculated trend |
| Held for several samples | The sensor is slower than the controller | Set `noise.sampleTime` to a larger value |
| Related errors | Errors change slowly | Not modelled. A very slow error acts like a bias |

## 3. Bias

`measured speed = actual speed + bias + random error`

A bias is an error that does not change, for example after a wrong calibration.

| | Noise | Bias |
|---|---|---|
| Behaviour | Different in every measurement | The same in every measurement |
| Average | Close to zero | Not zero |
| Visible in the signal? | Yes, as rapid jumps | **No.** The measured speed looks perfect |
| Can a filter remove it? | Mostly | **No.** The average of a constant error is the error |
| Effect | Restless blades | A wrong rotor speed |

Settings in `sensor.bias`: `value` (rad/s, positive, negative or zero), `startTime` and `endTime` (s). The bias is present from the start time and gone at the end time. `Inf` keeps it.

Experiments D and E add ±0.121 rpm, which is 1 % of rated speed, from 20 to 80 s:

| | Fuzzy | PID |
|---|---|---|
| Actual speed with a bias of **+**0.121 rpm, at 80 s | 11.979 rpm | 11.979 rpm |
| Actual speed with a bias of **−**0.121 rpm, at 80 s | 12.221 rpm | 12.221 rpm |
| Lowest speed just after the positive bias appears | 11.784 rpm | 11.952 rpm |
| Lowest speed just after the negative bias disappears | 11.903 rpm | 12.072 rpm |

**In the end, both controllers make exactly the same mistake.** Each one moves the blades until the *measured* speed is right. The actual speed is then wrong by the bias, in the opposite direction. No controller that knows only this sensor can do better.

**The transition differs.** A bias that appears suddenly looks like a sudden speed change. The fuzzy controller moves the rotor further beyond the final value when the measured speed jumps up. Its reaction to a jump down is gentle, because its rules are not symmetric.

![A positive bias and the fuzzy controller](figures/positive_bias_fuzzy_overview.png)

![A positive bias and the PID controller](figures/positive_bias_pid_overview.png)

## 4. Low-pass filter

`filtered(k) = α · measured(k) + (1 − α) · filtered(k − 1)`, with `α = 1 − exp(−Δt / time constant)`

A low-pass filter lets slow changes pass and holds back fast ones. With each measurement, the output moves only the share `α` towards the new value.

| Setting in `sensor.filter` | Meaning | Value |
|---|---|---|
| `isEnabled` | Switches the filter on | `false`, unless an experiment changes it |
| `timeConstant` | After this time, 63 % of a sudden change have arrived | 0.637 s, so `α` is 0.019 at 0.0125 s |

- **Why set a time and not `α`?** The same `α` would mean another filter whenever the time step changes.
- **First value:** the filter starts at the first measurement, as if the speed had been constant before.
- **Where the value comes from:** NREL filters the generator speed of this turbine with a corner frequency of 0.25 Hz, which equals 1 / (2π · 0.637 s) ([report](https://docs.nlr.gov/docs/fy09osti/38060.pdf), pp. 17–18). It was **not** chosen because it makes a controller look good here.

### Less noise, more delay

A filter cannot know whether a change is real until the change has lasted for a while. It therefore always reports the past. For a steadily rising speed, the delay is about one time constant.

`runFilterComparison.m` shows both sides. On the left, every run contains the same noise. On the right there is no noise, so only the delay remains:

| Filter | Controller | Noise: spread of the command | Noise: blade travel | Noise: actual speed | Wind step: lowest speed | Wind step: swing after 30 s |
|---|---|---|---|---|---|---|
| None | Fuzzy | 2.28 °/s | 25 °/min | 11.730 ± 0.125 rpm | 11.640 rpm | 0.000 rpm |
| 0.3 s | Fuzzy | 1.53 °/s | 14 °/min | 11.806 ± 0.056 rpm | 11.367 rpm | 0.000 rpm |
| **0.64 s** | Fuzzy | 1.38 °/s | 14 °/min | 11.872 ± 0.057 rpm | 11.069 rpm | 0.049 rpm |
| 1.5 s | Fuzzy | 2.50 °/s | 122 °/min | 11.484 ± 1.038 rpm | 9.882 rpm | 3.014 rpm |
| None | PID | 6.98 °/s | 33 °/min | 12.096 ± 0.113 rpm | 12.060 rpm | 0.006 rpm |
| 0.3 s | PID | 1.36 °/s | 29 °/min | 12.101 ± 0.033 rpm | 12.023 rpm | 0.006 rpm |
| **0.64 s** | PID | 0.71 °/s | 19 °/min | 12.101 ± 0.038 rpm | 11.843 rpm | 0.005 rpm |
| 1.5 s | PID | 0.39 °/s | 14 °/min | 12.101 ± 0.061 rpm | 11.444 rpm | 0.982 rpm |

![Effect of the filter time](figures/sensor_filter_comparison.png)

What the numbers say:

1. **The configured filter helps against noise.** The error that the controller receives falls from 0.239 to about 0.035 rpm.
2. **It costs something in every wind change.** With the fuzzy controller, the lowest speed after the wind step falls from 11.64 to 11.07 rpm.
3. **Too much filtering is worse than none.** With 1.5 s, the fuzzy loop swings by 3 rpm without any noise. The controller reacts to the past and pushes at the wrong moment.
4. **The fuzzy controller still turns too slowly** with the configured filter, at 11.87 rpm. The filter makes the trend useful again, but 20 % of the values still lie beyond the scale.
5. **Not every number improves.** A short filter of 0.1 s *increases* the blade travel of the PID controller from 33 to 43 °/min. Its command hits the limits less often, so more of it reaches the blades.

No filter time is recommended here. That needs a decision on how much speed error is worth how much blade movement, and belongs to a later milestone.

![Five seconds of filtering with the fuzzy controller](figures/sensor_filter_fuzzy_detail.png)

**Fairness:** the filter belongs to the sensor and not to a controller. Both controllers get the same one. The PID controller also has its own filter of 0.1 s for the derivative, which is part of its design and is not changed.

## 5. Delay

| Source of delay | In the model? |
|---|---|
| The filter | Yes, about one time constant |
| The controller sees a new value only every 0.0125 s | Yes |
| Time for measuring and sending the value | **No.** It would be a further fixed delay |

## 6. Limitations

- **Only the rotor speed is measured.** The pitch angle and the wind speed are not fed back to the controllers.
- **The errors are idealised.** Real encoders also produce errors that depend on the position of the shaft, rounding to fixed steps, missing values and complete failures.
- **No transport delay** and no related errors, see above.
- **The bias is constant.** A slow drift is not modelled.
- **The noise value comes from another turbine**, and is an assumption of a simulation study, not a measurement of this project.
- **One seed per experiment.** Another seed changes the exact numbers. The tables describe single runs.
- The simulation stops with an error if the sensor would report a negative speed.

## 7. Settings and code

```matlab
scenario = findScenario("sensor_noise");
scenario.sensor.noise.standardDeviation = 0.01;
scenario.sensor.bias.value = -0.005;
scenario.sensor.filter.isEnabled = true;
scenario.sensor.filter.timeConstant = 0.3;
results = simulateExperiment(createExperiment(scenario, "pid"));
plot(results.time, [results.measuredRotorSpeedRpm, results.rotorSpeedRpm])
```

| File | Task |
|---|---|
| `config/disturbanceConfig.m` | Basic values with sources, everything switched off |
| `src/simulation/createSpeedSensor.m` | Draws all random errors before the simulation starts |
| `src/simulation/updateSpeedSensor.m` | One measurement: bias, noise and filter |
| `src/simulation/validateSensorConfiguration.m` | Rejects settings that make no sense |
| `tests/unit/SpeedSensorTest.m` | Noise, bias and filter on their own |
| `tests/integration/DisturbedSimulationTest.m` | The sensor in the closed loop with both controllers |
