function results = runWindRampExperiment()
%RUNWINDRAMPEXPERIMENT Experiment C: gradual wind increase, fixed blade pitch.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
windSpeed = createInputProfile([20 80], [14 16]);          % m/s, constant outside the ramp
pitchAngle = findSteadyPitchAngle(turbine, windSpeed.valueAt(0));   % rad
duration = 130;                                             % s

results = simulateTurbine(turbine, windSpeed, pitchAngle, duration);

figureHandle = plotTurbineResults(results, "Wind ramp", ...
    sprintf("C: wind ramp from %d to %d m/s, pitch fixed at %.2f° (no controller)", ...
    windSpeed.values, rad2deg(pitchAngle)));
figurePath = saveExperimentOutput("turbine_wind_ramp", figureHandle, struct("results", results));

fprintf("\nExperiment C: wind ramp from %d to %d m/s between %d and %d s, pitch fixed at %.2f deg\n", ...
    windSpeed.values, windSpeed.time, rad2deg(pitchAngle));
for time = [20 50 80 130]
    index = find(results.time >= time - 1e-9, 1);
    fprintf("  %3d s: wind %.1f m/s, %.3f MW, %.3f MN*m, %.2f rpm\n", time, ...
        results.windSpeed(index), results.aerodynamicPower(index) * 1e-6, ...
        results.aerodynamicTorque(index) * 1e-6, results.rotorSpeedRpm(index));
end
fprintf("  Figure: %s\n", figurePath);
end
