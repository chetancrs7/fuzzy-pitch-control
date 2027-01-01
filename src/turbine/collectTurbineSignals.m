function signals = collectTurbineSignals(turbine, time, windSpeed, pitchAngle, rotorSpeed)
%COLLECTTURBINESIGNALS Every turbine signal of a finished simulation.
%   SIGNALS = COLLECTTURBINESIGNALS(TURBINE, TIME, WINDSPEED, PITCHANGLE,
%   ROTORSPEED) calculates power, torque and acceleration from the recorded
%   states, so that all simulations report the same signals in the same way.
%
%   Inputs:
%     turbine    - Structure from getTurbineParameters.
%     time       - (s)
%     windSpeed  - (m/s)
%     pitchAngle - (rad)
%     rotorSpeed - (rad/s)
%   The last four are column vectors of the same length.
%
%   SIGNALS has one column vector per signal:
%     time, windSpeed, pitchAngle (rad), rotorSpeed (rad/s), rotorSpeedRpm,
%     tipSpeedRatio, powerCoefficient, aerodynamicPower (W),
%     aerodynamicTorque (N*m), generatorTorque (N*m), electricalPower (W) and
%     angularAcceleration (rad/s^2).
%   Torques belong to the low-speed shaft.

arguments
    turbine (1,1) struct
    time (:,1) double
    windSpeed (:,1) double
    pitchAngle (:,1) double
    rotorSpeed (:,1) double
end

signals.time = time;
signals.windSpeed = windSpeed;
signals.pitchAngle = pitchAngle;
signals.rotorSpeed = rotorSpeed;
signals.rotorSpeedRpm = rotorSpeed * 60 / (2 * pi);

aerodynamics = calculateAerodynamics(turbine, windSpeed, rotorSpeed, pitchAngle);
signals.tipSpeedRatio = aerodynamics.tipSpeedRatio;
signals.powerCoefficient = aerodynamics.powerCoefficient;
signals.aerodynamicPower = aerodynamics.power;
signals.aerodynamicTorque = aerodynamics.torque;
signals.generatorTorque = repmat(turbine.generatorTorque, size(time));
signals.electricalPower = turbine.generatorEfficiency * signals.generatorTorque .* rotorSpeed;
signals.angularAcceleration = calculateRotorAcceleration(turbine, ...
    signals.aerodynamicTorque, signals.generatorTorque, rotorSpeed);

for name = string(fieldnames(signals)).'
    if ~all(isfinite(signals.(name)))
        error("fuzzyPitch:collectTurbineSignals:nonFiniteResult", ...
            "The simulated signal %s contains NaN or Inf.", name);
    end
end
end
