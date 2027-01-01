# Engineering assumptions

Every model leaves something out. This document records what this project leaves out or takes for granted, so that results are not read as more than they are.

Each entry has one of these labels:

| Label | Meaning |
|---|---|
| **Decided** | A scope or design choice. It needs a reason, not a measurement |
| **To verify** | Depends on numbers that have not been sourced or checked yet |
| **Proposed** | A suggested default, to be confirmed in the milestone that needs it |
| **Verified** | Checked, with a link to the evidence |
| **Rejected** | No longer used. The entry says what replaced it |

## 1. Scope and approach

| ID | Assumption | Label | Reason and consequence |
|---|---|---|---|
| A-01 | The project initially covers only the above-rated operating region | Decided | This is where pitch control limits speed and power. Results say nothing about lower wind speeds |
| A-02 | The NREL 5-MW turbine is the reference model | Decided | It is publicly documented and widely used in research. It is a design on paper, not a measured machine, so agreement with it is not validation against real operating data |
| A-03 | The first implementation is a reduced-order model, not a full aeroelastic simulation | Decided | It is fast and easy to understand. It cannot show structural loads, blade bending or tower movement |
| A-04 | OpenFAST integration is an optional advanced extension | Decided | It adds considerable integration work and is not needed to compare the controllers |
| A-05 | The initial controller uses Type-1 Mamdani fuzzy inference | Decided | Its rules and output sets can be read and explained |
| A-06 | The fuzzy controller regulates blade pitch **rate** | Decided | Commanding "faster" or "slower" fits rules about error and trend, and allows any steady pitch angle |
| A-07 | The actuator model enforces the angle and rate limits | Decided | Limits belong to the hardware, so they apply equally to both controllers |
| A-08 | A PID controller is the baseline | Decided | Without a conventional reference, a fuzzy result cannot be judged |
| A-09 | Both controllers are evaluated under identical conditions | Decided | Wind, noise, plant, actuator, starting state and duration must all match, or the comparison is invalid |

## 2. Modelling assumptions to verify

| ID | Assumption | Label | How it was or will be checked |
|---|---|---|---|
| A-10 | One wind speed represents the whole rotor area | To verify | Real wind varies across a large rotor. Turbulence is therefore averaged over the rotor disc, which reduces its standard deviation by about a third at 18 m/s. Differences between the blades remain invisible. See [wind disturbances](wind_disturbance_modelling.md) |
| A-11 | The drivetrain is rigid, so rotor and generator speeds have a fixed ratio | **Verified** for speed control | Shaft twisting (0.62 Hz) is about six times faster than NREL's pitch control (0.1 Hz). See [model limitations](model_limitations.md) |
| A-12 | Aerodynamic torque follows wind and pitch changes immediately | To verify | Now used by the turbine model. Compare with a frozen-wake pitch response, because it makes pitch act more weakly than in the report. See [model limitations](model_limitations.md) |
| A-13 | A power coefficient table represents the rotor accurately enough | **Verified** for steady operation | Steady pitch angles agree with the report within 0.45° from 12 to 25 m/s. See [validation](../validation/turbine_model_validation.md) |
| A-14 | All three blades have the same pitch angle | **Verified** | The report specifies collective pitch (Table 1-1, p. 2) |
| A-15 | A first-order lag with limits represents the pitch actuator | To verify | The form is supported by a step response measured on a 400 kW turbine. The time constant of 0.3 s is taken from other turbines, and the closed loop settles with values from 0.2 to 0.45 s at 13 and 25 m/s. A value of 1.2 s makes the speed swing at 13 m/s. See [pitch actuator model](pitch_actuator_model.md) |
| A-16 | The chosen simulation time step does not affect the conclusions | **Verified** for both simulations | Turbine alone: steps ten times smaller change the rotor speed by less than 0.001 rpm. Closed loop: half the step changes it by 0.005 rpm. The rotor starts to swing only with steps of 0.3 s or more. See [simulation methodology](simulation_methodology.md) and [simulation validation](simulation_validation.md) |
| A-17 | The drivetrain has no speed-dependent losses | To verify | Follows the report, which specifies a gearbox without friction. Test the sensitivity to small losses |
| A-18 | More blade pitch lowers the power above rated wind speed | **Verified** near the steady pitch angle | Checked with the turbine model from 12 to 25 m/s. The direction reverses only when the blades are at least 7.4° below the angle that balances the wind. See [fuzzy system design](../controller_design/fuzzy_system_design.md) |
| A-19 | The fuzzy scaling constants of 10 % of rated speed, 0.05 rad/s² and 8°/s suit this turbine | To verify | First estimates from the behaviour of the turbine model. The closed loop settles with them from 12 to 25 m/s. With 10 % turbulence at 18 m/s, the rotor stays within 2 % of rated speed. Strong sensor noise exceeds the range of the trend most of the time, and the rotor turns 3 % too slowly. A search found scales with half the speed error in noise, but they react badly to a sensor filter and to large wind drops. See [scaling](../controller_design/scaling_and_normalization.md) and [fuzzy tuning by search](../controller_design/fuzzy_optimisation.md) |
| A-20 | Evenly spaced, symmetric membership functions describe the task well enough | To verify | Chosen for clarity. Other symmetric shapes improved the score in the tuning winds by 6 % and made the rotor swing with a sensor filter. Lopsided shapes have not been examined. See [membership functions](../controller_design/membership_functions.md) and [fuzzy tuning by search](../controller_design/fuzzy_optimisation.md) |
| A-21 | The nine fuzzy rules keep the closed loop stable at all above-rated wind speeds | To verify | The rotor settles in every test with constant wind and with sudden changes of 2 m/s from 12 to 25 m/s. This is evidence and not a proof. A sudden drop from 25 to 12 m/s stops the rotor. See [fuzzy controller integration](../controller_design/fuzzy_controller_integration.md) |
| A-22 | The controller receives the exact rotor speed without noise or delay | To verify | Still the basic setting. Noise, bias and a filter can be switched on, and they change the behaviour of both controllers clearly. A delay of the measurement itself is not modelled. See [sensor modelling](sensor_measurement_modelling.md) |
| A-23 | The fixed PID gains from `pidConfig` suit every above-rated wind speed | To verify | The calculated damping ratio is at least 0.41 from 12 to 25 m/s, and the rotor settles in every simulated case. With 10 % turbulence at 18 m/s, the rotor stays within 2 % of rated speed. With strong sensor noise, the command is at its limit for 64 % of the time. Gains from a search reduce this to 20 %, and they lower the damping ratio to 0.30. See [PID tuning](../controller_design/pid_tuning.md) and [PID tuning by search](../controller_design/pid_optimisation.md) |

## 3. Proposed defaults

These fill gaps in the project specification.

| ID | Proposal | Label | Reason |
|---|---|---|---|
| P-01 | Integrate the fuzzy pitch rate into an angle command, with anti-windup | **Rejected** | Replaced by an actuator that accepts a pitch rate and does the integration itself. It moves in the same way, but no angle command can run beyond the limits. See [pitch actuator model](pitch_actuator_model.md) |
| P-02 | Hold generator torque constant above rated speed | Decided | Power then follows rotor speed, so power error reflects controller quality. Constant-power control, which NREL uses, would hide it. See [turbine model](turbine_model.md) |
| P-03 | Add a gain-scheduled PI controller as the main baseline, alongside a fixed-gain PID | Proposed | The fixed-gain PID exists. Pitch has 5.9 times more effect at 25 m/s than at 12 m/s, so its gains are a compromise. Gain scheduling allows for that and would be a stronger opponent for the fuzzy controller. See [PID tuning](../controller_design/pid_tuning.md) |
| P-04 | Give both controllers the same speed measurement filter | Decided | The filter belongs to the sensor, so both controllers always get the same one. It is off unless an experiment switches it on, with the 0.25 Hz of the NREL report. The PID controller keeps its own derivative filter of 0.1 s, which is part of its design. The best filter time is open. See [sensor modelling](sensor_measurement_modelling.md) |
| P-05 | Start with the nine rules from the project specification, then measure whether they hold the rotor slightly below rated speed | **Verified** in simulation | The rotor turns too slowly on average when the wind swings: by 0.14, 0.31 and 0.73 % for swings of ±0.5, ±1 and ±2 m/s around 18 m/s. In constant wind it returns to rated speed. Whether this margin is wanted is still to be decided. See [fuzzy controller integration](../controller_design/fuzzy_controller_integration.md) |
| P-06 | Give both controllers a comparable tuning effort before comparing them | Partly done | Both controllers went through the same kind of search, with the same goal and the same winds. Two differences remain: only the PID search required a minimum damping, and the nine fuzzy rules are still the first hypothesis. The [comparison](../validation/controller_comparison_methodology.md) therefore rates the original and the tuned versions separately |
| P-07 | Use the original parameters of both controllers as the default, and the tuned ones only on request | Decided | The tuned versions are better with a noisy sensor. The tuned PID controller is slightly worse with an exact sensor, and the tuned fuzzy controller swings with a sensor filter |
| P-08 | Repeat the fuzzy search with a sensor filter and a large wind drop among the tuning winds, and with new validation winds | Proposed | The first search could not see these weaknesses. The [evaluation](../../reports/experiment_reports/performance_evaluation.md) shows that they decide the comparison as soon as the sensor is noisy. Winds and seeds of the earlier milestones are known now |

## 4. Physical parameters

The turbine model uses sourced values only. [Turbine parameters](turbine_parameters.md) lists each one with its unit, source and label.

The pitch actuator adds one assumed value, its time constant. The [pitch actuator model](pitch_actuator_model.md) explains the choice.

The fuzzy system adds no physical parameters. Its scaling constants and membership functions are design values.

## 5. Keeping this document current

- When an assumption is checked, replace its label with **Verified**, say for which conditions, and link to the evidence.
- When one turns out to be wrong, keep the entry, mark it **Rejected** and say what replaced it.
- When code depends on a new assumption, add it here in the same pull request.
