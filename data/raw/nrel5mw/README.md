# NREL 5-MW reference data

These files are inputs of the turbine model. Do not edit them: the model and its tests depend on their exact values.

| File | Content | Source |
|---|---|---|
| `Cp_Ct_Cq.NREL5MW.txt` | Power, thrust and torque coefficients for 36 pitch angles (-5° to 30°) and 26 tip-speed ratios (2 to 14.5) | ROSCO, unmodified copy |
| `ROSCO_LICENSE.txt` | Apache License 2.0, which applies to the file above | ROSCO |
| `steady_state_pitch.csv` | Steady pitch angle and pitch sensitivity for 15 wind speeds | NREL report, Table 7-1, p. 23 |

## Power coefficient table

- **Project:** ROSCO, NREL's Reference Open-Source Controller, <https://github.com/NatLabRockies/ROSCO>
- **Path:** `Examples/Test_Cases/NREL-5MW/Cp_Ct_Cq.NREL5MW.txt`
- **Commit:** `9d6c0a763abe7a9f9d8100f85fe9e5517de143ae`
- **Git blob:** `4324d3bbace49c0161ea2dc4f3dc6bac73eb09d3`. Check the local copy with `git hash-object`.
- **Origin:** the file header says that the ROSCO toolbox wrote it on 13 January 2022. The toolbox calculates such tables with CCBlade, a blade element momentum code, at the rated wind speed of 11.4 m/s.

The tip-speed ratio is based on the full rotor radius of 63 m, but the coefficients are based on the slightly smaller coned rotor. The file confirms this: its torque coefficients equal Cp divided by the tip-speed ratio, multiplied by 1/cos(2.5°).

## Steady-state pitch angles

The values were copied from J. Jonkman, S. Butterfield, W. Musial and G. Scott, *Definition of a 5-MW Reference Wind Turbine for Offshore System Development*, NREL/TP-500-38060, 2009, <https://docs.nlr.gov/docs/fy09osti/38060.pdf>.

| Column | Meaning | Unit |
|---|---|---|
| `windSpeed` | Steady, uniform wind speed | m/s |
| `rotorSpeedRpm` | Rotor speed | rpm |
| `pitchAngleDeg` | Pitch angle that produces rated mechanical power | ° |
| `pitchSensitivity` | Change of aerodynamic power with pitch angle, with a frozen wake | W/rad |

The model does not use these values. They only serve to check it.
