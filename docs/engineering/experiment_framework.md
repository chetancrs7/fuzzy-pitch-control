# Experiment framework

An experiment is a question that a simulation answers, for example: *what does the controller do when the sensor is noisy?* The framework makes sure that the answer can be repeated, and that both controllers face exactly the same conditions.

> **The results in this document describe single simulations. They do not rate the controllers.** They use the original parameters of both controllers, and every random experiment uses one seed.

## 1. Architecture

```mermaid
flowchart TD
    DC[disturbanceConfig<br>basic values, all off] --> EC[experimentConfig<br>experiments A to G]
    SC[simulationConfig<br>five wind scenarios] --> CE
    EC --> CE[createExperiment<br>complete description]
    CE --> SE[simulateExperiment]
    SE --> W[createExperimentWind<br>profile + turbulence]
    SE --> S[createSpeedSensor<br>noise, bias, filter]
    SE --> C[createController<br>fuzzy or PID]
    W & S & C --> E[simulateClosedLoop<br>the only engine]
    E --> R[Signals]
    R --> ST[saveSimulationResult] & P[plotDisturbanceResults] & SU[summarizeSimulation]
```

| Task | Where |
|---|---|
| Experiment configuration | `config/disturbanceConfig.m`, `config/experimentConfig.m` |
| Wind generation | `createWindProfile`, `addTurbulence`, `generateTurbulence` in `src/simulation` |
| Sensor model | `createSpeedSensor`, `updateSpeedSensor` in `src/simulation` |
| Simulation | `simulateClosedLoop`, for all experiments and both controllers |
| Running and storing | `runExperiments`, `runAndStoreExperiment` in `src/experiments` |
| Figures and numbers | `plotDisturbanceResults`, `summarizeSimulation` in `src/evaluation` |

Milestone 09 extended the existing engine and did not add a second one. All ten simulations that were stored with Milestone 08 give **identical** results with the new version.

## 2. The seven experiments

| | Name | Wind | Sensor | Duration |
|---|---|---|---|---|
| A | `baseline` | Constant, 18 m/s | Exact. The rotor starts 5 % too fast | 120 s |
| B | `turbulent_wind` | Turbulent, mean 18 m/s, intensity 10 % | Exact | 600 s |
| C | `sensor_noise` | Constant, 18 m/s | Noise of 0.025 rad/s (0.24 rpm) | 120 s |
| D | `positive_bias` | Constant, 18 m/s | 1 % too high from 20 to 80 s | 120 s |
| E | `negative_bias` | Constant, 18 m/s | 1 % too low from 20 to 80 s | 120 s |
| F | `sensor_filter` | Constant, 18 m/s | The noise of C, filtered with 0.64 s | 120 s |
| G | `combined_disturbances` | The wind of B | The noise of C and the bias of D, for the whole time | 600 s |

Why these values:

- **18 m/s** lies in the middle of the above-rated range, in which the turbine model is valid.
- **An intensity of 10 %** keeps the wind above rated speed all the time.
- **Ten minutes** is the period for which turbulence intensity is defined.
- **Noise and filter** come from published sources. See [sensor modelling](sensor_measurement_modelling.md).
- **One per cent of bias** is large enough to see, and its effect is easy to check by hand.
- **B and G share the same wind. C, F and G share the same noise.** A difference between them has a known cause.

The five planned wind changes of Milestone 08 (constant, step, ramp, decrease, several changes) are still available under their names. See [simulation scenarios](simulation_scenarios.md).

## 3. Running experiments

Start MATLAB in the project folder.

| Command | Runs | Time |
|---|---|---|
| `run("experiments/runAllDisturbanceExperiments.m")` | Everything below | About ten minutes |
| `run("experiments/steady_state/runBaselineExperiment.m")` | A | Under a minute |
| `run("experiments/turbulent_wind/runTurbulentWindExperiment.m")` | B | About two minutes |
| `run("experiments/sensor_noise/runSensorNoiseExperiment.m")` | C | Under a minute |
| `run("experiments/sensor_bias/runSensorBiasExperiments.m")` | D and E | About a minute |
| `run("experiments/sensor_noise/runFilterComparison.m")` | F, and a comparison of six filters | About two minutes |
| `run("experiments/combined_disturbances/runCombinedExperiment.m")` | G | About two minutes |
| `run("experiments/turbulent_wind/runTurbulenceCheck.m")` | Statistics of the generated wind | Seconds |
| `run("experiments/sensor_noise/runNoiseLevelComparison.m")` | C with four noise levels | About a minute |

A single experiment with one controller, and a changed copy:

```matlab
results = simulateExperiment(createExperiment("sensor_noise", "pid"));

scenario = findScenario("turbulent_wind");
scenario.turbulence.seed = 7;
scenario.duration = 60;
results = simulateExperiment(createExperiment(scenario, "pid"));
```

**A new experiment** needs a copy of an existing one in `experimentConfig.m`, with a new name. `runExperiments("new_name")` then simulates, stores, draws and reports it. No other code changes.

## 4. Configuration

`createExperiment` collects everything that influences the result in one structure:

| Part | Content |
|---|---|
| `name`, `title` | Identifier and description |
| `wind` | Type, wind speeds and times. `wind.turbulence` contains intensity, length scale, rotor averaging, sample time and **seed** |
| `sensor` | `noise` with standard deviation, sample time and **seed**, `bias` with value and times, `filter` with time constant |
| `controllerType`, `controllerConfig` | Fuzzy or PID, with all its settings |
| `turbineConfig`, `actuatorConfig` | The complete physical models |
| `duration`, `timeStep` | 0.0125 s per step |
| `referenceRotorSpeed`, `initialRotorSpeed`, `initialPitchAngle` | Target and start values |

Settings that make no sense are rejected before the simulation starts, with a message that names the setting.

## 5. Reproducibility

1. **The structure is stored with the results.** A file can be repeated after any change of the project settings:

   ```matlab
   files = dir("results/simulations/sensor_noise/*.mat");
   stored = load(fullfile(files(end).folder, files(end).name));
   again = simulateExperiment(stored.experiment);
   isequal(again, stored.results)   % true
   ```

2. **Every random number follows from a seed.** Turbulence and noise have separate random streams, created with a generator that is made for independent streams (Threefry). A new noise seed does not change the wind.
3. **The global random generator is neither read nor changed.**
4. **Random numbers are drawn before the simulation starts.** A controller cannot influence them, so both controllers get the same wind and the same noise at every moment.
5. **Files are never replaced.** The name contains the experiment, the controller and the time. The file also records the MATLAB release and the Git version.

Stored files from Milestone 08 have no turbulence and no sensor settings. They can still be repeated, and count as undisturbed.

## 6. Logged signals

`describeSignals` lists every signal with unit and meaning. The groups:

| Group | Signals |
|---|---|
| Wind | `windSpeed`, `meanWindSpeed`, `turbulence`, `turbulenceIntensity` |
| Actual rotor | `rotorSpeed`, `rotorSpeedRpm`, `speedError`, `angularAcceleration` |
| Sensor | `sensorNoise`, `sensorBias`, `measuredRotorSpeed`, `isFilterActive`, `filteredRotorSpeed`, `measurementError` |
| Controller | `controllerName`, `controllerOutputDeg`, and everything that it remembers in `controller`, such as the PID parts or the fuzzy inputs and output |
| Actuator | `pitchRateCommandDeg` (request), `pitchRateDeg` (movement), `pitchAngleDeg`, `isRateLimited`, `isAngleLimited` |
| Turbine | `aerodynamicPower`, `electricalPower`, `aerodynamicTorque`, `generatorTorque` |

**Actual and measured values never share a name.** `rotorSpeed` is always the truth. Everything that the sensor touched starts with `measured` or `filtered`.

## 7. Storage

| Location | Content |
|---|---|
| `results/simulations/NAME/` | One `.mat` file per run: `experiment`, `results`, `signals`, `metadata` |
| `results/figures/NAME_CONTROLLER_overview.png` | The whole run |
| `results/figures/NAME_CONTROLLER_detail.png` | Five seconds of it, for experiments with noise |
| `results/tables/NAME_summary.csv` | The numbers of section 8 |

The folder `results` is not part of the Git repository, because every file in it can be generated again.

## 8. What was observed

All runs were simulated in MATLAB R2026b. Every one reached its end and passed all seven checks of the physical laws. The values cover the time from 20 s to the end. The number after ± is the standard deviation.

| | Controller | Actual rotor speed | Lowest and highest | Spread of the command | Blade travel | Electrical power |
|---|---|---|---|---|---|---|
| A, baseline | Fuzzy | 12.100 ± 0.000 rpm | 12.099, 12.100 | 0.00 °/s | 0 °/min | 5.000 ± 0.000 MW |
| | PID | 12.095 ± 0.007 rpm | 12.072, 12.100 | 0.00 °/s | 0 °/min | 4.998 ± 0.003 MW |
| B, turbulence | Fuzzy | 12.069 ± 0.044 rpm | 11.864, 12.188 | 0.32 °/s | 14 °/min | 4.987 ± 0.018 MW |
| | PID | 12.102 ± 0.055 rpm | 11.915, 12.282 | 0.29 °/s | 13 °/min | 5.001 ± 0.023 MW |
| C, noise | Fuzzy | 11.730 ± 0.125 rpm | 11.379, 12.029 | 2.28 °/s | 25 °/min | 4.847 ± 0.052 MW |
| | PID | 12.096 ± 0.113 rpm | 11.813, 12.350 | 6.98 °/s | 33 °/min | 4.999 ± 0.047 MW |
| D, positive bias | Fuzzy | 12.018 ± 0.068 rpm | 11.784, 12.100 | 0.16 °/s | 2 °/min | 4.966 ± 0.028 MW |
| | PID | 12.027 ± 0.061 rpm | 11.952, 12.128 | 0.30 °/s | 2 °/min | 4.970 ± 0.025 MW |
| E, negative bias | Fuzzy | 12.163 ± 0.072 rpm | 11.903, 12.221 | 0.16 °/s | 2 °/min | 5.026 ± 0.030 MW |
| | PID | 12.173 ± 0.061 rpm | 12.072, 12.250 | 0.30 °/s | 2 °/min | 5.030 ± 0.025 MW |
| F, noise and filter | Fuzzy | 11.872 ± 0.057 rpm | 11.710, 12.002 | 1.38 °/s | 14 °/min | 4.906 ± 0.024 MW |
| | PID | 12.101 ± 0.038 rpm | 11.984, 12.196 | 0.71 °/s | 19 °/min | 5.000 ± 0.016 MW |
| G, combined | Fuzzy | 11.587 ± 0.278 rpm | 10.446, 12.473 | 2.37 °/s | 44 °/min | 4.788 ± 0.115 MW |
| | PID | 11.983 ± 0.186 rpm | 11.367, 12.480 | 6.96 °/s | 34 °/min | 4.952 ± 0.077 MW |

### Turbulence alone

Both controllers keep the rotor within 2 % of its rated speed while the wind moves between 15.3 and 20.5 m/s. The blades follow the wind: more wind, larger pitch angle. The fuzzy controller stays slightly below the reference on average, because its rules react more strongly to a fast rotor.

![Turbulent wind and the fuzzy controller](figures/turbulent_wind_fuzzy_overview.png)

![Turbulent wind and the PID controller](figures/turbulent_wind_pid_overview.png)

### Noise, bias and filter

[Sensor modelling](sensor_measurement_modelling.md) explains these experiments with figures. In short:

- **Noise** destroys the calculated trend. The fuzzy controller then holds the rotor 3 % too slow. The command of the PID controller jumps between its limits.
- **Bias** shifts the actual speed by the same amount in the other direction, for both controllers.
- **The filter** removes most of the noise and delays everything.

### Everything together

Some effects simply add up, and others make each other worse.

| Expected average of the actual speed | Fuzzy | PID |
|---|---|---|
| Reference | 12.100 rpm | 12.100 rpm |
| Change caused by turbulence (B) | −0.031 rpm | +0.002 rpm |
| Change caused by noise (C) | −0.370 rpm | −0.004 rpm |
| Change caused by the bias | −0.121 rpm | −0.121 rpm |
| Sum | 11.578 rpm | 11.977 rpm |
| **Simulated (G)** | **11.587 rpm** | **11.983 rpm** |

The averages add up. **The fluctuations do not.** Turbulence alone moves the fuzzy loop by 0.044 rpm and noise alone by 0.125 rpm, but together they move it by 0.278 rpm. The reason is the lost trend. It normally brakes a swing, and without it, a sudden fall of the wind starts a swing that lasts for more than a minute. The lowest speed is 10.45 rpm, 14 % below rated speed. The PID loop also fluctuates more than in each single experiment.

![Combined disturbances and the fuzzy controller](figures/combined_disturbances_fuzzy_overview.png)

![Combined disturbances and the PID controller](figures/combined_disturbances_pid_overview.png)

## 9. Limitations

- **One seed per experiment.** Other seeds change the numbers, especially the lowest and highest values. A comparison of the controllers needs many seeds and agreed measures. The [evaluation report](../../reports/experiment_reports/performance_evaluation.md) contains it.
- **One mean wind speed.** Nothing here shows how noise acts near 12 or 25 m/s.
- **Short runs for the noise.** The first 20 s are left out, but the fuzzy loop still calms down after that in experiment C.
- **The Simulink model supports none of these disturbances.** It stops with an error instead of ignoring them.
- The limits of the [wind model](wind_disturbance_modelling.md#6-limitations) and the [sensor model](sensor_measurement_modelling.md#6-limitations) apply as well.

## 10. Tests

| File | Content |
|---|---|
| `tests/unit/TurbulenceTest.m` | Mean, spread, spectrum, averaging over the rotor, seeds, length, invalid settings |
| `tests/unit/SpeedSensorTest.m` | Noise, bias, filter, seeds, invalid settings |
| `tests/unit/DisturbanceExperimentTest.m` | The seven descriptions, older files, figures, tables and storage |
| `tests/integration/DisturbedSimulationTest.m` | All seven experiments, shortened to 45 s, with both controllers |

The complete suite has 759 tests, and all of them pass in MATLAB R2026b. All earlier experiments were repeated after the change, and their results are identical.
