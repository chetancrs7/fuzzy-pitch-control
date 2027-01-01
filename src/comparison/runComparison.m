function comparison = runComparison(item, settings, options)
%RUNCOMPARISON Simulate one wind situation with every controller and measure it.
%   COMPARISON = RUNCOMPARISON(ITEM, SETTINGS) uses the existing closed-loop
%   simulation. For each seed, all configurations face exactly the same wind and the
%   same measurement errors. checkIdenticalConditions makes sure of it.
%
%   Inputs:
%     item     - One element of comparisonConfig().cases.
%     settings - Structure from comparisonConfig.
%
%   Optional name-value input:
%     ShowsProgress - Print one line for each seed. Default: true.
%
%   COMPARISON has these fields:
%     item     - The input with the same name.
%     settings - The input with the same name, without the other cases.
%     trials   - Table with one row per simulation: Experiment, Case, Seed,
%                Configuration, Controller, Settings, Status, Reason, RunTime (s),
%                HasSettled and every measure of settings.measures.
%     runs     - Complete signals of the first seed, one field per configuration. The
%                other seeds can be simulated again with an identical result.
%     experiments - Structures from createExperiment that belong to runs.
%     metadata - From collectRunMetadata.
%
%   Status of a simulation:
%     "completed" - Reached its end and passed all physical checks.
%     "stopped"   - The turbine left the range of the model before the end.
%     "invalid"   - A physical check failed. This would be an error of the program.
%     "failed"    - The simulation ended with an error message.
%   Everything but "completed" keeps its row, with NaN for all measures. No failure
%   disappears.

arguments
    item (1,1) struct
    settings (1,1) struct
    options.ShowsProgress (1,1) logical = true
end

seeds = item.seeds;
if isempty(seeds)
    seeds = NaN; % nothing is random, so one simulation says everything
end
configurations = settings.configurations;

% A controller that loses the rotor is a result here and is recorded in the table.
warningState = warning("off", "fuzzyPitch:simulateClosedLoop:leftTable");
restoreWarning = onCleanup(@() warning(warningState));

rows = cell(numel(seeds), numel(configurations));
comparison.item = item;
comparison.settings = rmfield(settings, "cases");
for seedIndex = 1:numel(seeds)
    experiments = createComparisonExperiments(item, configurations, seeds(seedIndex));
    results = cell(1, numel(configurations));
    for index = 1:numel(configurations)
        [rows{seedIndex, index}, results{index}] = runTrial(item, seeds(seedIndex), ...
            configurations(index), experiments(index), settings);
    end
    checkIdenticalConditions(experiments, results);
    if seedIndex == 1
        comparison.runs = cell2struct(results, [configurations.name], 2);
        comparison.experiments = experiments;
    end
    if options.ShowsProgress
        printProgress(item, seeds(seedIndex), vertcat(rows{seedIndex, :}));
    end
end
comparison.trials = vertcat(rows{:});
comparison.metadata = collectRunMetadata();
end

function [row, results] = runTrial(item, seed, configuration, experiment, settings)
%RUNTRIAL One simulation as one row of the table. RESULTS is empty after an error.
results = [];
status = "completed";
reason = "";
names = settings.measures.Name.';
measures = array2table(NaN(1, numel(names)), "VariableNames", names);
hasSettled = false;

clock = tic;
try
    results = simulateExperiment(experiment);
catch failure
    if ~startsWith(failure.identifier, "fuzzyPitch:")
        rethrow(failure); % a programming error and no property of the controller
    end
    status = "failed";
    reason = string(failure.message);
end
runTime = toc(clock);

if ~isempty(results) && ~results.isComplete
    status = "stopped";
    reason = compose("After %.1f s: %s", results.time(end), results.stopReason);
elseif ~isempty(results)
    turbine = getTurbineParameters(experiment.turbineConfig);
    actuator = getPitchActuatorParameters(experiment.actuatorConfig);
    checks = checkPhysicalConsistency(results, turbine, actuator);
    if ~all(checks.IsPassed)
        status = "invalid";
        reason = "Physical check not passed: " + join(checks.Check(~checks.IsPassed), ", ");
    else
        metrics = calculatePerformanceMetrics(results, turbine, actuator, ...
            StartTime=item.startTime, DisturbanceEnd=item.disturbanceEnd, ...
            Tolerance=settings.tolerance, ReversalTolerance=settings.reversalTolerance);
        metrics = keepMeaningfulMeasures(metrics, item.response);
        allMeasures = convertToTableRow(metrics);
        measures = allMeasures(:, names);
        hasSettled = metrics.hasSettled;
    end
end

row = [table(item.experiment, item.name, seed, configuration.name, ...
    configuration.controllerType, configuration.settings, status, reason, runTime, hasSettled, ...
    'VariableNames', ["Experiment", "Case", "Seed", "Configuration", "Controller", ...
    "Settings", "Status", "Reason", "RunTime", "HasSettled"]), measures];
end

function printProgress(item, seed, rows)
%PRINTPROGRESS Speed error of every configuration, and everything that went wrong.
text = rows.Configuration + " " + compose("%.3f", rows.SpeedRmse);
isBad = rows.Status ~= "completed";
text(isBad) = rows.Configuration(isBad) + " " + upper(rows.Status(isBad));
label = item.name;
if ~isnan(seed)
    label = label + ", seed " + seed;
end
fprintf("%-28s RMSE in %%: %s\n", label, join(text, ", "));
end
