function study = searchParameters(name, search, settings, options)
%SEARCHPARAMETERS Look for controller parameters with a lower score.
%   STUDY = SEARCHPARAMETERS(NAME, SEARCH, SETTINGS) works in three steps:
%
%     1. baseline   - rate the original parameters
%     2. sampling   - rate candidates that are spread over the whole range
%     3. refinement - start at the best one so far and improve it step by step
%                     with fminsearch, the Nelder-Mead method of MATLAB
%
%   Inputs:
%     name     - Name of the study, used for files and figures.
%     search   - One field of optimisationConfig().searches.
%     settings - Structure from optimisationConfig.
%
%   Optional name-value inputs:
%     BaseConfig    - Controller configuration to start from. Parameters that are
%                     not searched keep its values. Default: pidConfig or
%                     fuzzyConfig.
%     ShowsProgress - Print a line for every tenth candidate and every
%                     improvement. Default: true.
%
%   STUDY contains everything needed to repeat or to judge the search:
%     name, method, search, settings, baseConfig
%     history - Table with one row per candidate in the order of their simulation:
%               Phase, the parameter values, Score, Status, Reason, Duration (s).
%               The first row is the baseline.
%     results - Cell array with the measures of each candidate in every case.
%     best    - index, values, score and config of the best candidate.
%     refinementStop - Why the refinement ended: "converged", "budget used" or
%                      "not started".
%     duration, metadata
%
%   The same inputs always give the same candidates and the same scores. The best
%   candidate is the best one that was found. Nothing proves that no better one
%   exists.

arguments
    name (1,1) string
    search (1,1) struct
    settings (1,1) struct
    options.BaseConfig struct {mustBeScalarOrEmpty} = struct.empty
    options.ShowsProgress (1,1) logical = true
end

if isempty(options.BaseConfig)
    options.BaseConfig = getOriginalConfig(search.controllerType);
end
parameters = search.parameters;
clock = tic;
unitHistory = zeros(0, numel(parameters));
results = cell(0, 1);
rows = cell(0, 1);

baselineValues = readParameters(options.BaseConfig, parameters);
baselineScore = rate("baseline", convertToUnitRange(parameters, baselineValues), baselineValues);
if ~isfinite(baselineScore)
    error("fuzzyPitch:searchParameters:unusableBaseline", ...
        "The original parameters cannot be rated: %s", rows{1}.Reason);
end

samples = sampleCandidates(numel(parameters), search.sampleCount, search.seed);
for index = 1:search.sampleCount
    rate("sampling", samples(index, :));
end

refinementStop = "not started";
if search.refinementCount > 0
    refinementStop = refine();
end

history = vertcat(rows{:});
study = struct("name", name, "method", "Latin hypercube sampling and Nelder-Mead refinement", ...
    "search", search, "settings", settings, "baseConfig", options.BaseConfig, ...
    "history", history, "refinementStop", refinementStop);
study.results = results;
study.best.index = selectBestCandidate(history);
study.best.values = history{study.best.index, [parameters.name]};
study.best.score = history.Score(study.best.index);
study.best.config = applyParameters(options.BaseConfig, parameters, study.best.values);
study.duration = toc(clock);
study.metadata = collectRunMetadata();

    function score = rate(phase, unitValues, values)
        %RATE Evaluate one candidate and add it to the history.
        if nargin < 3
            values = convertFromUnitRange(parameters, unitValues);
        end
        isKnown = find(all(abs(unitHistory - unitValues) < 1e-12, 2), 1);
        if ~isempty(isKnown)
            score = rows{isKnown}.Score; % no need to simulate it again
            return
        end

        candidateClock = tic;
        config = applyParameters(options.BaseConfig, parameters, values);
        evaluation = evaluateCandidate(search.controllerType, config, ...
            settings.tuningCases, settings);
        score = evaluation.score;
        row = [table(phase, 'VariableNames', "Phase"), ...
            array2table(values, 'VariableNames', [parameters.name]), ...
            table(score, evaluation.status, evaluation.reason, toc(candidateClock), ...
            'VariableNames', ["Score", "Status", "Reason", "Duration"])];
        isImprovement = isempty(rows) || ...
            score < min(cellfun(@(earlier) earlier.Score, rows));
        unitHistory(end + 1, :) = unitValues;
        results{end + 1, 1} = evaluation.results;
        rows{end + 1, 1} = row;
        if options.ShowsProgress && (isImprovement || mod(numel(rows), 10) == 0)
            remark = "";
            if isImprovement
                remark = "  best so far";
            end
            fprintf("%s %4d %-10s %-8s score %.4f%s\n", name, numel(rows), phase, ...
                evaluation.status, score, remark);
        end
    end

    function reason = refine()
        %REFINE Improve the best candidate so far with the Nelder-Mead method.
        % fminsearch knows no bounds. Values beyond them are mirrored back, so
        % every candidate is usable. Its first steps have 5 % of the size of the
        % start values. Starting at 2 makes them a tenth of the search range.
        scores = cellfun(@(row) row.Score, rows);
        [~, best] = min(scores);
        start = unitHistory(best, :);
        offset = 2;
        mirror = @(unit) 1 - abs(1 - mod(unit, 2));
        goal = @(position) rate("refinement", mirror(start + position - offset));
        [~, ~, exitFlag] = fminsearch(goal, offset * ones(size(start)), optimset( ...
            "Display", "off", "MaxFunEvals", search.refinementCount, ...
            "MaxIter", search.refinementCount, "TolX", 5e-3, "TolFun", 5e-4));
        reason = "budget used";
        if exitFlag == 1
            reason = "converged";
        end
    end
end

function config = getOriginalConfig(controllerType)
%GETORIGINALCONFIG Configuration of the project, before any tuning.
if controllerType == "pid"
    config = pidConfig();
else
    config = fuzzyConfig();
end
end
