% Record the original controllers before any tuning.
%
% Rates pidConfig and fuzzyConfig in all tuning and validation cases. The record
% contains both complete configurations, every measure, all settings with their
% seeds, and the code version.
%
% Output: results/optimisation/baseline/baseline_DATE_TIME.mat, never replaced, and
% results/tables/optimisation_baseline.csv. About two minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
baseline.configs = struct("pid", pidConfig(), "fuzzy", fuzzyConfig());
baseline.settings = settings;
baseline.results = table();
for type = ["pid", "fuzzy"]
    for caseSet = ["tuningCases", "validationCases"]
        results = compareConfigurations(type, struct("original", baseline.configs.(type)), ...
            settings.(caseSet), settings);
        label = table(repmat(type, height(results), 1), ...
            repmat(erase(caseSet, "Cases"), height(results), 1), 'VariableNames', ["Controller", "CaseSet"]);
        baseline.results = [baseline.results; label, results];
        fprintf("%-6s %-10s score %.4f\n", type, erase(caseSet, "Cases"), combineCaseScores(results));
    end
end
baseline.metadata = collectRunMetadata();

projectRoot = string(fileparts(fileparts(fileparts(which("getTurbineParameters")))));
folder = fullfile(projectRoot, "results", "optimisation", "baseline");
if ~isfolder(folder)
    mkdir(folder);
end
dataPath = fullfile(folder, "baseline_" + ...
    string(baseline.metadata.createdAt, "yyyyMMdd_HHmmss") + ".mat");
save(dataPath, "baseline");
writetable(baseline.results, fullfile(projectRoot, "results", "tables", "optimisation_baseline.csv"));
disp(baseline.results(:, ["Controller", "Case", "Score", "SpeedRmse", "Overshoot", ...
    "PitchTravelRate", "LimitRequestShare"]));
fprintf("Data: %s\n", dataPath);
