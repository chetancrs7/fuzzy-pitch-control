# Turbine model

This document explains the reduced-order turbine model: what it calculates, why, and how it works with the controllers.

**Status:** implemented in `src/turbine` and tested. In this document, the blade pitch angle is a prescribed input and nothing regulates the rotor speed. The [closed-loop architecture](../architecture/closed_loop_architecture.md) explains how a controller is added.

## 1. What the model represents

The model answers one question: **how does the rotor speed change when the wind or the blade pitch angle changes?**

*Reduced-order* means that it keeps only the behaviour that matters for this question. The real turbine has bending blades, a swaying tower and a twisting shaft. This model has a single state, the rotor speed, and treats everything else as rigid. [Model limitations](model_limitations.md) describes what is lost.

```
wind speed ----+
               v
pitch angle -> aerodynamics --torque--> rotor dynamics --> rotor speed
               ^                                               |
               +-----------------------------------------------+
```

The arrow back matters. The rotor speed affects the aerodynamic torque, which affects the rotor speed. This feedback exists in nature, even without a controller.

### Conventions

- **SI units** are used in all calculations: m, s, kg, rad, W and N·m. Degrees and rpm appear only in configuration, plots and printed text, and their names say so, for example `rotorSpeedRpm`.
- **Everything belongs to the low-speed shaft**, the side of the gearbox that turns with the rotor at about 12 rpm. The generator side turns 97 times faster. Its torque and inertia are converted once, in `getTurbineParameters`, and never used directly afterwards.
- **A larger pitch angle** turns the blades towards *feather*, where they catch less wind.

## 2. Tip-speed ratio

$$\lambda = \frac{\omega R}{v}$$

| Symbol | Meaning | Unit |
|---|---|---|
| λ | Tip-speed ratio | none |
| ω | Rotor angular velocity | rad/s |
| R | Rotor radius, 63 m | m |
| v | Wind speed | m/s |

**What it is:** how many times faster the blade tips move than the wind. At rated conditions the tips move at about 80 m/s in a wind of 11.4 m/s, so λ is about 7.

**Why it is needed:** a blade works like an aircraft wing, and the direction of the air it meets depends on both the wind and its own movement. Turbines of different sizes behave alike at the same λ, so aerodynamic data are given in terms of λ rather than speed.

**For the controller:** at a constant rotor speed, stronger wind means a lower λ. The rotor therefore works at a different point of its aerodynamic data at every wind speed.

Code: `calculateTipSpeedRatio.m`

## 3. Power coefficient

$$C_p(\lambda, \beta) = \frac{\text{power captured by the rotor}}{\text{power in the wind passing through the rotor area}}$$

**What it is:** the share of the wind's power that the rotor captures. It depends on the tip-speed ratio λ and the pitch angle β. No rotor can exceed 16/27, or about 0.593, which is called the *Betz limit*. A negative value means that the blades push the air like a fan and slow the rotor down.

**Why it is needed:** it contains all of the rotor's aerodynamics, and it is the only way in which pitch affects the model.

**For the controller:** this is the lever. Pitch control works by lowering Cp when the wind is too strong.

### Where the values come from

The report gives only the highest value of Cp, not the whole surface. The model therefore uses a **published table for the same turbine**, from NREL's reference controller project ROSCO. It was calculated from the blade geometry with CCBlade, a blade element momentum code. [The data folder](../../data/raw/nrel5mw/README.md) records its exact origin.

A textbook formula was not used. Such formulas are fitted to other turbines, and would need adjusting until they looked right.

Between the table points, the model uses *modified Akima* interpolation (`makima`). It gives smooth curves without the overshoot that a spline can add. Smoothness matters because the slope of this surface determines how strongly the rotor reacts to pitch.

Outside the table there are no data:

| Situation | What happens |
|---|---|
| Pitch angle outside -5° to 30° | Error |
| λ outside 2 to 14.5 in a single calculation | A finite placeholder is returned, with `isWithinTable = false` |
| λ outside 2 to 14.5 in a simulation | The simulation stops with a warning, and `isComplete` is false |

Code: `readPowerCoefficientTable.m`, `evaluatePowerCoefficient.m`

## 4. Aerodynamic power

$$P_a = \tfrac{1}{2}\, \rho A\, C_p(\lambda, \beta)\, v^3 \qquad A = \pi R_c^2$$

| Symbol | Meaning | Unit |
|---|---|---|
| P<sub>a</sub> | Aerodynamic power given to the rotor | W |
| ρ | Air density, 1.225 | kg/m³ |
| A | Swept area, 12,445.3 | m² |
| R<sub>c</sub> | Radius of the coned rotor, 63 m × cos(2.5°) | m |

**What it is:** the kinetic energy of the air that passes through the rotor each second, multiplied by the captured share.

**Why v³:** stronger wind brings more air per second (v), and each kilogram carries more energy (v²). Twice the wind speed means eight times the power. This is why a turbine must limit its power in strong wind.

**Why the coned radius:** the blades lean forward by 2.5°, so they sweep a slightly smaller circle. The report gives this actual area, and the Cp table is based on it. The difference is 0.2 %.

Code: `calculateSweptArea.m`, `calculateAerodynamics.m`

## 5. Aerodynamic torque

$$T_a = \frac{P_a}{\omega}$$

**What it is:** the turning force of the wind on the shaft, in N·m. Power is torque multiplied by angular velocity, so torque is power divided by it.

**Why it is needed:** torque, not power, is what changes the rotor speed.

**Near standstill** this formula divides by zero. The code uses an equivalent form that never divides by the rotor speed:

$$T_a = \tfrac{1}{2}\, \rho A R\, C_q\, v^2 \qquad C_q = \frac{C_p}{\lambda}$$

Below the smallest λ of the table, C<sub>q</sub> keeps its last known value. At standstill the torque is then finite and the power is exactly zero. This is a numerical safeguard and not a model of a starting turbine.

Code: `calculateAerodynamics.m`

## 6. Rotor dynamics

$$J \frac{d\omega}{dt} = T_a - T_g - B\omega$$

| Symbol | Meaning | Unit |
|---|---|---|
| J | Total inertia of rotor and generator, 43.78 million | kg·m² |
| dω/dt | Angular acceleration of the rotor | rad/s² |
| T<sub>a</sub> | Aerodynamic torque, which speeds the rotor up | N·m |
| T<sub>g</sub> | Generator torque on the low-speed shaft, which slows it down | N·m |
| B | Speed-dependent loss, assumed to be 0 | N·m·s/rad |

**What it is:** Newton's second law for rotation. It has the same form as *mass × acceleration = sum of forces*, with inertia in place of mass and torque in place of force.

**Why it is needed:** it is the only equation in which time appears. Without it, the model could describe a state but not how the turbine moves from one state to the next.

**How it behaves:** if the wind's torque exceeds the generator's, the rotor speeds up. If they are equal, the speed stays constant. The inertia is very large, so the speed changes over seconds and not instantly.

**For the controller:** the rotor speed error is the controller's input. The controller cannot set the speed directly. It can only change the pitch angle, which changes T<sub>a</sub>, which changes the acceleration. The inertia makes this response slow, which is why the *trend* of the error is a useful second input for the fuzzy controller: it shows where the speed is heading before it gets there.

Code: `calculateRotorAcceleration.m`

### Inertia

The rotor and the generator turn together, so both must be accelerated. Seen from the slow shaft, the generator's inertia counts N² times, where N = 97 is the gearbox ratio:

$$J = J_{rotor} + N^2 J_{generator}$$

The report gives the blade inertia about the blade *root*. The model moves it to the shaft axis, which is one hub radius away.

### Generator torque

$$T_g = N \, T_{g,rated} = 97 \times 43{,}093.55 \text{ N·m} = 4.18 \text{ MN·m}$$

The gearbox trades speed for torque. The generator turns 97 times faster than the rotor, so its torque feels 97 times stronger on the rotor side. Power is the same on both sides.

**The model holds this torque constant.** Electrical power then rises and falls with rotor speed, so an error in speed is also visible in power, and both show how well a controller works.

**The NREL baseline controller does something else:** it holds *power* constant, by lowering torque as speed rises. That keeps power steady but weakens the brake exactly when the rotor is too fast. Constant torque is the simpler choice and the easier one to control. Results must not be compared directly with NREL's closed-loop results for this reason.

### Electrical power

$$P_e = \eta \, T_g \, \omega$$

The generator efficiency η is 0.944. At rated speed this gives 5 MW.

## 7. Simulation

`simulateTurbine` integrates the rotor equation over time with `ode45`.

**Why `ode45`:** it is MATLAB's standard solver for smooth problems without very different time scales, called *non-stiff* problems. This model has one state that changes over seconds, which fits well. The solver chooses its own steps to keep the estimated error within the tolerance.

**Why the steps are limited to 0.1 s:** while the rotor is in balance, the solver could take a very long step and jump over a short gust. A test with a gust of half a second confirms that this does not happen.

**Inputs that change over time** are described with `createInputProfile`: straight lines between points for ramps, or held values for exact steps.

```matlab
turbine = getTurbineParameters();
wind = createInputProfile([0 20], [14 15], "previous");   % step after 20 s
pitch = findSteadyPitchAngle(turbine, 14);                % rad, balances 14 m/s
results = simulateTurbine(turbine, wind, pitch, 100);     % 100 s
plot(results.time, results.rotorSpeedRpm)
```

`findSteadyPitchAngle` finds the pitch angle at which all torques balance at rated speed. It is an equilibrium calculation, not a controller.

## 8. What the model shows about the control problem

These observations come from running the [verification experiments](../validation/turbine_model_validation.md).

1. **A fixed pitch angle is not enough.** When the wind rises from 14 to 15 m/s, the rotor settles 17 % above rated speed.
2. **The rotor is stable but slow.** After a disturbance it returns to an equilibrium by itself, because a faster rotor receives less torque at a fixed pitch angle. This is partly a result of the constant generator torque.
3. **The same pitch change has very different effects.** At 25 m/s, one degree of pitch changes the power about six times as much as at 12 m/s, and the rotor reacts about ten times faster.

The third point is the *nonlinearity* that motivates this project. A controller with fixed settings that suits 12 m/s may react too strongly at 25 m/s. Gain scheduling and fuzzy rules are two ways to deal with it. `linearizeTurbine` calculates the strength of this effect for any above-rated wind speed, and the [PID tuning](../controller_design/pid_tuning.md) is based on it.

## 9. How the model maps to Simulink

`models/buildClosedLoopModel.m` builds the turbine from standard blocks:

| MATLAB | Simulink |
|---|---|
| `createInputProfile` | From Workspace block |
| `calculateTipSpeedRatio`, `calculateAerodynamics` | Gain, Divide and Math Function blocks |
| `evaluatePowerCoefficient` | 2-D Lookup Table block with Akima spline interpolation |
| `calculateRotorAcceleration` | Add and Gain blocks |
| Integration by `ode45` | Integrator block, with rotor speed as its state |
| `getTurbineParameters` | Called once before the simulation to supply block parameters |

`calculateAerodynamics` and `calculateRotorAcceleration` keep no memory between calls. The only state is the rotor speed, which the Integrator block holds. `SimulinkAgreementTest` compares both versions. The rotor speeds differ by less than 0.00001 rpm.
