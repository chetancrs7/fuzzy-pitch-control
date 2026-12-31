function runScalingRationale()
%RUNSCALINGRATIONALE Show the turbine behaviour behind the scaling constants.
%   Prints how fast the rotor speeds up right after a sudden wind change. The
%   blades start at the angle that balances the original wind and do not move.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
scaling = fuzzyConfig().scaling;
ratedSpeed = turbine.ratedRotorSpeed;                       % rad/s
windChanges = [-2 -1 1 2];                                  % m/s
radPerSecondToRpm = 60 / (2 * pi);

fprintf("\nScaling constants\n");
fprintf("  Speed error: %.4f rad/s = %.2f rpm = %.0f %% of rated speed\n", ...
    scaling.maxSpeedError, scaling.maxSpeedError * radPerSecondToRpm, ...
    100 * scaling.maxSpeedError / ratedSpeed);
fprintf("  Error rate:  %.4f rad/s^2 = %.2f rpm/s\n", ...
    scaling.maxSpeedErrorRate, scaling.maxSpeedErrorRate * radPerSecondToRpm);
fprintf("  Pitch rate:  %.1f deg/s\n", scaling.pitchRateScaleDeg);

fprintf("\nRotor acceleration right after a sudden wind change (rad/s^2)\n");
fprintf("  %-10s", "Wind");
fprintf("%10s", compose("%+d m/s", windChanges));
fprintf("\n");
for windSpeed = 12:2:22
    pitchAngle = findSteadyPitchAngle(turbine, windSpeed);
    aerodynamics = calculateAerodynamics(turbine, windSpeed + windChanges, ...
        repmat(ratedSpeed, 1, 4), repmat(pitchAngle, 1, 4));
    acceleration = calculateRotorAcceleration(turbine, aerodynamics.torque, ...
        turbine.generatorTorque, ratedSpeed);
    fprintf("  %-10s", compose("%d m/s", windSpeed));
    fprintf("%10.4f", acceleration);
    fprintf("\n");
end
end
