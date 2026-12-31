# Turbine parameters

This is the complete list of numbers used by the turbine model. In the code, source values are in `config/turbineConfig.m`, and derived values are calculated in `src/turbine/getTurbineParameters.m`.

| Label | Meaning |
|---|---|
| **Verified** | Copied from the original NREL report and checked against it |
| **Derived** | Calculated from verified values |
| **Assumed** | A modelling choice that the report does not prescribe |

**Main source:** J. Jonkman, S. Butterfield, W. Musial and G. Scott, *Definition of a 5-MW Reference Wind Turbine for Offshore System Development*, NREL/TP-500-38060, 2009, <https://docs.nlr.gov/docs/fy09osti/38060.pdf>. Page numbers are the printed ones.

*Low-speed shaft* (LSS) is the rotor side of the gearbox, and *high-speed shaft* (HSS) is the generator side.

## 1. Verified reference values

### Rated operating point

| Parameter | Value | Unit | Source | Meaning and use |
|---|---|---|---|---|
| Rated electrical power | 5 | MW | Table 1-1, p. 2 | Output that the turbine is designed for. Used to check the model |
| Rated mechanical power | 5.296610 | MW | Table 7-2, p. 27 | Power on the shaft before generator losses. Used to check the model |
| Rated rotor speed (LSS) | 12.1 | rpm | Table 1-1, p. 2 | Speed that a controller must hold. Default initial speed |
| Rated generator speed (HSS) | 1173.7 | rpm | Table 5-1, p. 14 | Only used to check the gearbox ratio |
| Rated generator torque (HSS) | 43,093.55 | N·m | Table 7-2, p. 27 | Brakes the rotor, after conversion to the LSS |

### Operating range

| Parameter | Value | Unit | Source | Meaning and use |
|---|---|---|---|---|
| Cut-in wind speed | 3 | m/s | Table 1-1, p. 2 | Below it the turbine stands still. Only used to check the configuration |
| Rated wind speed | 11.4 | m/s | Table 1-1, p. 2 | Above it the power must be limited. Start of the region studied here |
| Cut-out wind speed | 25 | m/s | Table 1-1, p. 2 | Above it the turbine shuts down. End of the region studied here |
| Minimum pitch angle | 0 | ° | Table 7-2, p. 27 | Lower limit of the pitch input |
| Maximum pitch angle | 90 | ° | Table 7-2, p. 27 | Upper limit of the pitch input. The Cp table ends earlier, at 30° |
| Maximum pitch rate | 8 | °/s | Table 7-2, p. 27 | **Not used yet.** Belongs to the pitch actuator, so it is not in the configuration |

### Rotor and air

| Parameter | Value | Unit | Source | Meaning and use |
|---|---|---|---|---|
| Rotor diameter | 126 | m | Table 1-1, p. 2 | Stored as a radius of 63 m. Used for tip-speed ratio and torque |
| Precone angle | 2.5 | ° | Table 1-1, p. 2 | Forward lean of the blades. Reduces swept area and blade inertia slightly |
| Number of blades | 3 | - | Table 1-1, p. 2 | Used for the rotor inertia |
| Air density | 1.225 | kg/m³ | Appendix B, p. 44 | Mass of the moving air. Value used in NREL's own simulation input |
| Hub diameter | 3 | m | Table 1-1, p. 2 | Stored as a radius of 1.5 m. Distance from the shaft to the blade root |
| Blade mass | 17,740 | kg | Table 2-2, p. 6 | Used to move the blade inertia to the shaft |
| First mass moment of a blade | 363,231 | kg·m | Table 2-2, p. 6 | Mass multiplied by its distance from the root. Same use |
| Second mass moment of a blade | 11,776,047 | kg·m² | Table 2-2, p. 6 | Blade inertia about its root. Largest part of the rotor inertia |
| Hub inertia (LSS) | 115,926 | kg·m² | Table 4-1, p. 13 | Part of the rotor inertia |

### Drivetrain

| Parameter | Value | Unit | Source | Meaning and use |
|---|---|---|---|---|
| Gearbox ratio | 97 | - | Table 5-1, p. 14 | Generator speed divided by rotor speed. Converts torque and inertia |
| Generator inertia (HSS) | 534.116 | kg·m² | Table 5-1, p. 14 | Resistance of the generator to speed changes |
| Generator efficiency | 0.944 | - | Table 5-1, p. 14 | Electrical power divided by mechanical power |

### Power coefficient

| Parameter | Value | Source | Meaning and use |
|---|---|---|---|
| Cp table | 26 × 36 values, highest 0.4659 at λ = 7.5 and 0° | ROSCO, see [the data folder](../../data/raw/nrel5mw/README.md) | Used for all aerodynamics |
| Peak Cp in the report | 0.482 at λ = 7.55 and 0° | p. 19 | Only used for comparison |

The table comes from a different source than the other values: it was calculated by NREL's ROSCO project, not taken from the report. Its peak is 3.3 % lower. [Model limitations](model_limitations.md) explains why.

## 2. Derived values

| Parameter | Value | Unit | Calculation |
|---|---|---|---|
| Swept area | 12,445.3 | m² | π (63 cos 2.5°)² |
| Rated rotor speed | 1.26711 | rad/s | 12.1 × 2π / 60 |
| Generator torque on the LSS | 4,180,074 | N·m | 97 × 43,093.55 |
| Rotor inertia | 38,759,226 | kg·m² | 3 (J<sub>root</sub> + 2 r S + r² m) cos² 2.5° + J<sub>hub</sub> |
| Total inertia on the LSS | 43,784,724 | kg·m² | Rotor inertia + 97² × 534.116 |

In the rotor inertia, r is the hub radius, m the blade mass, and S and J<sub>root</sub> are its first and second mass moments.

## 3. Assumed values

| Parameter | Value | Unit | Reason |
|---|---|---|---|
| Speed-dependent loss B | 0 | N·m·s/rad | The report specifies a gearbox without friction losses (p. 14) |
| Generator torque above rated | Constant | - | Simplest choice. The NREL baseline controller holds power constant instead |

The report also lists a drive-shaft damping of 6,215,000 N·m/(rad/s). **This is not B.** It damps the twisting between rotor and generator, which this rigid model does not have. Using it as B would add a braking torque larger than the generator's.

## 4. Numerical settings

These describe the calculation and not the turbine.

| Setting | Value | Reason |
|---|---|---|
| Relative tolerance | 1e-6 | Far below any effect of interest |
| Absolute tolerance | 1e-8 rad/s | About 1e-7 rpm |
| Largest solver step | 0.1 s | Short wind changes are not skipped |
| Output time step | 0.1 s | Smooth plots |
| Table interpolation | Modified Akima | Smooth, without the overshoot of a spline |

## 5. Independent checks

The report contains some results that depend on several of these values. Agreement shows that the values were copied and combined correctly. Every check is an automated test.

| Check | This project | NREL report |
|---|---|---|
| Swept area | 12,445.3 m² | 12,445.3 m² (p. 3) |
| 12.1 rpm × 97 | 1173.7 rpm | 1173.7 rpm |
| Generator inertia on the LSS | 5,025,497 kg·m² | 5,025,500 kg·m² (p. 14) |
| Generator torque × rated speed | 5.29661 MW | 5.296610 MW |
| Total inertia, calculated back from the published controller gain (equation 7-14, p. 22) | 43,784,724 kg·m² | 43,786,060 kg·m² |

## 6. Unresolved

| Parameter | Problem | What is needed |
|---|---|---|
| Pitch actuator response time | The report's main model has no actuator dynamics. Its second model uses 30 Hz, chosen to have no noticeable effect (p. 26) | A cited value for a turbine of this size, before the actuator is built |
| Speed-dependent losses | The report assumes none, but a real drivetrain has some | A sensitivity study with small values of B |
