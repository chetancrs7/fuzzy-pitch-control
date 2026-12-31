function pitchAngle = findSteadyPitchAngle(turbine, windSpeed)
%FINDSTEADYPITCHANGLE Pitch angle that holds rated rotor speed.
%   PITCHANGLE = FINDSTEADYPITCHANGLE(TURBINE, WINDSPEED) returns the blade
%   pitch angle (rad) at which aerodynamic, generator and loss torque balance
%   at rated rotor speed, for one constant wind speed (m/s).
%
%   This is an equilibrium calculation, not a controller. It gives a sensible
%   starting point for simulations and a check against published values.

arguments
    turbine (1,1) struct
    windSpeed (1,1) double {mustBeFinite, mustBePositive}
end

minPitchAngle = max(turbine.minPitchAngle, turbine.rotorPerformance.minPitchAngle);
maxPitchAngle = min(turbine.maxPitchAngle, turbine.rotorPerformance.maxPitchAngle);

% A balance at both ends with opposite signs guarantees a solution between.
if accelerationAt(minPitchAngle) < 0
    error("fuzzyPitch:findSteadyPitchAngle:notEnoughWind", ...
        "A wind speed of %.2f m/s cannot hold rated rotor speed against rated torque.", ...
        windSpeed);
end
if accelerationAt(maxPitchAngle) > 0
    error("fuzzyPitch:findSteadyPitchAngle:tooMuchWind", ...
        "No pitch angle in the table holds rated rotor speed at %.2f m/s.", windSpeed);
end
pitchAngle = fzero(@accelerationAt, [minPitchAngle, maxPitchAngle]);

    function angularAcceleration = accelerationAt(angle)
        aerodynamics = calculateAerodynamics( ...
            turbine, windSpeed, turbine.ratedRotorSpeed, angle);
        angularAcceleration = calculateRotorAcceleration(turbine, ...
            aerodynamics.torque, turbine.generatorTorque, turbine.ratedRotorSpeed);
    end
end
