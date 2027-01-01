% Which controller is better under which conditions?
%
% Loads the latest stored comparison of every case, and creates all tables and figures
% from it. Nothing is simulated. The script stops if a case is missing or if it was
% simulated with other settings than comparisonConfig contains now.
%
% Output:
%   results/tables/comparison_*.csv   - See createPerformanceTables. In addition,
%                                       comparison_final_error shows what remains of
%                                       the speed error when the wind is steady again.
%   results/comparison/performance_tables.mat - The same tables with units, and one row
%                                       per simulation in the variable trials.
%   results/figures/comparison_*.png
% About three minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = comparisonConfig();
trials = table();
runs = struct();
versions = strings(1, 0);
for item = settings.cases
    comparison = loadComparison(item, settings.configurations);
    trials = [trials; comparison.trials]; %#ok<AGROW>
    runs.(item.name) = comparison.runs;
    versions(end + 1) = comparison.metadata.gitVersion; %#ok<SAGROW>
end
fprintf("%d simulations, %d completed, code version %s\n", height(trials), ...
    nnz(trials.Status == "completed"), join(unique(versions), ", "));
disp(trials(trials.Status ~= "completed", ["Case", "Seed", "Configuration", "Status", "Reason"]));

% --- Tables ---
tables = createPerformanceTables(trials, settings);
for name = string(fieldnames(tables)).'
    saveResultTable("comparison_" + name, tables.(name));
end
saveResultTable("comparison_trials", trials);
finalErrors = describeFinalErrors(runs, settings);
saveResultTable("comparison_final_error", finalErrors);
disp(finalErrors);
projectRoot = string(fileparts(fileparts(fileparts(which("getTurbineParameters")))));
save(fullfile(projectRoot, "results", "comparison", "performance_tables.mat"), ...
    "tables", "trials", "settings");

% --- Signals over time ---
kinds = [settings.configurations.settings];
shownCases = ["steady_18", "step_14_16", "ramp_13_20", "decrease_20_13", "drop_25_13", ...
    "turbulence_20", "noise_strong", "noise_filtered", "bias_plus_1", "combined_18"];
for name = shownCases
    item = settings.cases([settings.cases.name] == name);
    figureTitle = replace(item.experiment, "_", " ") + ": " + item.label;
    figureTitle = upper(extractBefore(figureTitle, 2)) + extractAfter(figureTitle, 1);
    timeRange = [0 Inf];
    if ~isempty(item.seeds)
        % Ten minutes would be a solid area. One minute shows the movements.
        timeRange = [40 100];
        figureTitle = figureTitle + ", seed " + item.seeds(1);
    end
    if item.scenario.sensor.noise.isEnabled && item.experiment == "sensor_noise"
        timeRange = [60 75];
    end
    for kind = ["original", "tuned"]
        figureHandle = plotControllerResponses(runs.(name), settings.configurations(kinds == kind), ...
            figureTitle + " (" + kind + " settings)", TimeRange=timeRange);
        saveAndClose("comparison_response_" + name + "_" + kind, figureHandle);
    end
end

% --- One measure in all cases ---
for name = ["SpeedRmse", "SpeedMae", "MaxSpeedError", "Overshoot", "SettlingTime", ...
        "RecoveryTime", "PowerRmse", "PitchTravelRate", "LimitRequestShare"]
    fileName = lower(regexprep(name, "(?<=[a-z])([A-Z])", "_$1"));
    saveAndClose("comparison_" + fileName, plotMeasureAcrossCases(trials, name, settings));
end

% --- Random cases ---
shownMeasures = ["SpeedRmse", "MaxSpeedError", "MeanSpeedError", "PitchTravelRate"];
groups = struct("name", {"turbulent_wind", "sensor_noise", "combined_disturbances"}, ...
    "title", {"Turbulent wind, 20 seeds of ten minutes", "Noisy speed sensor, 20 seeds of two minutes", ...
    "Turbulence, strong noise and 1 % bias, 20 seeds of ten minutes"});
for group = groups
    cases = settings.cases([settings.cases.experiment] == group.name);
    saveAndClose("comparison_distribution_" + group.name, plotTrialDistributions(trials, cases, ...
        shownMeasures, settings, group.title));
end
saveAndClose("comparison_sensor_bias", plotBiasSensitivity(trials, settings));

% --- Who is better where? ---
for pair = settings.pairs
    saveAndClose("comparison_overview_" + pair.name, ...
        plotComparisonOverview(tables.differences, pair, settings));
    printFindings(tables.differences(tables.differences.Pair == pair.name, :), pair);
end

function finalErrors = describeFinalErrors(runs, settings)
%DESCRIBEFINALERRORS Speed error in the last 20 s of every case that ends calmly.
%   The means over a complete simulation mainly show how a start error or a wind
%   change is removed. This part shows the accuracy in steady wind itself.
finalErrors = table();
for item = settings.cases(ismember([settings.cases.response], ["start_error", "step"]))
    for configuration = settings.configurations
        run = runs.(item.name).(configuration.name);
        if ~run.isComplete
            continue % a lost rotor has no steady state
        end
        isFinal = run.time >= run.time(end) - 20;
        error = 100 * run.speedError(isFinal) ./ run.referenceRotorSpeed(isFinal);
        finalErrors = [finalErrors; table(item.name, configuration.name, mean(error), ...
            max(abs(error)), max(error) - min(error), 'VariableNames', ...
            ["Case", "Configuration", "MeanError", "LargestError", "Range"])]; %#ok<AGROW>
    end
end
finalErrors.Properties.VariableUnits = ["", "", repmat("% of rated", 1, 3)];
end

function saveAndClose(name, figureHandle)
%SAVEANDCLOSE Write a figure to results/figures.
saveProjectFigure(name, figureHandle);
close(figureHandle);
end

function printFindings(differences, pair)
%PRINTFINDINGS Number of cases in which each configuration is better.
fprintf("\n%s. %s\n", pair.name, pair.title);
for measure = unique(differences.Measure, "stable").'
    rows = differences(differences.Measure == measure, :);
    fprintf("  %-18s %s better in %2d cases, %s in %2d, no relevant difference in %2d\n", ...
        measure, pair.first, nnz(rows.Better == pair.first), ...
        pair.second, nnz(rows.Better == pair.second), nnz(rows.Better == ""));
end
end
