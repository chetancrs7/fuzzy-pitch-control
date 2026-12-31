function results = runConstantRateExperiment()
%RUNCONSTANTRATEEXPERIMENT Experiments A and B: constant pitch-rate requests.

% Make the project functions available when the session is not initialised.
if isempty(which("getPitchActuatorParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

actuator = getPitchActuatorParameters();
requestDeg = [3 -3];                                        % deg/s
startAngle = deg2rad(20);                                   % rad
duration = 4;                                               % s

for index = 1:2
    results(index) = simulatePitchActuator(actuator, requestDeg(index), duration, ...
        InitialPitchAngle=startAngle); %#ok<AGROW>
end

figureHandle = plotActuatorResults(results, compose("%+d °/s requested", requestDeg), ...
    "A and B: constant pitch-rate requests (actuator alone)");
figurePath = saveExperimentOutput("actuator_constant_rate", figureHandle, ...
    struct("results", results));

fprintf("\nExperiments A and B: constant requests of %+d and %+d deg/s for %d s\n", ...
    requestDeg, duration);
for simulation = results
    fprintf("  Request %+.0f deg/s: angle %.2f -> %.2f deg, final rate %+.3f deg/s, " + ...
        "highest rate %.3f deg/s\n", simulation.requestedPitchRateDeg(1), ...
        simulation.pitchAngleDeg([1 end]), simulation.pitchRateDeg(end), ...
        max(abs(simulation.pitchRateDeg)));
end
fprintf("  Figure: %s\n", figurePath);
end
