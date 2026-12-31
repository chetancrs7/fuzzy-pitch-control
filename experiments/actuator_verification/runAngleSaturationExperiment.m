function results = runAngleSaturationExperiment()
%RUNANGLESATURATIONEXPERIMENT Experiment D: blades driven into both limits.
%   After reaching a limit the request continues for a while and then changes
%   direction, which shows whether the actuator returns without delay.

% Make the project functions available when the session is not initialised.
if isempty(which("getPitchActuatorParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

actuator = getPitchActuatorParameters();
reversalTime = 5;                                           % s
duration = 7;                                               % s
startAngle = deg2rad([80 10]);                              % rad
towardsLimit = createInputProfile([0 reversalTime], [5 -5], "previous");  % deg/s
awayFromLimit = createInputProfile([0 reversalTime], [-5 5], "previous"); % deg/s

results = [ ...
    simulatePitchActuator(actuator, towardsLimit, duration, InitialPitchAngle=startAngle(1)), ...
    simulatePitchActuator(actuator, awayFromLimit, duration, InitialPitchAngle=startAngle(2))];

figureHandle = plotActuatorResults(results, ["towards the maximum", "towards the minimum"], ...
    "D: requests beyond the angle limits (actuator alone)");
figurePath = saveExperimentOutput("actuator_angle_saturation", figureHandle, ...
    struct("results", results));

fprintf("\nExperiment D: +/-5 deg/s towards each angle limit, reversed after %d s\n", reversalTime);
limitNames = ["Maximum", "Minimum"];
for index = 1:2
    simulation = results(index);
    limitedTime = simulation.time(simulation.isAngleLimited);
    fprintf("  %s: limit reached at %.2f s, angle range %.4f to %.4f deg, " + ...
        "held until %.2f s, final angle %.2f deg\n", limitNames(index), limitedTime(1), ...
        min(simulation.pitchAngleDeg), max(simulation.pitchAngleDeg), limitedTime(end), ...
        simulation.pitchAngleDeg(end));
end
fprintf("  Figure: %s\n", figurePath);
end
