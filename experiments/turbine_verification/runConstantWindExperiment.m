function results = runConstantWindExperiment()
%RUNCONSTANTWINDEXPERIMENT Experiment A: constant wind and fixed blade pitch.
%   Three runs start below, at and above rated rotor speed. They show whether
%   the uncontrolled rotor returns to its equilibrium or drifts away from it.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

turbine = getTurbineParameters();
windSpeed = 14;                                          % m/s
initialSpeedRpm = [11.0 12.1 13.2];                      % rpm
pitchAngle = findSteadyPitchAngle(turbine, windSpeed);   % rad, balances 12.1 rpm
duration = 80;                                           % s

for index = numel(initialSpeedRpm):-1:1
    results(index) = simulateTurbine(turbine, windSpeed, pitchAngle, duration, ...
        InitialRotorSpeed=initialSpeedRpm(index) * 2 * pi / 60);
end

figureHandle = plotTurbineResults(results, compose("Start at %.1f rpm", initialSpeedRpm), ...
    sprintf("A: constant wind of %d m/s, pitch fixed at %.2f° (no controller)", ...
    windSpeed, rad2deg(pitchAngle)));
figurePath = saveExperimentOutput("turbine_constant_wind", figureHandle, struct("results", results));

fprintf("\nExperiment A: constant wind of %d m/s, pitch fixed at %.2f deg\n", ...
    windSpeed, rad2deg(pitchAngle));
for simulation = results
    fprintf("  Start %.2f rpm -> end %.2f rpm, %.3f MW, %.3f MN*m, Cp %.4f\n", ...
        simulation.rotorSpeedRpm(1), simulation.rotorSpeedRpm(end), simulation.aerodynamicPower(end) * 1e-6, ...
        simulation.aerodynamicTorque(end) * 1e-6, simulation.powerCoefficient(end));
end
fprintf("  Figure: %s\n", figurePath);
end
