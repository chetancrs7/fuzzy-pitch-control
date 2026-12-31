function results = runRateSaturationExperiment()
%RUNRATESATURATIONEXPERIMENT Experiment C: requests beyond the rate limit.

% Make the project functions available when the session is not initialised.
if isempty(which("getPitchActuatorParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

actuator = getPitchActuatorParameters();
requestDeg = [15 -15];                                      % deg/s
startAngle = deg2rad(40);                                   % rad
duration = 4;                                               % s

for index = 1:2
    results(index) = simulatePitchActuator(actuator, requestDeg(index), duration, ...
        InitialPitchAngle=startAngle); %#ok<AGROW>
end

figureHandle = plotActuatorResults(results, compose("%+d °/s requested", requestDeg), ...
    "C: requests beyond the rate limit (actuator alone)");
figurePath = saveExperimentOutput("actuator_rate_saturation", figureHandle, ...
    struct("results", results));

fprintf("\nExperiment C: requests of %+d and %+d deg/s, limit %.0f deg/s\n", ...
    requestDeg, rad2deg(actuator.maxPitchRate));
for simulation = results
    movement = simulation.pitchAngleDeg(end) - simulation.pitchAngleDeg(1);
    fprintf("  Request %+.0f deg/s: highest rate %.4f deg/s, moved %+.2f deg instead of %+.0f deg\n", ...
        simulation.requestedPitchRateDeg(1), max(abs(simulation.pitchRateDeg)), ...
        movement, simulation.requestedPitchRateDeg(1) * duration);
end
fprintf("  Figure: %s\n", figurePath);
end
