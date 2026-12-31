# Engineering assumptions

Every model leaves something out. This document records what this project leaves out or takes for granted, so that results are not read as more than they are.

Each entry has one of these labels:

| Label | Meaning |
|---|---|
| **Decided** | A scope or design choice. It needs a reason, not a measurement |
| **To verify** | Depends on numbers that have not been sourced or checked yet |
| **Proposed** | A suggested default, to be confirmed in the milestone that needs it |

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

| ID | Assumption | Label | How it will be checked |
|---|---|---|---|
| A-10 | One wind speed represents the whole rotor area | To verify | State the effect on turbulence results. Real wind varies across a large rotor |
| A-11 | The drivetrain is rigid, so rotor and generator speeds have a fixed ratio | To verify | Compare the time scales of drivetrain twisting and speed control |
| A-12 | Aerodynamic torque follows wind and pitch changes immediately | To verify | Compare the time scales of airflow changes and the pitch actuator |
| A-13 | A power coefficient table or fitted curve represents the rotor accurately enough | To verify | Compare the model's steady pitch angles with the published reference values |
| A-14 | All three blades have the same pitch angle | To verify | Confirm that the reference controller also pitches the blades together |
| A-15 | A first-order lag with limits represents the pitch actuator | To verify | Source the lag from literature and test sensitivity to it |
| A-16 | The chosen simulation time step does not affect the conclusions | To verify | Repeat a run with a smaller step and compare the results |

## 3. Proposed defaults

These fill gaps in the project specification.

| ID | Proposal | Label | Reason |
|---|---|---|---|
| P-01 | Integrate the fuzzy pitch rate into an angle command, with anti-windup | Proposed | The actuator follows an angle. Without anti-windup the command could run far beyond the limits |
| P-02 | Hold generator torque constant above rated speed | Proposed | Power then follows rotor speed, so power error reflects controller quality. Constant-power control would hide it |
| P-03 | Add a gain-scheduled PI controller as the main baseline, alongside a fixed-gain PID | Proposed | Pitch has a stronger effect at higher wind speeds. Gain scheduling allows for that, so it is a stronger opponent for the fuzzy controller |
| P-04 | Give both controllers the same speed measurement filter | Proposed | Calculating a trend amplifies noise. Different filters would make the noise test unfair |
| P-05 | Start with the nine rules from the project specification, then measure whether they hold the rotor slightly below rated speed | Proposed | The draft rules lean towards increasing pitch. That may be a sensible safety margin, but it should be deliberate |

## 4. Physical parameters still to be sourced

**No numerical turbine parameter has been entered in the project yet.** Each one must be copied from a cited source, with its unit, when the module that needs it is built.

| Parameter group | Needed for | Label |
|---|---|---|
| Rated rotor speed, rated power, rated wind speed | Control targets and operating region | To verify |
| Rotor radius, air density | Aerodynamic power and torque | To verify |
| Power coefficient data | Aerodynamic power and torque | To verify |
| Rotor, hub and generator inertia, gearbox ratio | Rotor dynamics | To verify |
| Generator efficiency, drivetrain damping | Electrical power and losses | To verify |
| Pitch angle limits, maximum pitch rate, actuator lag | Pitch actuator | To verify |
| Steady-state pitch angle at each wind speed | Checking the finished model | To verify |

The intended primary source is: J. Jonkman, S. Butterfield, W. Musial and G. Scott, *Definition of a 5-MW Reference Wind Turbine for Offshore System Development*, NREL/TP-500-38060, 2009. Anything that the report does not contain needs its own citation.

## 5. Keeping this document current

- When an assumption is checked, replace its label with **Verified** and link to the evidence in `docs/validation`.
- When one turns out to be wrong, keep the entry, mark it **Rejected** and say what replaced it.
- When code depends on a new assumption, add it here in the same pull request.
