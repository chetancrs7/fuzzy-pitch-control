# Fuzzy or PID? Performance evaluation

This report compares the fuzzy pitch controller with the PID controller in 540 simulations of the same turbine. [How the controllers are compared](../../docs/validation/controller_comparison_methodology.md) explains the method, and [performance measures](../../docs/validation/performance_metrics.md) every number.

> **Short answer: there is no winner for all conditions.**
> - **PID is the better choice after sudden wind changes and whenever the speed sensor is noisy.** It usually settles two to four times faster, holds the right mean speed and never lost the rotor.
> - **The tuned fuzzy controller is much more accurate in turbulence and in gradual wind changes,** as long as the sensor is exact. Its speed error in turbulence is 68 to 75 % smaller than with the tuned PID controller, and its blades travel 10 to 13 % further.
> - **The original fuzzy and the original PID controller are practically equal in turbulence.**
> - **The advantage in turbulence comes from a stronger reaction and not from fuzzy logic itself.** A PID controller with the same strength was just as accurate there.
>
> All of this is valid for this simplified model and these settings. Nothing was tested on a real turbine.

## 1. What was compared

| Name here | Settings |
|---|---|
| Original fuzzy, original PID | Baseline settings, designed by hand |
| Tuned fuzzy, tuned PID | Optimised settings from the [parameter search](../../docs/controller_design/optimisation_methodology.md) |

21 wind situations in eight experiments, six of them random with 20 seeds. For each situation and seed, all four controllers faced exactly the same wind and the same sensor errors, which the program checks. Speed errors are in % of rated speed: 1 % is 0.121 rpm.

Sections 2 to 4 contain simulation results, section 5 the statistics, and section 6 explanations that were tested with more simulations. Sections 7 and 9 are engineering judgement based on them.

**539 of 540 simulations were completed.** The missing one is a result: the tuned fuzzy controller lost the rotor when the wind dropped from 25 to 13 m/s at once.

## 2. Results at a glance

Each field shows both values, smaller is better. It is coloured only if the difference is large enough to matter and, in random winds, not explained by chance.

**Original settings**

![Original fuzzy against original PID](figures/comparison_overview_A.png)

**Tuned settings**

![Tuned fuzzy against tuned PID](figures/comparison_overview_B.png)

Number of situations in which one controller is better by a relevant amount:

| Measure | Original: fuzzy | Original: PID | Tuned: fuzzy | Tuned: PID |
|---|---|---|---|---|
| Speed RMSE | 1 | **13** | 5 | **12** |
| Speed MAE | 1 | **6** | 5 | **10** |
| Largest speed error | 1 | **12** | 7 | **11** |
| Power fluctuation | 3 | **13** | 5 | **14** |
| Blade travel | 3 | **8** | 2 | **10** |
| Changes of direction | **3** | 0 | 3 | **4** |

*(21 situations each. The rest shows no relevant difference)*

**Do not read this table as a score.** The number of cases depends on which cases were chosen. Eight of the 21 contain a sensor error, and a turbine spends far more time in turbulence than in sudden wind jumps.

Speed error of all situations:

![Speed error in all situations](figures/comparison_speed_rmse.png)

## 3. Answers to the research questions

### RQ1: Which one is more accurate in steady wind?

**PID removes an error faster. Afterwards, both are accurate.** The rotor started 5 % too fast:

| Wind | Measure | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|---|
| 13 m/s | RMSE (%) | 1.48 | 0.84 | 1.53 | **0.82** |
| | Settling time (s) | 8.3 | **3.0** | 12.0 | 6.5 |
| 18 m/s | RMSE (%) | 1.10 | 0.70 | 1.03 | **0.63** |
| | Settling time (s) | 7.1 | 2.7 | 7.9 | **2.0** |
| 24 m/s | RMSE (%) | 0.84 | 0.64 | 0.74 | **0.56** |
| | Settling time (s) | 6.2 | 2.9 | 5.5 | **2.0** |

The fuzzy controllers usually reduce the error more quickly at first, with a rise time of 1.0 to 2.2 s instead of 2.0 to 3.6 s. They then fall 2.9 to 5.9 % below it, while the PID controllers stay within 1.3 %.

In the last 20 s, the picture is different. The original fuzzy controller holds the speed exactly, the tuned one stays within 0.02 %, and the PID controllers are still up to 0.07 % away, because their integral empties slowly. **All of these remaining errors are too small to matter.**

### RQ2: How do they react to wind changes?

**Sudden changes: PID is better.**

| Wind | Measure | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|---|
| 14 → 16 m/s | Overshoot / undershoot (%) | **2.7** / 3.8 | 3.0 / **0.3** | 3.9 / 3.8 | 3.5 / 0.6 |
| | Settling time (s) | 7.6 | 3.1 | 9.9 | **2.9** |
| 18 → 20 m/s | Overshoot / undershoot (%) | **2.5** / 3.3 | 2.6 / **0.2** | 3.4 / 3.1 | 3.1 / 0.3 |
| | Settling time (s) | 6.6 | 2.3 | 7.4 | **2.2** |
| 22 → 24 m/s | Overshoot / undershoot (%) | **2.3** / 2.8 | 2.4 / **0.2** | 3.1 / 2.5 | 2.8 / 0.2 |
| | Settling time (s) | 5.8 | **1.8** | 5.8 | 1.9 |
| 16 → 14 m/s | Largest error (%) | 4.7 | **2.8** | 5.3 | 3.2 |
| | Settling time (s) | 5.7 | **3.6** | 9.1 | 6.3 |
| 25 → 13 m/s | Largest error (%) | 33.0 | **19.3** | rotor lost | 19.9 |
| | Settling time (s) | 20.2 | **17.4** | rotor lost | 22.6 |

The original fuzzy controller limits the first speed peak slightly better than PID, by 0.1 to 0.3 %. It pays for this with a deep fall afterwards.

![Settling time in all situations](figures/comparison_settling_time.png)

![Wind step with the original settings](figures/comparison_response_step_14_16_original.png)

**Gradual changes: fuzzy is better, clearly so after tuning.**

| Wind within 40 s | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|
| 13 → 20 m/s, RMSE (%) | 0.151 | 0.311 | **0.030** | 0.291 |
| 18 → 24 m/s, RMSE (%) | 0.097 | 0.194 | **0.018** | 0.181 |
| 20 → 13 m/s, RMSE (%) | 0.294 | 0.313 | **0.048** | 0.294 |

The speed never left the band of ±1 % in these winds, with any controller. The advantage is real, and its practical value is limited.

### RQ3: Which one is better in turbulence?

**With the original settings, neither. With the tuned settings, fuzzy.** Mean over 20 winds of ten minutes, with the standard deviation:

| Mean wind | Measure | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|---|
| 17 m/s | RMSE (%) | 0.434 ± 0.015 | 0.456 ± 0.012 | **0.115 ± 0.014** | 0.465 ± 0.012 |
| | Largest error (%) | 1.77 | 1.66 | **0.61** | 1.75 |
| | Blade travel (°/min) | 13.9 | **12.7** | 15.4 | 14.0 |
| | Changes of direction (1/min) | 12.7 | **10.6** | 19.4 | 11.8 |
| 20 m/s | RMSE (%) | 0.503 ± 0.013 | 0.498 ± 0.007 | **0.161 ± 0.008** | 0.510 ± 0.007 |
| | Largest error (%) | 2.02 | 1.74 | **0.88** | 1.83 |
| | Blade travel (°/min) | 15.8 | **14.7** | 18.3 | 16.2 |
| | Changes of direction (1/min) | 14.3 | **12.7** | 22.7 | 14.3 |

![Distributions in turbulence](figures/comparison_distribution_turbulent_wind.png)

One minute of such a wind shows the difference:

![Turbulence with the tuned settings](figures/comparison_response_turbulence_20_tuned.png)

The accuracy of the tuned fuzzy controller has a price: its blades change direction about 60 % more often than with the tuned PID controller.

### RQ4: How sensitive are they to sensor errors?

**Noise: fuzzy is much more sensitive.** Constant wind of 18 m/s, mean over 20 seeds:

| Noise | Measure | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|---|
| Weak (0.02 rpm) | RMSE (%) | 2.91 | **0.03** | 1.36 | **0.03** |
| | Mean error (%) | −2.84 | 0.00 | −0.92 | 0.00 |
| Strong (0.24 rpm) | RMSE (%) | 3.29 | 1.05 | 1.61 | **0.34** |
| | Mean error (%) | −3.08 | −0.01 | −1.53 | 0.00 |
| Strong, filtered | RMSE (%) | 2.06 | **0.38** | 3.98 | 0.59 |
| | Mean error (%) | −1.94 | 0.00 | −2.56 | 0.00 |

- **Both fuzzy controllers hold the wrong speed.** Even weak noise, a twelfth of the strong one, makes the rotor turn 2.8 % too slowly with the original settings. Power falls by the same share.
- **The PID controllers hold the right mean speed,** but strong noise drives their commands to the limit. They ask for 8°/s or more in 64 % (original) and 20 % (tuned) of the time. The fuzzy controllers never do.
- **A filter helps PID and the original fuzzy controller. The tuned fuzzy controller swings with it,** between about +2 and −7 %.

![Filtered noise with the tuned settings](figures/comparison_response_noise_filtered_tuned.png)

![Distributions with sensor noise](figures/comparison_distribution_sensor_noise.png)

**Wrong sensor: all four are equally sensitive.** A sensor that reports 1 % too much makes the rotor turn 1 % too slowly, with every controller. No controller that only knows this sensor can notice the error. The moment at which the sensor error begins acts like a sudden wind change, and the fuzzy controllers then fall further when the sensor reports too much.

![Sensor bias](figures/comparison_sensor_bias.png)

**Everything together** (turbulence, strong noise and +1 % bias):

| Measure | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|
| RMSE (%) | 4.66 | 1.93 | 3.88 | **1.21** |
| Largest error (%) | 10.5 | 5.9 | 11.7 | **3.1** |
| Mean error (%) | −4.20 | −1.00 | −3.14 | −1.00 |
| Blade travel (°/min) | 41.2 | 33.7 | **22.9** | 31.4 |

![Distributions with everything together](figures/comparison_distribution_combined_disturbances.png)

The tuned PID controller is the most accurate one here, and most of its error is the sensor bias. **The advantage of the tuned fuzzy controller in turbulence disappears completely when the sensor is noisy.**

### RQ5: Which one moves the blades more calmly?

**It depends on the sensor.**

![Blade travel in all situations](figures/comparison_pitch_travel_rate.png)

- **Exact sensor: PID,** mostly. After a sudden increase, the fuzzy blades travel 1.3 to 1.9 times as far, because they have to correct an overreaction. After a sudden drop, they travel about as far or less, because they return more slowly. In turbulence, the difference is only 7 to 13 %. In gradual changes, there is none.
- **Strong noise without filter: fuzzy.** The tuned fuzzy controller needs 8.8°/min instead of 28.5°/min, and changes direction 14 instead of 56 times per minute. This calm is not free, because the rotor turns 1.5 % too slowly at the same time.
- **Strong noise with filter:** the tuned fuzzy controller travels furthest of all, 45.7°/min, because it swings.

**Requests and movements differ widely.** With strong noise, the original PID controller requests 820° of travel per minute. The blades really turn 32°, because the actuator is slower than the noise.

### RQ6: Does the tuning help?

**Fuzzy: a large gain in some conditions, and a loss in others.** The tuned settings have a smaller RMSE in 7 situations and a larger one in 5, including the lost rotor. They win in turbulence, gradual changes and unfiltered noise. They lose after most sudden changes and with a sensor filter.

![Original against tuned fuzzy](figures/comparison_overview_C.png)

**PID: a gain with strong noise, and little change otherwise.** The RMSE is clearly smaller with strong noise (1.05 → 0.34 %) and in the combined case (1.93 → 1.21 %). It is larger with the filter and after the large wind drop. In 17 situations, no relevant difference exists. The largest error grows in 7 situations.

![Original against tuned PID](figures/comparison_overview_D.png)

**"Optimised" does not mean "better everywhere".** Both controllers were tuned for a certain mixture of winds and measures. The search contained neither a sensor filter nor a large wind drop, and both weaknesses of the tuned fuzzy controller lie exactly there.

### RQ7: When is which one better?

| Condition | Better choice in this model |
|---|---|
| Sudden wind changes | PID, both settings |
| Very large sudden drop | Original PID. Never the tuned fuzzy controller |
| Gradual wind changes | Tuned fuzzy. Every controller is good enough |
| Turbulence, exact sensor | Tuned fuzzy for accuracy, original PID for the calmest blades |
| Any noise on the speed signal | PID. Tuned without filter, original with filter |
| Sensor bias | No difference. The sensor must be corrected, not the controller |
| Everything together | Tuned PID |

## 4. Calculation time

One controller update, median of ten measurements in MATLAB R2026b on one computer:

| | Fuzzy, original | PID, original | Fuzzy, tuned | PID, tuned |
|---|---|---|---|---|
| Time per update (ms) | 0.142 | 0.006 | 0.145 | 0.006 |
| Share of one time step of 12.5 ms | 1.1 % | 0.05 % | 1.2 % | 0.05 % |
| Simulation of 60 s (s), mean ± spread | 1.8 ± 0.3 | 0.9 ± 0.1 | 2.2 ± 1.1 | 0.8 ± 0.1 |

The fuzzy controller needs about 25 times as much time, and it is still far from the limit. **The numbers say nothing about the hardware of a turbine.** They include the overhead of MATLAB and of Fuzzy Logic Toolbox. A fuzzy controller can also be stored as a table of commands, which was not tested here.

## 5. Statistical findings

Each comparison contains 36 paired tests: six measures in six random situations.

| Comparison | Relevant | Significant but too small to matter | Equal | Not shown |
|---|---|---|---|---|
| A: original fuzzy and PID | 22 | 11 | 2 | 1 |
| B: tuned fuzzy and PID | 35 | 1 | 0 | 0 |
| C: original and tuned fuzzy | 32 | 3 | 0 | 1 |
| D: original and tuned PID | 17 | 17 | 1 | 1 |

- **Example of a relevant finding.** At a mean of 20 m/s, the RMSE of the tuned PID controller is larger than that of the tuned fuzzy controller by 0.349 % of rated speed (95 % confidence interval 0.345 to 0.352 %). All 20 winds agree, and the corrected p-value is 0.00007.
- **Example of a significant but unimportant one.** The tuning made the RMSE of the PID controller in the same wind larger by 0.012 % of rated speed. All 20 winds agree here as well, with the same p-value. Nobody would notice it on a turbine.
- **Example of "not shown".** With strong noise, the power of the original fuzzy controller fluctuates by 0.10 % more than with PID. 14 of 20 seeds agree, and the corrected p-value is 0.058. Neither a difference nor equality is shown.

**Why almost everything is significant:** the winds were identical, so the differences vary little between seeds. With paired simulations, significance is easy to reach. The size of a difference is therefore the more useful information.

**Situations without randomness have no p-value.** The result is always the same, so there is nothing to test. They are single examples.

## 6. Why do the controllers differ?

These explanations were tested with calculations and additional simulations (`runCauseAnalysis.m`, seed 301). The changed controllers are only experiments and not part of the project.

### The accuracy in turbulence comes from the strength of the reaction

Near the reference, the recorded commands of the tuned fuzzy controller can be described by a simple linear rule, which explains 68 % of their variation. It reacts to an error **4.2 times as strongly** as the tuned PID controller, and to the trend 2.4 times. A PID controller with this strength was simulated in the same turbulence:

| Controller | RMSE in turbulence | RMSE with strong noise | Requests at the limit with strong noise |
|---|---|---|---|
| Tuned fuzzy | 0.162 % | 1.67 % | 0 % |
| Tuned PID | 0.504 % | **0.31 %** | 20 % |
| PID as strong as tuned fuzzy | **0.140 %** | 4.69 % | 99 % |

- **Turbulence does not show an advantage of fuzzy rules.** The strong PID controller is at least as accurate.
- **With strong noise, the shape of the fuzzy controller does help.** Its inputs and its output are limited, so noise can never make it ask for more than 3.1°/s. The strong PID controller becomes useless. This limit allows a fuzzy controller to be strong near the reference.
- **Why did the search not find the strong PID controller?** Its damping of 0.28 is below the required 0.30, its proportional gain of 156 is just outside the allowed range (up to 150), and noise was part of the goal. The fuzzy controller had no condition for its damping. **So the two searches did not have exactly the same conditions.**

### The wrong speed with noise comes from the rules

The rules treat the two directions differently: at the right speed, a rising trend gives "Increase", and a falling one gives "Hold". Random noise looks like rising and falling at the same rate. On average, the blades therefore turn towards less power, until the rotor is slow enough for the other rules to balance this.

This speed can be calculated from the rules and the noise alone, without the turbine:

| Mean speed error | Calculated | Simulated (20 seeds) | With mirrored rules (one seed) |
|---|---|---|---|
| Original fuzzy, weak noise | −2.82 % | −2.84 % | 0.01 % |
| Original fuzzy, strong noise | −2.97 % | −3.08 % | −0.07 % |
| Original fuzzy, filtered noise | −1.83 % | −1.94 % | −0.08 % |
| Tuned fuzzy, strong noise | −1.42 % | −1.53 % | 0.00 % |
| Tuned fuzzy, weak noise | −0.48 % | −0.92 % | 0.06 % |
| Tuned fuzzy, filtered noise | −0.36 % | −2.56 % | −0.06 % |

- **The first four rows confirm the explanation.** With rules that treat both directions equally, the error disappears in all six cases.
- **The last two rows do not fit the calculation.** The rotor swings there, and the calculation assumes a steady rotor. Each swing looks like rising and falling again, so the same rules probably add to the error. This part was not tested separately.
- **Mirrored rules are no improvement.** They remove the mean error, but the rotor swings more in all six cases. In four of them, even the RMSE grows, for example from 2.1 to 7.9 % for the original controller with a filter. The unequal rules also calm the loop.

### The restless PID command comes from its derivative part

With strong noise, the derivative part of the original PID controller has a size of 16.4°/s (root mean square), and the proportional part only 0.95°/s. The tuned version filters the trend more strongly (0.26 instead of 0.1 s), which reduces the derivative part to 5.4°/s. This is the most likely reason why it is three times as accurate with noise.

### The lost rotor comes from the slow return of the blades

| Controller, wind from 25 to 13 m/s | Fastest return | Lowest speed | Keeps the rotor |
|---|---|---|---|
| Tuned fuzzy | −1.1°/s | 3.9 rpm | **No** |
| Tuned fuzzy, mirrored rules | −2.2°/s | 7.5 rpm | Yes |
| Original fuzzy | −3.2°/s | 8.1 rpm | Yes |
| Original fuzzy, mirrored rules | −6.3°/s | 9.3 rpm | Yes |
| Original and tuned PID | −8.0°/s | 9.7 to 9.8 rpm | Yes |

The faster the blades can return, the less speed is lost. The tuning had made this return slower, because calm blades improve the score and none of its winds contained such a drop.

![Large wind drop](figures/comparison_response_drop_25_13_tuned.png)

### The integral part keeps PID at the right speed

The PID controllers have no mean error in any random case without bias. Two reasons are likely: their reaction is the same in both directions, and the integral part removes any remaining error. In constant wind, the integral part is not needed, because the actuator already adds up the commands. Both fuzzy controllers show this by reaching the reference without one.

## 7. Strengths and weaknesses

| | Strengths | Weaknesses |
|---|---|---|
| **Original fuzzy** | Smallest first peak after a wind step. Never asks for more than the actuator can do. Readable rules | 2 to 3 % too slow with any noise. Deep fall after sudden changes |
| **Tuned fuzzy** | Most accurate in turbulence and gradual changes. Few blade movements with unfiltered strong noise | Loses the rotor after a large wind drop. Swings with a sensor filter. Too slow with noise |
| **Original PID** | Fast and calm after sudden changes. Calmest blades in turbulence. Best with a filter | Command at its limits with unfiltered noise. Not very accurate in turbulence |
| **Tuned PID** | Best with unfiltered noise, and best when everything comes together | Slightly larger peaks. Less damping |

**For the next steps, these points matter most** (an engineering judgement, not a measurement):

1. Real speed sensors are noisy, and the NREL design of this turbine filters the speed signal for its controller. The tuned fuzzy controller fails exactly there. It should not be preferred because of its result in turbulence alone.
2. A fair second round would tune both controllers with a filter and with a large wind drop, and check the damping of both.
3. The NREL design changes the gains of its PI controller with the pitch angle. Such a controller would probably be a stronger opponent than both PID versions here.

## 8. Limitations

- **Simplified turbine.** One rotating mass, no bending blades, no tower, no waves. Strong reactions can excite vibrations of a real turbine, which this model cannot show. This matters most for the tuned fuzzy controller.
- **Electrical power repeats the speed.** The generator torque is constant, so power errors are no independent evidence.
- **Blade travel is not wear.** The model has no forces in the bearings.
- **The random situations are not independent of each other.** They use the same 20 seeds, so the two turbulence cases and the combined case have winds of the same shape. The three cases together are weaker evidence than three different sets of winds.
- **20 seeds, one turbulence model and one noise model.** Other winds can give other sizes of the differences.
- **The additional simulations of section 6 use one seed.** Its large differences are clear, its decimals are not.
- **The choice of cases and limits is a decision.** Another limit for "relevant" would change the number of coloured fields.
- **One design per principle.** The results do not judge fuzzy or PID control in general.

## 9. Conclusions

1. In this model, PID control copes better with sudden wind changes and with a noisy sensor. It is the safer choice when both can happen. Changed turbine parameters were not tested.
2. Fuzzy control can be much more accurate in turbulence, if it is tuned for it and the sensor is exact. The reason is its strong reaction, which a PID controller can imitate there.
3. The limited output is a real advantage of the fuzzy design with unfiltered noise, and the most likely cause of its failure after a large wind drop.
4. The unequal rules turn noise into a wrong speed. This is the main weakness of the present fuzzy design, and simply mirroring the rules does not solve it.
5. The tuning improved what its goal contained, and made other situations worse.

## 10. Tables, figures and repetition

| Table in `results/tables` | Content |
|---|---|
| `comparison_overall.csv` | A: most important measures of all situations |
| `comparison_speed.csv` | B: all speed measures |
| `comparison_transient.csv` | C: overshoot, undershoot, rise, peak, settling and recovery time |
| `comparison_power.csv` | D: electrical power |
| `comparison_pitch.csv` | E: blades and requests |
| `comparison_computation.csv` | F: calculation times |
| `comparison_statistics.csv` | G: statistics of the random situations |
| `comparison_differences.csv` | The 504 paired comparisons with p-values and findings |
| `comparison_tuning.csv` | H: original against tuned settings |
| `comparison_final_error.csv` | Remaining speed error in steady wind |
| `comparison_cause_*.csv` | Section 6 |
| `comparison_trials.csv` | Every single simulation |

An empty field or `NaN` means that a measure has no meaning in this situation or that the simulation was not completed.

```matlab
startup
run("experiments/controller_comparison/runAllComparisonExperiments.m")   % about two hours
```

Single parts are listed in the [method](../../docs/validation/controller_comparison_methodology.md). The simulations of this report were run on 1 January 2027 in MATLAB R2026b, with the code of this milestone before it was committed. The stored files therefore name the previous commit with the ending `-dirty`.
