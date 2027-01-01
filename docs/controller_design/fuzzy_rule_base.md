# Fuzzy rule base

The rules are the behaviour of the fuzzy controller. The [membership functions](membership_functions.md) define what "too fast" means, and the rules define what to do about it.

> **The rules are a first engineering hypothesis, not a proven controller.** Each rule does what it is meant to do. Together, the nine rules settle the simulated turbine in every tested case with moderate wind changes, but that is no proof of stability. [Fuzzy controller integration](fuzzy_controller_integration.md) shows the results and the weaknesses.

## 1. Purpose

Above rated wind speed, the turbine must turn its blades to keep the rotor near 12.1 rpm. The rules decide how fast to turn them, from two observations:

| | Name in the FIS | Words |
|---|---|---|
| **Speed error**: rotor speed − rated speed | `speed_error_norm` | Negative (too slow), Zero, Positive (too fast) |
| **Error rate**: how the error changes | `error_rate_norm` | Falling, Stable, Rising |
| **Output**: pitch-rate command | `pitch_rate_command_norm` | DecreaseFast, Decrease, Hold, Increase, IncreaseFast |

## 2. Rule matrix

| | Falling | Stable | Rising |
|---|---|---|---|
| **Negative** (too slow) | Decrease | Decrease | Hold |
| **Zero** (rated speed) | Hold | Hold | Increase |
| **Positive** (too fast) | Increase | IncreaseFast | IncreaseFast |

Each cell is one rule, for example: *IF the speed error is Positive AND it is Rising THEN IncreaseFast.*

All nine rules have a weight of 1 and use AND. There is one rule for each combination, so no situation is left without an answer and no two rules contradict each other directly.

**`DecreaseFast` is not used by any rule.** This is cautious, because opening the blades quickly lets in a lot of power within a short time. The word stays in the system for later tuning.

## 3. Why pitch controls the power

A blade works like an aircraft wing: air flowing around it creates lift, and lift turns the rotor. The angle at which the air meets the blade decides how much lift there is.

- **Increasing the pitch** turns the blade's front edge into the oncoming air. The angle to the air gets smaller, lift falls, and the rotor captures less power.
- **Decreasing the pitch** does the opposite.

The generator brakes the rotor with a constant torque. If the wind delivers more torque than that, the rotor speeds up. If it delivers less, the rotor slows down. The rules therefore steer the balance between the two. In the turbine model, one more degree lowers the power by 317 kW at 12 m/s and by 1,834 kW at 25 m/s.

**"Generally" has an exception.** In strong wind, blades that are at least 7.4° below their balancing angle are stalled, and a little more pitch first *raises* the power. See [fuzzy system design](fuzzy_system_design.md).

## 4. The nine rules

### Rotor too slow

| | 1. Negative, Falling → **Decrease** | 2. Negative, Stable → **Decrease** | 3. Negative, Rising → **Hold** |
|---|---|---|---|
| What happens | Below rated speed and still slowing down | Below rated speed, and nothing changes | Below rated speed, but recovering |
| What is needed | Stop the loss of speed, then recover | Bring the speed back up | Let the recovery continue |
| Why this command | More power is needed. The gradual command limits the risk of overshooting later | The wind and generator torque are balanced at the wrong speed. Only a pitch change can end this | The blades already catch enough wind. Opening them further would cause an overshoot |
| Opposite action | Increasing the pitch would slow the rotor further, and power would keep falling | The rotor would become even slower | Increasing the pitch could stop the recovery too early |

### Rotor at rated speed

| | 4. Zero, Falling → **Hold** | 5. Zero, Stable → **Hold** | 6. Zero, Rising → **Increase** |
|---|---|---|---|
| What happens | The speed is right, but falling | Everything is as it should be | The speed is right, but rising |
| What is needed | Watch, and react if a real error develops | Do nothing, and save the pitch mechanism | Act before the rotor becomes too fast |
| Why this command | A cautious choice: being slightly slow costs a little power, but is safe | Any movement would create an error | The blades need time to move, so waiting for an error would be too late |
| Opposite action | Increasing would strengthen the fall. *Decreasing*, however, would be a reasonable alternative, see below | Any constant movement would push the speed away from its target | Decreasing would add power to a rotor that is already accelerating |

### Rotor too fast

| | 7. Positive, Falling → **Increase** | 8. Positive, Stable → **IncreaseFast** | 9. Positive, Rising → **IncreaseFast** |
|---|---|---|---|
| What happens | Too fast, but slowing down | Too fast, and nothing changes | Too fast and still accelerating |
| What is needed | Finish the correction gently | Reduce the speed soon | Reduce the power as quickly as possible |
| Why this command | The rotor is still too fast, but the correction is already working | Without action the rotor stays too fast, which loads the turbine and generator | This is the most dangerous situation |
| Opposite action | Decreasing could stop the slowdown while the rotor is still too fast | The rotor would accelerate | The rotor could run away. A real turbine would trigger its emergency stop |

### The five key situations

| Situation | Reaction | Command where the words are fully true |
|---|---|---|
| Below the reference and decreasing | Open the blades gradually | −3.2°/s |
| Below the reference but increasing | Leave the blades alone | 0°/s |
| At the reference and stable | Leave the blades alone | 0°/s |
| Above the reference and increasing | Close the blades at the highest command | +6.3°/s |
| Above the reference but decreasing | Keep closing them, but more slowly | +3.2°/s |

### The matrix is not symmetric

Rows 1 and 3 are not mirror images. The mirror image of rule 8 (IncreaseFast) would be DecreaseFast, but rule 2 says Decrease. The mirror image of rule 6 (Increase) would be Decrease, but rule 4 says Hold.

The idea behind it is **safety**: a rotor that is too fast can damage the turbine, while a rotor that is slightly too slow only loses some power. The price is that the controller leans towards closing the blades. The [analysis](fuzzy_control_surface_analysis.md) measures this lean.

## 5. Results of all nine rules

Measured with `evalfis` by `experiments/fuzzy_rule_base/runRuleTableExperiment.m` in MATLAB R2026b.

**Where both words are fully true**, one rule decides alone. The inputs are −0.8, 0 or +0.8:

| Rule | Inputs | Expected | Strongest | Output | Pitch rate |
|---|---|---|---|---|---|
| 1. Negative, Falling | −0.8, −0.8 | Decrease | Decrease | −0.4000 | −3.20°/s |
| 2. Negative, Stable | −0.8, 0 | Decrease | Decrease | −0.4000 | −3.20°/s |
| 3. Negative, Rising | −0.8, +0.8 | Hold | Hold | 0.0000 | 0.00°/s |
| 4. Zero, Falling | 0, −0.8 | Hold | Hold | 0.0000 | 0.00°/s |
| 5. Zero, Stable | 0, 0 | Hold | Hold | 0.0000 | 0.00°/s |
| 6. Zero, Rising | 0, +0.8 | Increase | Increase | 0.4000 | +3.20°/s |
| 7. Positive, Falling | +0.8, −0.8 | Increase | Increase | 0.4000 | +3.20°/s |
| 8. Positive, Stable | +0.8, 0 | IncreaseFast | IncreaseFast | 0.7888 | +6.31°/s |
| 9. Positive, Rising | +0.8, +0.8 | IncreaseFast | IncreaseFast | 0.7888 | +6.31°/s |

**Where words overlap**, up to four rules act together. The inputs are −0.4, 0 or +0.4:

| Rule | Inputs | Strongest | Output | Pitch rate |
|---|---|---|---|---|
| 1. Negative, Falling | −0.4, −0.4 | Decrease | −0.2546 | −2.04°/s |
| 2. Negative, Stable | −0.4, 0 | Decrease | −0.2546 | −2.04°/s |
| 3. Negative, Rising | −0.4, +0.4 | Hold | 0.0000 | 0.00°/s |
| 4. Zero, Falling | 0, −0.4 | Hold | 0.0000 | 0.00°/s |
| 5. Zero, Stable | 0, 0 | Hold | 0.0000 | 0.00°/s |
| 6. Zero, Rising | 0, +0.4 | Increase | 0.2546 | +2.04°/s |
| 7. Positive, Falling | +0.4, −0.4 | Increase | 0.3522 | +2.82°/s |
| 8. Positive, Stable | +0.4, 0 | IncreaseFast | 0.4506 | +3.60°/s |
| 9. Positive, Rising | +0.4, +0.4 | IncreaseFast | 0.4467 | +3.57°/s |

**Why the numbers do not match the middle of the words.** In the second table, "Increase Fast" is the strongest command, but 0.45 is closer to the centre of "Increase". The weaker rules, which say Hold or Increase, pull the balance point towards themselves. That is intended: the reaction should be milder when the situation is less clear. Even alone, "Increase Fast" gives 0.79 and not 0.9, because its shape has a slope on the left. [The inference process](fuzzy_inference_process.md) shows the calculation.

## 6. Engineering assumptions

- More pitch means less power. Verified with the turbine model near the balancing angle (A-18 in the [assumptions](../engineering/assumptions.md)).
- Too fast is worse than too slow, which justifies the lopsided matrix.
- Speed error and trend are enough. The rules do not know the wind speed or the pitch angle.
- The trend arrives without much noise. With a noisy sensor, this is wrong, as [sensor modelling](../engineering/sensor_measurement_modelling.md) shows.
- All rules are equally important.

## 7. Known limitations

- **Stability is not proven.** With an actuator that is four times slower than assumed, the rotor speed keeps swinging at 13 m/s.
- **The controller leans towards slower rotation**, because the matrix is not symmetric.
- **There is little damping when the rotor is slowing down** (rules 1, 2 and 4). In the closed loop, rule 4 causes an undershoot after gusts and a small ripple.
- **The rules do not know when opening the blades stops helping.** After an extreme drop of the wind, they open the blades until the airflow stalls.
- **The same reaction at every wind speed**, although pitch has almost six times more effect at 25 m/s than at 12 m/s.
- **No rule knows the actuator.** The actuator still limits the rate and the angle.

The [control surface analysis](fuzzy_control_surface_analysis.md) and [fuzzy controller integration](fuzzy_controller_integration.md) explain them with numbers.

## 8. Changing a rule

1. Change the entry in `config.rules.commands` in `config/fuzzyConfig.m`. The rows and columns are labelled.
2. Run `validateFuzzyConfiguration(fuzzyConfig())`. It rejects unknown words, missing entries and unusable weights.
3. Change the same rule in `tests/unit/FuzzyRuleBaseTest.m`. The intended design is written there a second time on purpose, so that an accidental change is noticed.
4. Run `experiments/fuzzy_rule_base/runAllRuleBaseExperiments.m` and update the numbers and figures in these documents.

`createPitchFIS` adds the rules through `src/fis/addPitchRules.m`, so no code has to change.
