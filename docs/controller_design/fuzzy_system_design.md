# Fuzzy system design

This document explains the fuzzy inference system that will control the blade pitch: what it is, how it is built and what is still missing.

> **The system is complete, but it has not controlled a turbine yet.** It has its variables, membership functions, scaling and nine rules. There is no closed loop, so nothing here says how well the controller will work.

These documents contain the details:

- [Membership functions](membership_functions.md): what words such as "Positive" and "Increase Fast" mean in numbers
- [Scaling and normalisation](scaling_and_normalization.md): how rpm and degrees per second connect to the range from -1 to 1
- [Rule base](fuzzy_rule_base.md): the nine rules and the reasons for each one
- [Inference process](fuzzy_inference_process.md): how one measurement becomes one command, step by step
- [Control surface analysis](fuzzy_control_surface_analysis.md): the behaviour for all inputs, and its weaknesses

## 1. The idea in plain terms

An ordinary program decides with sharp conditions:

```matlab
if speedError > 0.5
    increasePitch();
end
```

At 0.49 nothing happens, and at 0.51 the blades move at full strength. On a wind turbine, such a switch would make the blades jump back and forth.

An experienced operator thinks differently: *"The rotor is a bit too fast and still speeding up, so turn the blades up fairly quickly."* A fuzzy system turns this kind of sentence into a calculation. Words have degrees, several rules can apply at once, and the result changes smoothly.

### Concepts

| Term | Meaning | Wind turbine example |
|---|---|---|
| **Fuzzy inference system (FIS)** | A function from numbers to numbers that is described with words and IF-THEN rules | Speed error and its trend go in, a pitch rate comes out |
| **Membership function** | Gives the degree, from 0 to 1, to which a word fits a number | At 12.4 rpm, the rotor is "Positive" (too fast) to a degree of 0.41 |
| **Type-1** | Each degree is one exact number. Type-2 systems use a range of degrees to describe uncertainty about the words themselves | "Positive" is 0.41, not "between 0.3 and 0.5" |
| **Mamdani** | The THEN part of a rule is also a word with a membership function. In the other common type, Sugeno, it is a number or formula | "... THEN pitch rate is Increase Fast" |
| **Fuzzification** | Converts a number into degrees for each word | 12.4 rpm becomes Zero 0.59 and Positive 0.41 |
| **Defuzzification** | Converts the combined result of all rules back into one number | A shape between "Increase" and "Increase Fast" becomes one pitch rate |

A degree of membership is **not a probability**. "Positive to a degree of 0.41" does not mean a 41 % chance that the rotor is too fast. The speed is known exactly. The degree says how well the word describes it.

### Why Type-1 Mamdani

- **It can be explained.** Inputs, rules and output are all words, so an engineer can read and question each decision. That is a main goal of this project.
- **Type-1 is the simplest form that does the job.** Type-2 adds many parameters. It should be considered only if experiments show that noise is a problem that Type-1 cannot handle.
- **The cost is acceptable.** Mamdani systems need more calculation than Sugeno systems, because they work with shapes instead of numbers. The execution time will be measured once the controller runs.

## 2. Architecture

```
speed error (rad/s), error rate (rad/s^2)
    |
    v
normalizeFuzzyInputs           divides by the scaling constants and clips to -1..1
    |
    v
WindTurbinePitchController     the FIS with its nine rules
    |
    v
scalePitchRateOutput           multiplies by the pitch-rate scale
    |
    v
pitch-rate command (deg/s) --> updatePitchActuator
```

| | Name in the FIS | Range | Words |
|---|---|---|---|
| Input 1 | `speed_error_norm` | -1 to 1 | Negative, Zero, Positive |
| Input 2 | `error_rate_norm` | -1 to 1 | Falling, Stable, Rising |
| Output | `pitch_rate_command_norm` | -1 to 1 | DecreaseFast, Decrease, Hold, Increase, IncreaseFast |

The output names have no spaces, because rules written as text are split at spaces.

### Input 1: rotor speed error

*Speed error = actual rotor speed − rated rotor speed*, both on the slow shaft and in rad/s, as in the [turbine model](../engineering/turbine_model.md). Rated speed is 12.1 rpm. **Positive means too fast.**

### Input 2: change of the speed error

The same speed error can call for different reactions. A rotor that is too fast but already slowing down needs less correction than one that is still speeding up. The second input provides this information. **Rising** means that the error grows towards "too fast".

A falling error is not always good news. If the rotor is already too *slow*, a falling error means that it is slowing down even more.

[Scaling and normalisation](scaling_and_normalization.md) explains how the change of the error differs from the acceleration of the rotor.

### Output: pitch-rate command

The output says how fast the blades should turn, not which angle they should have. **Positive increases the pitch angle**, which is the convention of the [pitch actuator](../engineering/pitch_actuator_model.md).

A rate suits a fuzzy system well. The angle that balances the wind depends on the wind speed: 3.60° at 12 m/s, but 17.35° at 20 m/s. Rules for angles would need to know the wind. Rules for rates only need to know "faster" or "slower", and "Hold" keeps whatever angle has been reached.

### Does more pitch really lower the power?

The meaning of the output depends on this, so it was checked with the turbine model from 12 to 25 m/s, at 90 to 110 % of rated speed and for all pitch angles up to 30°:

- **Near the angle that balances the wind: yes, always.** One more degree lowers the power by 317 kW at 12 m/s and by 1,834 kW at 25 m/s.
- **Far below that angle, in strong wind: no.** The blades are then *stalled*: the airflow no longer follows their surface. A little more pitch restores the flow and first *raises* the power. At 18 m/s, this happens below 5.5°, while the balancing angle is 14.8°.

The reversal always lies at least 7.4° below the balancing angle, so normal operation should stay away from it. It could matter after a very strong gust that starts at a small pitch angle. The closed-loop experiments need to watch for this.

To repeat the check, run `experiments/fuzzy_system_design/runPitchDirectionCheck.m`.

## 3. Inference settings

| Step | Setting | What it does |
|---|---|---|
| AND | Minimum | A rule with two conditions is only as true as its weaker condition |
| OR | Maximum | One strong condition is enough. The rules use only AND |
| Implication | Minimum | Cuts the output shape of a rule at the height to which the rule is true |
| Aggregation | Maximum | Places the cut shapes of all rules on top of each other |
| Defuzzification | Centroid | Returns the balance point of the combined shape |

These are the classic Mamdani settings. They were chosen because they are easy to follow by hand.

**Why centroid?** Imagine the combined shape cut out of cardboard. The centroid is the point where it balances on a finger. Every active rule pulls on this point, so the command changes smoothly when the wind changes. Methods that only use the highest part of the shape ignore the weaker rules and can jump, which would wear the pitch mechanism.

**The price of centroid:** the balance point can never reach the edge of the shape. Even if "Increase Fast" is completely true, the output is about 0.79 and not 1. [Scaling and normalisation](scaling_and_normalization.md) shows what this means in degrees per second.

## 4. MATLAB files

| File | Purpose | Needs the toolbox |
|---|---|---|
| `config/fuzzyConfig.m` | All design values: names, ranges, membership functions, rules, inference settings, scaling | No |
| `src/fis/validateFuzzyConfiguration.m` | Stops with a clear message when a design value cannot work, for example when a gap would leave a value without any word | No |
| `src/fis/createPitchFIS.m` | Builds the FIS object from the configuration | Yes |
| `src/fis/addPitchRules.m` | Turns the rule matrix into rules. `createPitchFIS` calls it | Yes |
| `src/fis/normalizeFuzzyInputs.m` | Converts physical inputs to the range from -1 to 1 | No |
| `src/fis/scalePitchRateOutput.m` | Converts the output to degrees per second | No |

`fuzzyConfig.m` is in `config` and not in `src/fis`, because all settings of this project are kept there.

```matlab
startup
config = fuzzyConfig();
fis = createPitchFIS(config);
disp(fis)                       % 2 inputs, 1 output, 9 rules

[errorNorm, rateNorm] = normalizeFuzzyInputs(config, 0.0314, 0.0126);   % rad/s, rad/s^2
commandNorm = evalfis(fis, [errorNorm, rateNorm]);
pitchRateDeg = scalePitchRateOutput(config, commandNorm)                % about 2.5 deg/s
```

### Why scaling is kept outside the FIS

- The FIS stays the same for another turbine. Only the scaling constants change.
- Tuning is easier. "React more strongly to the trend" is one number, not nine corner points.
- Each part can be tested alone, and the scaling needs no toolbox.

### Why the rules were developed separately

Words and rules are different decisions. The membership functions define the *vocabulary*, and the rules define the *behaviour*. If both were written at once, a wrong reaction could come from either. The vocabulary could be checked completely by itself: full coverage, overlap, symmetry and scaling. The rules can only be judged with a finished vocabulary, and finally only in the closed loop.

## 5. Tests

| Test file | Checks |
|---|---|
| `tests/unit/FuzzyConfigurationTest.m` | Design values, and rejection of values that cannot work |
| `tests/unit/FuzzyScalingTest.m` | Normalisation, clipping, output scaling, rejection of NaN and Inf |
| `tests/unit/PitchFISTest.m` | Structure, inference settings, coverage, overlap and symmetry |
| `tests/unit/FuzzyRuleBaseTest.m` | All nine rules, their decisions, the whole input range, and a comparison with a calculation by hand |
| `tests/integration/FuzzyActuatorInterfaceTest.m` | Units and signs from a speed error, through the rules and the actuator, to the turbine power |

Without Fuzzy Logic Toolbox, MATLAB skips every test that needs the FIS and reports it as *incomplete*. The tests for configuration and scaling run without it.

## 6. How the FIS will connect to Simulink

**The closed-loop model has not been built.** This is the plan:

| Step | Simulink |
|---|---|
| Speed error | Sum block: measured rotor speed − rated speed |
| Error rate | The filtered measurement and its change, calculated as in the MATLAB version |
| Normalisation | One Gain block per input with `1/config.scaling.maxSpeedError` and `1/config.scaling.maxSpeedErrorRate`, each followed by a Saturation block from -1 to 1 |
| Join the inputs | Mux block. **The order matters:** speed error first, then error rate |
| Fuzzy system | **Fuzzy Logic Controller** block |
| Output scaling | Gain block with `config.scaling.pitchRateScaleDeg` |
| Pitch actuator | The Simulink version of the actuator, or a MATLAB Function block that calls `updatePitchActuator`. It applies the limits and the lag |

**Loading the FIS:** create the object in the MATLAB workspace before the simulation, and enter the variable name in the *FIS name* field of the block:

```matlab
fis = createPitchFIS();         % then enter fis as the FIS name
```

The model then uses exactly the same system as the MATLAB code, and there is no second copy in a `.fis` file that could become outdated. The block has one input port for the vector of both inputs and one output port.

**Signals to record:**

- *Turbine:* wind speed, rotor speed, aerodynamic torque and electrical power
- *Controller inputs:* speed error and error rate, both physical and normalised. This shows how often they are clipped
- *Controller output:* the normalised command and the requested pitch rate
- *Actuator:* actual pitch rate, pitch angle and both limit indicators

These are the signals that the MATLAB simulation will record too, so that a test can compare both versions.

## 7. Assumptions and limitations

- **No closed loop.** Whether these design values and rules lead to good control is unknown. The [control surface analysis](fuzzy_control_surface_analysis.md) lists the expected weaknesses.
- **All values are first estimates.** None was optimised, and none is an NREL value.
- **Symmetric words, lopsided rules.** Too fast and too slow are described in the same way, but the rules react more strongly to too fast, because it is more dangerous.
- **One design for all wind speeds.** One degree of pitch has almost six times more effect at 25 m/s than at 12 m/s. The system does not know the wind speed, so it may react too weakly in one case or too strongly in the other.
- **"Zero" has no flat part.** Even a tiny error is slightly "Positive" or "Negative". This keeps the reaction smooth, but noise will reach the output.
- **No noise handling.** The trend input amplifies noise. The planned speed filter (P-04 in the [assumptions](../engineering/assumptions.md)) must come before it.

## 8. What remains

1. Connect the fuzzy system with the turbine, the actuator and the wind in a closed loop.
2. Check the weaknesses from the [control surface analysis](fuzzy_control_surface_analysis.md), above all the reaction in strong wind and after a gust.
3. Tune the scaling or the rules only where the closed loop shows a problem.
