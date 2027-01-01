% Which tuned parameter causes which effect?
%
% Starts from the original settings and changes one value at a time to its tuned
% value, then all of them. The tuning cases are used, because this explains the
% search and does not judge it. The damping condition is switched off, so that
% settings that the search would reject can be examined as well.
%
% "Exact" are the averages over all tuning cases without sensor noise.
%
% Output: results/tables/optimisation_influence.csv. About two minutes.

% Make the project functions available when the session is not initialised.
if isempty(which("getTurbineParameters"))
    run(fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), "startup.m"));
end

settings = optimisationConfig();
settings.limits.minDampingRatio = -Inf;
influence = [changeOneAtATime("pid", pidConfig(), tunedPidConfig(), ...
    settings.searches.pid.parameters, settings); ...
    changeOneAtATime("fuzzy", fuzzyConfig(), tunedFuzzyConfig(), ...
    settings.searches.fuzzyScaling.parameters, settings)];
projectRoot = fileparts(fileparts(fileparts(which("getTurbineParameters"))));
writetable(influence, fullfile(projectRoot, "results", "tables", "optimisation_influence.csv"));
disp(influence);

function rows = changeOneAtATime(controllerType, original, tuned, parameters, settings)
%CHANGEONEATATIME Rate the original, every single change and all changes together.
originalValues = readParameters(original, parameters);
tunedValues = readParameters(tuned, parameters);
count = numel(parameters);
values = [originalValues; repmat(originalValues, count, 1); tunedValues];
for index = 1:count
    values(index + 1, index) = tunedValues(index);
end
names = ["original", "only " + [parameters.name], "all of these"];

rows = table();
for index = 1:height(values)
    config = applyParameters(original, parameters, values(index, :));
    evaluation = evaluateCandidate(controllerType, config, settings.tuningCases, settings);
    lowestDamping = NaN;
    if controllerType == "pid"
        linear = linearizeTurbine(getTurbineParameters(), settings.limits.dampingWindSpeeds);
        lowestDamping = min(calculateLoopDamping(linear, config, getPitchActuatorParameters()));
    end
    isNoisy = contains(evaluation.results.Case, "noise");
    measures = ["SpeedRmse", "Overshoot", "PitchTravelRate", "LimitRequestShare"];
    noisy = averageMeasures(evaluation.results(isNoisy, :), measures);
    exact = averageMeasures(evaluation.results(~isNoisy, :), measures);
    rows = [rows; table(controllerType, names(index), evaluation.score, lowestDamping, ...
        noisy(1), noisy(3), noisy(4), exact(1), exact(2), exact(3), 'VariableNames', ...
        ["Controller", "Change", "Score", "LowestDamping", "NoisySpeedRmse", "NoisyTravel", ...
        "NoisyLimitShare", "ExactSpeedRmse", "ExactOvershoot", "ExactTravel"])]; %#ok<AGROW>
end
end
