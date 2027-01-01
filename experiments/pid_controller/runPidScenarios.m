function results = runPidScenarios(names)
%RUNPIDSCENARIOS PID pitch control in the configured wind scenarios.
%   RESULTS = RUNPIDSCENARIOS() simulates every scenario of simulationConfig,
%   saves two figures per scenario and prints what happened. The scenarios, the
%   turbine and the actuator are the same as for the fuzzy controller.
%   RESULTS = RUNPIDSCENARIOS(NAMES) runs only the named ones, for example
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
controller = createController("pid");

results = struct();
for name = names
    results.(name) = simulateScenario(name, controller);
    scenario = scenarios([scenarios.name] == name);
    data = struct("results", results.(name), "scenario", scenario);
    outputName = "closed_loop_" + name + "_" + controller.name;

    overview = saveExperimentOutput(outputName, ...
        plotClosedLoopResults(results.(name), scenario.title, AxisLimits="fitted"), data);
    contributions = saveExperimentOutput(outputName + "_contributions", ...
        plotPidSignals(results.(name), scenario.title), data);

    printClosedLoopResults(results.(name), scenario.title);
    signals = results.(name).controller;
    fprintf("  Contributions (deg/s): P %.2f to %.2f, I %.2f to %.2f, D %.2f to %.2f\n", ...
        min(signals.proportionalDeg), max(signals.proportionalDeg), ...
        min(signals.integralDeg), max(signals.integralDeg), ...
        min(signals.derivativeDeg), max(signals.derivativeDeg));
    fprintf("  Controller output limited: %d of %d samples\n", ...
        nnz(signals.isOutputLimited), numel(signals.time));
    fprintf("  Figures: %s\n           %s\n", overview, contributions);
end
end
