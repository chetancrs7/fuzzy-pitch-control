% Do the tuned controllers also work in conditions that the search never saw?
%
% Compares each tuned controller with its own original, never with the other
% controller. The validation cases have other wind speeds, directions, seeds and
% combinations than the tuning cases. compareConfigurations stops with an error if a
% simulation does not finish, contains unusable numbers or breaks a physical law,
% which includes the limits of the actuator.
%
% Output for each controller:
%   results/tables/optimisation_validation_CONTROLLER.csv  - every measure and case
%   results/figures/optimisation_validation_CONTROLLER.png - the main measures
%   results/figures/optimisation_response_CONTROLLER.png   - one case over time
% and results/optimisation/validation/validation_DATE_TIME.mat with everything.
% About five minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
validation.settings = settings;
validation.configs.pid = struct("original", pidConfig(), "tuned", tunedPidConfig());
validation.configs.fuzzy = struct("original", fuzzyConfig(), "tuned", tunedFuzzyConfig());
projectRoot = string(fileparts(fileparts(fileparts(which("getTurbineParameters")))));
labels = struct("pid", "PID controller", "fuzzy", "Fuzzy controller");

for type = ["pid", "fuzzy"]
    configs = validation.configs.(type);
    seen = compareConfigurations(type, configs, settings.tuningCases, settings);
    unseen = compareConfigurations(type, configs, settings.validationCases, settings);
    validation.tuningResults.(type) = seen;
    validation.validationResults.(type) = unseen;
    writetable(unseen, fullfile(projectRoot, "results", "tables", ...
        "optimisation_validation_" + type + ".csv"));
    printComparison(labels.(type), seen, unseen);

    figureHandle = plotConfigurationComparison(unseen, labels.(type) + ...
        ": original and tuned parameters in cases that the search never saw");
    saveProjectFigure("optimisation_validation_" + type, figureHandle);
    close(figureHandle);

    % The case with everything at once shows the differences best.
    item = settings.validationCases([settings.validationCases.name] == "combined_a");
    runs = struct();
    for name = string(fieldnames(configs)).'
        runs.(name) = simulateExperiment(createExperiment(item.scenario, type, ...
            ControllerConfig=configs.(name)));
    end
    figureHandle = plotConfigurationResponses(runs, labels.(type) + ...
        ": turbulence, sensor noise and sensor bias (not used for tuning)");
    saveProjectFigure("optimisation_response_" + type, figureHandle);
    close(figureHandle);
end

validation.metadata = collectRunMetadata();
folder = fullfile(projectRoot, "results", "optimisation", "validation");
if ~isfolder(folder)
    mkdir(folder);
end
dataPath = fullfile(folder, "validation_" + ...
    string(validation.metadata.createdAt, "yyyyMMdd_HHmmss") + ".mat");
save(dataPath, "validation");
fprintf("\nData: %s\n", dataPath);

function printComparison(label, seen, unseen)
%PRINTCOMPARISON Scores of both settings, and every case that became worse.
fprintf("\n%s\n", label);
for entry = {"Tuning cases", seen; "Validation cases", unseen}.'
    results = entry{2};
    original = results(results.Configuration == "original", :);
    tuned = results(results.Configuration == "tuned", :);
    scores = [combineCaseScores(original), combineCaseScores(tuned)];
    fprintf("  %-17s score %.4f -> %.4f (%+.1f %%)\n", entry{1}, scores, ...
        100 * (scores(2) / scores(1) - 1));
    fprintf("    %-17s %17s %19s %19s %19s %17s\n", "", "Score", "Speed error (%)", ...
        "Overshoot (%)", "Travel (°/min)", "At limit (%)");
    for row = 1:height(tuned)
        marker = "";
        if tuned.Score(row) > original.Score(row)
            marker = "  worse";
        end
        fprintf("    %-17s %7.3f -> %6.3f %8.2f -> %7.2f %8.2f -> %7.2f %8.1f -> %7.1f %6.1f -> %6.1f%s\n", ...
            tuned.Case(row), original.Score(row), tuned.Score(row), ...
            original.SpeedRmse(row), tuned.SpeedRmse(row), ...
            original.Overshoot(row), tuned.Overshoot(row), ...
            original.PitchTravelRate(row), tuned.PitchTravelRate(row), ...
            original.LimitRequestShare(row), tuned.LimitRequestShare(row), marker);
    end
end
end
