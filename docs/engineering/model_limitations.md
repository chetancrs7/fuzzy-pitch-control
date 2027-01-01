# Model limitations

This model is suitable for studying how pitch controllers regulate rotor speed above rated wind speed. It is not a replacement for a detailed simulation such as OpenFAST.

## 1. What matters most for pitch control

These four limitations can change the conclusions about a controller.

### Pitch reacts more weakly than in the NREL report

The *steady* pitch angles agree well with the report, but the *slope* does not. The table shows how much the power changes per degree of pitch:

| Wind speed | This model | NREL report | Ratio |
|---|---|---|---|
| 12 m/s | -0.31 MW/° | -0.76 MW/° | 0.41 |
| 16 m/s | -0.92 MW/° | -1.23 MW/° | 0.75 |
| 25 m/s | -1.82 MW/° | -2.19 MW/° | 0.83 |

The main reason is that the two values describe different things. The report calculated the slope with a *frozen wake* (p. 23): the airflow behind the rotor does not have time to adapt, as after a very quick pitch change. The table in this model describes the state after the airflow *has* adapted. A real rotor lies between the two, starting near the first and moving towards the second.

**Consequence:** controller settings from the report cannot be copied into this model without checking, and settings tuned here may be too strong for a real turbine, especially just above rated wind speed.

### Airflow adapts instantly

The torque follows every change of wind or pitch without delay. In reality the airflow through a large rotor needs several seconds to settle, and torque briefly overshoots after a quick pitch change. This model has no such overshoot.

In a simulated gust from 14 to 16 m/s, the captured power therefore jumps from 5.3 to 8.0 MW within one instant. The rotor speed is less affected, because the heavy rotor smooths such peaks.

### Generator torque is constant

NREL's baseline controller holds power constant instead, which makes the rotor speed harder to control. Constant torque also makes no sense far below rated speed: in weak wind the model brakes the rotor until the simulation stops at the edge of the table. **Use the model only near and above rated wind speed.**

### One wind speed for the whole rotor

Real wind differs between the top and bottom of a 126 m rotor, and gusts often hit only part of it. Applying the full variation of a wind measured at one point to the entire rotor exaggerates its effect. Turbulent wind is therefore averaged over the rotor disc before it reaches the model. [Wind disturbances](wind_disturbance_modelling.md) explains the method and what it leaves out.

## 2. Aerodynamics

- **Source of the table:** it was calculated with CCBlade for rigid blades in steady wind. The report used FAST with AeroDyn v12.58 for its values.
- **Peak power coefficient:** 0.466 in the table and 0.482 in the report. The report used a wind speed of 8 m/s and the table 11.4 m/s, and the codes differ. How much each difference contributes has not been studied.
- **Rated point:** at 11.4 m/s the model captures 5.22 MW instead of 5.30 MW, which is 1.4 % too little. It reaches rated power at 11.46 m/s. No parameter was adjusted to hide this. Between 11.4 and 11.46 m/s, no pitch angle can hold rated speed.
- **High wind:** the steady pitch angle is up to 0.45° below the report near 25 m/s.
- **Limited range:** there are no data beyond a pitch angle of 30° or a tip-speed ratio outside 2 to 14.5. Starting and stopping the turbine cannot be simulated.
- **Not included:** wind that changes with height, wind from the side, shadow of the tower, and *dynamic stall*, which is the delayed loss of lift after quick changes.

## 3. Drivetrain and generator

- **Rigid shaft:** rotor and generator always turn at an exact ratio of 1:97. The report gives a shaft twisting frequency of 0.62 Hz (Table 9-1, p. 30). NREL's pitch controller is designed for 0.6 rad/s, or about 0.1 Hz, which is six times slower. The simplification is therefore reasonable for speed control, but the model cannot show loads or vibrations in the shaft.
- **No friction losses** in the gearbox, as in the report.
- **Ideal generator:** it delivers the requested torque instantly with a constant efficiency.

## 4. Structure

- **Rigid blades:** real blades bend by several metres, which changes the airflow and absorbs some energy.
- **No tower movement:** the report gives a tower swaying frequency of 0.32 Hz. Pitching the blades changes the push of the wind on the tower, so pitch control can make a real tower sway more. **This model cannot show whether a controller does that.**
- **No floating platform or waves.** The land-based version is modelled.

## 5. Numerical solution

- `ode45` controls its error only approximately. A test repeats a simulation with ten times smaller steps, and the rotor speed changes by less than 0.001 rpm.
- Exact wind steps are not smooth, so the solver needs many small steps around them. The result is still accurate.
- Changes in the wind much shorter than 0.1 s could be missed.
- The closed loop uses its own fixed-step calculation, because a controller works at fixed moments. [Simulation validation](simulation_validation.md) shows its accuracy.

## 6. Comparison with OpenFAST

| | This model | OpenFAST |
|---|---|---|
| States | 1, the rotor speed | Dozens, for blades, tower, shaft and airflow |
| Aerodynamics | Steady table for the whole rotor | Calculated along each blade at every step |
| Wind | One speed for the rotor | A field that varies in space and time |
| Structure | Rigid | Flexible blades and tower |
| Results | Speed, torque and power | Also loads, bending and vibration |
| Best use | Understanding, comparing and tuning controllers | Checking a finished controller |

A controller that works in this model has passed a first test. It has not been shown to work on a real turbine.
