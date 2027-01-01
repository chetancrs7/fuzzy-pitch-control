function evaluation = evaluateCandidate(controllerType, config, cases, settings)
%EVALUATECANDIDATE Simulate one controller setting in all cases and rate it.
%   EVALUATION = EVALUATECANDIDATE(CONTROLLERTYPE, CONFIG, CASES, SETTINGS) runs
%   the existing closed-loop simulation once for each case.
%
%   Inputs:
%     controllerType - "pid" or "fuzzy".
%     config         - Structure in the format of pidConfig or fuzzyConfig.
%     cases          - For example optimisationConfig().tuningCases.
%     settings       - Structure from optimisationConfig.
%
%   EVALUATION has these fields:
%     status  - "valid"    - simulated in every case
%               "rejected" - did not pass checkCandidate, nothing was simulated
%               "failed"   - a simulation stopped early, gave unusable numbers or
%                            broke a physical law. The other cases are skipped.
%     reason  - Explanation when the status is not "valid", otherwise empty.
%     score   - Result of combineCaseScores, or Inf when the status is not "valid".
%               Such a candidate can therefore never be the best one.
%     results - Table with one row per case: every measure, every part of the
%               score, and the score of the case. Empty unless valid.

arguments
    controllerType (1,1) string
    config (1,1) struct
    cases (1,:) struct {mustBeNonempty}
    settings (1,1) struct
end

evaluation = struct("status", "valid", "reason", "", "score", Inf, "results", table());
[isAccepted, reason] = checkCandidate(controllerType, config, settings.limits);
if ~isAccepted
    evaluation.status = "rejected";
    evaluation.reason = reason;
    return
end

% A candidate that stops early is an ordinary event here and is recorded below.
warningState = warning("off", "fuzzyPitch:simulateClosedLoop:leftTable");
restoreWarning = onCleanup(@() warning(warningState));

rows = cell(numel(cases), 1);
for index = 1:numel(cases)
    [rows{index}, problem] = rateCase(cases(index), controllerType, config, settings.objective);
    if problem ~= ""
        evaluation.status = "failed";
        evaluation.reason = cases(index).name + ": " + problem;
        return
    end
end
evaluation.results = vertcat(rows{:});
evaluation.score = combineCaseScores(evaluation.results);
end

function [row, problem] = rateCase(item, controllerType, config, objective)
%RATECASE Simulate one case. PROBLEM is empty when the result can be used.
row = table();
experiment = createExperiment(item.scenario, controllerType, ControllerConfig=config);
try
    results = simulateExperiment(experiment);
catch failure
    if ~startsWith(failure.identifier, "fuzzyPitch:")
        rethrow(failure); % a programming error, not a bad candidate
    end
    problem = string(failure.message);
    return
end
if ~results.isComplete
    problem = results.stopReason;
    return
end

turbine = getTurbineParameters(experiment.turbineConfig);
actuator = getPitchActuatorParameters(experiment.actuatorConfig);
checks = checkPhysicalConsistency(results, turbine, actuator);
if ~all(checks.IsPassed)
    problem = "Physical check not passed: " + join(checks.Check(~checks.IsPassed), ", ");
    return
end
problem = "";

metrics = calculatePerformanceMetrics(results, turbine, actuator, ...
    StartTime=item.startTime, Tolerance=objective.tolerance);
[score, parts] = calculateObjective(metrics, objective, item.hasSettlingTime);
row = [table(item.name, item.group, item.hasSettlingTime, score, ...
    'VariableNames', ["Case", "Group", "HasSettlingTime", "Score"]), ...
    nameColumns(parts, "Part"), nameColumns(metrics, "")];
end

function columns = nameColumns(values, prefix)
%NAMECOLUMNS Turn a structure into a table row with names like PartSpeed.
columns = struct2table(values);
names = string(columns.Properties.VariableNames);
columns.Properties.VariableNames = prefix + upper(extractBefore(names, 2)) + extractAfter(names, 1);
end
