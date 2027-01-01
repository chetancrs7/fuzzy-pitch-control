function averages = averageMeasures(results, names)
%AVERAGEMEASURES Mean of some measures over all cases, in their own units.
%   AVERAGES = AVERAGEMEASURES(RESULTS, NAMES) averages columns of the table from
%   evaluateCandidate in the same way as combineCaseScores: first within each
%   group and then over the groups. AVERAGES is a row with one number per name.
%
%   Example:
%     averageMeasures(evaluation.results, ["SpeedRmse", "PitchTravelRate"])

arguments
    results table
    names (1,:) string
end

groups = unique(results.Group, "stable");
groupMeans = zeros(numel(groups), numel(names));
for index = 1:numel(groups)
    groupMeans(index, :) = mean(results{results.Group == groups(index), names}, 1);
end
averages = mean(groupMeans, 1);
end
