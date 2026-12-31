function results = runWindStepExperiment()
%RUNWINDSTEPEXPERIMENT Experiment B: sudden wind increase, fixed blade pitch.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
stepTime = 20;                                              % s
windSpeed = createInputProfile([0 stepTime], [14 15], "previous"); % m/s
pitchAngle = findSteadyPitchAngle(turbine, windSpeed.valueAt(0));   % rad
duration = 100;                                             % s

results = simulateTurbine(turbine, windSpeed, pitchAngle, duration);

figureHandle = plotTurbineResults(results, "Wind step", ...
    sprintf("B: wind step from %d to %d m/s, pitch fixed at %.2f° (no controller)", ...
    windSpeed.values, rad2deg(pitchAngle)));
figurePath = saveExperimentOutput("turbine_wind_step", figureHandle, struct("results", results));

before = find(results.time < stepTime - 1e-9, 1, "last");
after = before + 1;
fprintf("\nExperiment B: wind step from %d to %d m/s at %d s, pitch fixed at %.2f deg\n", ...
    windSpeed.values, stepTime, rad2deg(pitchAngle));
fprintf("  Aerodynamic power:  %.3f -> %.3f MW at the step, %.3f MW at the end\n", ...
    results.aerodynamicPower([before after end]) * 1e-6);
fprintf("  Aerodynamic torque: %.3f -> %.3f MN*m at the step, %.3f MN*m at the end\n", ...
    results.aerodynamicTorque([before after end]) * 1e-6);
fprintf("  Rotor speed:        %.2f -> %.2f rpm at the step, %.2f rpm at the end\n", ...
    results.rotorSpeedRpm([before after end]));
fprintf("  Figure: %s\n", figurePath);
end
