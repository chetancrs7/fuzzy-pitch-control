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

    figureHandle = plotClosedLoopResults(results.(name), scenario.title, AxisLimits="fitted");
    figurePath = saveExperimentOutput("closed_loop_" + name + "_" + controller.name, ...
        figureHandle, struct("results", results.(name), "scenario", scenario));

    printClosedLoopResults(results.(name), scenario.title);
    fprintf("  Figure: %s\n", figurePath);
end
end
