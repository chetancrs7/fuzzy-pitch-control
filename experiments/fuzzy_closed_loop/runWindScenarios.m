function results = runWindScenarios(names)
%RUNWINDSCENARIOS Fuzzy pitch control in the configured wind scenarios.
%   RESULTS = RUNWINDSCENARIOS() simulates every scenario of simulationConfig,
%   saves one figure per scenario and prints what happened.
%   RESULTS = RUNWINDSCENARIOS(NAMES) runs only the named ones, for example
%   "wind_step".

arguments
    names (1,:) string = string.empty
end

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

scenarios = simulationConfig().scenarios;
if isempty(names)
    names = [scenarios.name];
end
controller = createFuzzyController();

results = struct();
for name = names
    results.(name) = simulateScenario(name, controller);
    scenario = scenarios([scenarios.name] == name);

    figureHandle = plotClosedLoopResults(results.(name), scenario.title);
    figurePath = saveExperimentOutput("closed_loop_" + name + "_" + controller.name, ...
        figureHandle, struct("results", results.(name), "scenario", scenario));

    printObservations(results.(name), scenario);
    fprintf("  Figure: %s\n", figurePath);
end
end

function printObservations(results, scenario)
%PRINTOBSERVATIONS Print the measured behaviour of one run.
ratedPower = getTurbineParameters().ratedElectricalPower;
speed = results.rotorSpeedRpm;
reference = results.referenceRotorSpeedRpm(1);
[highest, highestIndex] = max(speed);
[lowest, lowestIndex] = min(speed);

fprintf("\n%s\n", scenario.title);
fprintf("  Highest rotor speed:  %.3f rpm (%+.2f %%) at %.1f s\n", ...
    highest, (highest / reference - 1) * 100, results.time(highestIndex));
fprintf("  Lowest rotor speed:   %.3f rpm (%+.2f %%) at %.1f s\n", ...
    lowest, (lowest / reference - 1) * 100, results.time(lowestIndex));
fprintf("  Within 1 %% of the reference from %.1f s, final speed %.4f rpm\n", ...
    findSettlingTime(results), speed(end));
fprintf("  Pitch angle:          %.2f -> %.2f deg\n", results.pitchAngleDeg([1 end]));
fprintf("  Pitch-rate command:   %.2f to %.2f deg/s, actual %.2f to %.2f deg/s\n", ...
    min(results.pitchRateCommandDeg), max(results.pitchRateCommandDeg), ...
    min(results.pitchRateDeg), max(results.pitchRateDeg));
fprintf("  Electrical power:     %.3f to %.3f MW (rated %.1f), average %.3f MW\n", ...
    min(results.electricalPower) * 1e-6, max(results.electricalPower) * 1e-6, ...
    ratedPower * 1e-6, mean(results.electricalPower) * 1e-6);
fprintf("  Actuator limits reached: rate %d, angle %d of %d samples\n", ...
    nnz(results.isRateLimited), nnz(results.isAngleLimited), numel(results.time));
end
