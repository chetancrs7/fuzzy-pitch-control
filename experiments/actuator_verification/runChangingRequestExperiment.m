function results = runChangingRequestExperiment()
%RUNCHANGINGREQUESTEXPERIMENT Experiment E: positive, zero, negative requests.

% Make the project functions available when the session is not initialised.
if isempty(which("getPitchActuatorParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

actuator = getPitchActuatorParameters();
changeTime = [0 1 4 6 9 11 13];                             % s
requestDeg = [0 4 0 -6 0 12 0];                             % deg/s
duration = 15;                                              % s

request = createInputProfile(changeTime, requestDeg, "previous");
results = simulatePitchActuator(actuator, request, duration, InitialPitchAngle=deg2rad(15));

figureHandle = plotActuatorResults(results, "", ...
    "E: changing pitch-rate requests (actuator alone)");
figurePath = saveExperimentOutput("actuator_changing_request", figureHandle, ...
    struct("results", results));

fprintf("\nExperiment E: changing requests, starting at %.0f deg\n", results.pitchAngleDeg(1));
checkTime = [changeTime(2:end), duration];
for index = 1:numel(changeTime)
    row = find(results.time >= checkTime(index) - 1e-9, 1);
    fprintf("  Request %+3.0f deg/s until %4.1f s: rate %+.3f deg/s, angle %.2f deg\n", ...
        requestDeg(index), checkTime(index), results.pitchRateDeg(row), results.pitchAngleDeg(row));
end
fprintf("  Largest rate change in one time step: %.2f deg/s\n", max(abs(diff(results.pitchRateDeg))));
fprintf("  Figure: %s\n", figurePath);
end
