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
| A-10 | One wind speed represents the whole rotor area | To verify | State the effect on turbulence results. Real wind varies across a large rotor |
| A-11 | The drivetrain is rigid, so rotor and generator speeds have a fixed ratio | **Verified** for speed control | Shaft twisting (0.62 Hz) is about six times faster than NREL's pitch control (0.1 Hz). See [model limitations](model_limitations.md) |
| A-12 | Aerodynamic torque follows wind and pitch changes immediately | To verify | Now used by the turbine model. Compare with a frozen-wake pitch response, because it makes pitch act more weakly than in the report. See [model limitations](model_limitations.md) |
| A-13 | A power coefficient table represents the rotor accurately enough | **Verified** for steady operation | Steady pitch angles agree with the report within 0.45° from 12 to 25 m/s. See [validation](../validation/turbine_model_validation.md) |
| A-14 | All three blades have the same pitch angle | **Verified** | The report specifies collective pitch (Table 1-1, p. 2) |
| A-15 | A first-order lag with limits represents the pitch actuator | To verify | The form is supported by a step response measured on a 400 kW turbine. The time constant of 0.3 s is taken from other turbines, so test the closed loop with values between 0.2 and 0.45 s. See [pitch actuator model](pitch_actuator_model.md) |
| A-16 | The chosen simulation time step does not affect the conclusions | **Verified** for the turbine model | Steps ten times smaller change the rotor speed by less than 0.001 rpm. To be repeated for the closed loop |
| A-17 | The drivetrain has no speed-dependent losses | To verify | Follows the report, which specifies a gearbox without friction. Test the sensitivity to small losses |
| A-18 | More blade pitch lowers the power above rated wind speed | **Verified** near the steady pitch angle | Checked with the turbine model from 12 to 25 m/s. The direction reverses only when the blades are at least 7.4° below the angle that balances the wind. See [fuzzy system design](../controller_design/fuzzy_system_design.md) |
| A-19 | The fuzzy scaling constants of 10 % of rated speed, 0.05 rad/s² and 8°/s suit this turbine | To verify | First estimates from the behaviour of the turbine model. Test them in the closed loop, above all the output scale in strong wind. See [scaling](../controller_design/scaling_and_normalization.md) |
| A-20 | Evenly spaced, symmetric membership functions describe the task well enough | To verify | Chosen for clarity, not optimised. See [membership functions](../controller_design/membership_functions.md) |
| A-21 | The nine fuzzy rules keep the closed loop stable at all above-rated wind speeds | To verify | Each rule gives the intended command, but that does not prove stability. The reaction to small errors is up to nine times stronger than that of the NREL controller at 25 m/s, and a falling speed gets no early reaction. See [control surface analysis](../controller_design/fuzzy_control_surface_analysis.md) |

## 3. Proposed defaults

These fill gaps in the project specification.

| ID | Proposal | Label | Reason |
|---|---|---|---|
| P-01 | Integrate the fuzzy pitch rate into an angle command, with anti-windup | **Rejected** | Replaced by an actuator that accepts a pitch rate and does the integration itself. It moves in the same way, but no angle command can run beyond the limits. See [pitch actuator model](pitch_actuator_model.md) |
| P-02 | Hold generator torque constant above rated speed | Decided | Power then follows rotor speed, so power error reflects controller quality. Constant-power control, which NREL uses, would hide it. See [turbine model](turbine_model.md) |
| P-03 | Add a gain-scheduled PI controller as the main baseline, alongside a fixed-gain PID | Proposed | Pitch has a stronger effect at higher wind speeds. Gain scheduling allows for that, so it is a stronger opponent for the fuzzy controller |
| P-04 | Give both controllers the same speed measurement filter | Proposed | Calculating a trend amplifies noise. Different filters would make the noise test unfair |
| P-05 | Start with the nine rules from the project specification, then measure whether they hold the rotor slightly below rated speed | To verify | The nine rules are implemented. They react about twice as strongly to too fast as to too slow. For even speed swings of ±0.24 rpm, both reactions balance at 0.85 % below rated speed. The closed loop must confirm this. See [control surface analysis](../controller_design/fuzzy_control_surface_analysis.md) |

## 4. Physical parameters

The turbine model uses sourced values only. [Turbine parameters](turbine_parameters.md) lists each one with its unit, source and label.

The pitch actuator adds one assumed value, its time constant. The [pitch actuator model](pitch_actuator_model.md) explains the choice.

The fuzzy system adds no physical parameters. Its scaling constants and membership functions are design values.

## 5. Keeping this document current

- When an assumption is checked, replace its label with **Verified**, say for which conditions, and link to the evidence.
- When one turns out to be wrong, keep the entry, mark it **Rejected** and say what replaced it.
- When code depends on a new assumption, add it here in the same pull request.
