# Modelling wind disturbances

The wind is the strongest disturbance of a wind turbine. The controller cannot change it and does not measure it here. It only notices that the rotor becomes faster or slower. This document explains which kinds of wind the project can simulate, and how the random part is generated.

## 1. Kinds of wind

| Kind | How to create it | Use |
|---|---|---|
| Constant | `createWindProfile("constant", 18)` | Shows the behaviour without any disturbance from the wind |
| Step | `createWindProfile("step", [14 16], StartTime=10)` | A sudden gust. Harder than reality, and easy to understand |
| Ramp, upward or downward | `createWindProfile("ramp", [20 14], StartTime=10, RampDuration=30)` | A weather change |
| Several changes | `createWindProfile("sequence", [14 17 15], StartTime=[10 30], RampDuration=[0 15])` | Changes that follow each other before the rotor is calm |
| Turbulent | `addTurbulence(wind, settings, rotorRadius, duration)` | Random wind, added to **any** of the kinds above |

The planned kinds come from Milestones 02 and 08. [Simulation scenarios](simulation_scenarios.md) describes them. The rest of this document is about turbulence.

## 2. What turbulence is

Measured wind never stands still. It changes around its mean value:

`v(t) = mean wind speed(t) + turbulence(t)`

Two numbers and one property describe it:

- **Turbulence intensity** is the standard deviation of the wind speed, divided by the mean. The standard deviation is a typical distance from the mean. With 18 m/s and 10 %, it is 1.8 m/s. The value refers to ten minutes at **one point**.
- **Length scale** is the typical size of the large eddies. Large eddies need a long time to pass the turbine, so they cause slow changes.
- **Temporal correlation** means that neighbouring values are related. If the wind is 20 m/s now, it will still be close to 20 m/s in half a second.

The last property decides whether a simulation is useful. A new independent random number in every step would be a wind that jumps by several metres per second, 80 times per second. The heavy rotor would ignore it, and the experiment would say nothing.

## 3. The approach: a sum of waves

`generateTurbulence` adds 5,999 cosine waves for ten minutes of wind. Each wave has

- a **frequency** from 1/600 Hz, which is one swing in ten minutes, up to almost 10 Hz,
- a **size** that follows from a measured law of nature, the spectrum,
- a **starting phase** that is random. This is the only random part.

Slow waves are large and fast waves are small. That makes neighbouring values related. The spectral simulation program of NREL, TurbSim, works in the same way ([user's guide](https://docs.nlr.gov/docs/fy09osti/46198.pdf), pp. 1 and 6).

### The Kaimal spectrum

The spectrum states how much of the fluctuation belongs to each frequency `f`. The project uses the Kaimal spectrum in the form of the standard IEC 61400-1 (TurbSim guide, eq. 21, p. 29):

`S(f) = 4 · σ² · (L / V) / (1 + 6 · f · L / V)^(5/3)`

| Symbol | Meaning | Value in the experiments |
|---|---|---|
| `V` | Mean wind speed | 18 m/s |
| `σ` | Standard deviation, intensity times `V` | 1.8 m/s |
| `L` | Length scale, 8.1 · 42 m for hub heights above 60 m (eq. 22 and 23, pp. 29–30) | 340.2 m |

### The average over the rotor

The turbine model knows one wind speed for the whole rotor. The rotor has a diameter of 126 m. A small gust hits only a part of it, and another part may have less wind at the same moment. **The wind speed that the rotor feels is therefore calmer than the wind at one point.**

`calculateRotorAveraging` describes this with one factor per frequency. It uses the coherence of the IEC standard, which says how similar the wind is at two points with the distance `r` (eq. 47 and 49, p. 38):

`C(f, r) = exp(−12 · sqrt((f · r / V)² + (0.12 · r / L)²))`

The factor is the average of `C` over all pairs of points on the rotor disc. It is close to 0.8 for very slow changes and below 0.01 above 0.4 Hz.

![Turbulence in time and frequency](figures/turbulence_spectrum.png)

Measured with `runTurbulenceCheck.m` for 18 m/s, 10 % and seeds 1 to 5:

| | At one point | Averaged over the rotor |
|---|---|---|
| Mean | 18.00 m/s | 18.00 m/s |
| Standard deviation | 1.800 m/s | 1.200 m/s |
| Lowest and highest values of all seeds | 10.3 and 24.2 m/s | 14.2 and 21.4 m/s |
| Time until the similarity has fallen to 37 % | 9.6 s | 20.4 s |
| Largest change within one second | 4.4 m/s | 0.8 m/s |

> **The configured intensity of 10 % belongs to one point. The rotor feels 6.7 %.** Both numbers are correct, and mixing them up would make the wind too weak or too strong. Set `isRotorAveraged` to `false` to apply the wind of one point to the whole rotor. This exaggerates the effect.

## 4. Assumptions

1. **The mean and the standard deviation are exact in every run.** The sizes of the waves are fixed and scaled to the requested intensity. In nature, both would differ a little from one ten-minute period to the next. TurbSim offers the same scaling (pp. 8–9). Here it makes experiments easier to compare.
2. **The fluctuations grow with the mean wind speed.** When the mean follows a ramp, the turbulence is scaled along with it, so that the intensity stays the same.
3. **The frequencies are calculated for the average of the mean wind speed.** For a large planned change, this is an approximation.
4. **The sample time is 0.05 s**, as TurbSim recommends (p. 9). Values in between are connected with straight lines.
5. **All parts of the rotor count equally** in the average, although the outer parts of real blades contribute more to the torque.
6. **The signal is periodic.** Its end fits to its beginning. This does not matter as long as a run is not longer than the generated wind, which the code guarantees.

## 5. Random seeds

A seed is a number that selects one sequence of random numbers. The same seed gives the same wind, on every run and for both controllers.

| Change | Effect on the wind |
|---|---|
| Same settings, same seed | Identical |
| Another seed | Another wind with the same mean, intensity and spectrum |
| Another mean wind speed or intensity | The same pattern of phases, but another wind |
| Another **duration** | **Another wind**, because other waves fit into the duration |
| Another noise seed of the sensor | No effect. Wind and noise have separate sources of random numbers |

`createRandomStream` creates these sources. It never uses the global generator behind `rand` and `randn`, so other code cannot influence an experiment.

## 6. Limitations

> **This is not a complete turbulence model in the sense of IEC 61400-1.** It uses the spectrum and the coherence of the standard, and leaves out the rest.

- **Only the wind along the rotor axis.** Sideways and vertical turbulence are missing.
- **One value for the whole rotor.** Each blade of a real rotor cuts through the same gust again and again. These regular pulses, three per turn, and the loads on single blades cannot be seen.
- **No wind shear and no tower shadow.** The wind is as strong at the bottom as at the top, and the tower does not block any.
- **The wind reaches the rotor without delay.** A real rotor needs a few seconds to adapt to a new wind speed (*dynamic inflow*).
- **No extreme gusts.** The sum of many waves is close to a normal distribution. Real wind has more extreme events.
- **Only above rated wind speed.** The turbine model is not valid below it. This limits the possible intensity: with the seeds above, the averaged wind stays above 14 m/s.
- **The intensity was chosen for the model** and not for a certain site or a turbulence class of the standard.
- The program stops with an error if the wind would fall to zero or below. Cutting off these values would hide the problem and change the mean.

## 7. Settings and code

The settings are in [disturbanceConfig.m](../../config/disturbanceConfig.m), with sources: `isEnabled`, `intensity`, `lengthScale`, `isRotorAveraged`, `coherenceDecrement`, `sampleTime` and `seed`. Mean wind speed and duration belong to the experiment.

```matlab
settings = disturbanceConfig().turbulence;
settings.isEnabled = true;
settings.intensity = 0.12;
settings.seed = 4;
wind = addTurbulence(createWindProfile("constant", 18), settings, 63, 600);
plot(wind.time, wind.values)
```

| File | Task |
|---|---|
| `src/simulation/generateTurbulence.m` | Random fluctuation around zero |
| `src/simulation/calculateRotorAveraging.m` | Factor for the size of the rotor |
| `src/simulation/addTurbulence.m` | Adds the fluctuation to a planned wind |
| `src/utilities/createRandomStream.m` | Repeatable random numbers |
| `tests/unit/TurbulenceTest.m` | Compares everything with the formulas |
