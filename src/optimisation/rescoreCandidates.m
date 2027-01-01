function scores = rescoreCandidates(study, objective)
%RESCORECANDIDATES Scores of stored candidates under another goal.
%   SCORES = RESCORECANDIDATES(STUDY, OBJECTIVE) calculates the score that every
%   candidate of a finished search would have had with other weights or scales. It
%   needs no simulation, because STUDY contains all measures.
%
%   Inputs:
%     study     - Structure from searchParameters.
%     objective - Changed copy of optimisationConfig().objective. The tolerance
%                 must not change, because the settling time depends on it.
%
%   SCORES has one row per candidate, and Inf for those that were not valid.

arguments
    study (1,1) struct
    objective (1,1) struct
end

if objective.tolerance ~= study.settings.objective.tolerance
    error("fuzzyPitch:rescoreCandidates:otherTolerance", ...
        "The stored settling times belong to a tolerance of %g %%.", ...
        study.settings.objective.tolerance);
end

scores = inf(numel(study.results), 1);
for index = 1:numel(scores)
    results = study.results{index};
    if isempty(results)
        continue
    end
    for row = 1:height(results)
        results.Score(row) = calculateObjective(readMetrics(results(row, :)), objective, ...
            results.HasSettlingTime(row));
    end
    scores(index) = combineCaseScores(results);
end
end

function metrics = readMetrics(row)
%READMETRICS Turn the columns of a table back into the structure of the measures.
metrics = struct();
for name = string(row.Properties.VariableNames)
    metrics.(lower(extractBefore(name, 2)) + extractAfter(name, 1)) = row.(name);
end
end
