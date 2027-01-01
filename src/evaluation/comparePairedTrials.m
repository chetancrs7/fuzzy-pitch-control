function differences = comparePairedTrials(trials, pair, settings)
%COMPAREPAIREDTRIALS Compare two configurations case by case and seed by seed.
%   DIFFERENCES = COMPAREPAIREDTRIALS(TRIALS, PAIR, SETTINGS) uses the table from
%   runComparison, or several of them below each other. In a random case, both
%   configurations faced the same wind for every seed, so their results are subtracted
%   for each seed before anything is averaged. The wind itself, which makes one seed
%   harder than another, cancels out.
%
%   Inputs:
%     trials   - Table from runComparison.
%     pair     - One element of comparisonConfig().pairs.
%     settings - comparisonConfig().statistics.
%
%   DIFFERENCES has one row for each case and tested measure:
%     Pair, Case, Measure
%     Pairs          - Number of seeds that both completed. 1 when nothing is random.
%     Incomplete     - Number of seeds that are missing, because at least one of the
%                      two did not reach its end.
%     MeanFirst, MeanSecond - Mean of each configuration.
%     MeanDifference - Second minus first. Below zero, the second one is better,
%                      because every tested measure is an error or an effort.
%     StandardDeviation, LowerBound, UpperBound - Spread of the differences and
%                      confidence interval of their mean.
%     SecondIsLower  - Number of seeds in which the second one is better.
%     PValue, AdjustedPValue - From calculateSignedRankPValue, and after the
%                      correction for all tests in this table. NaN when nothing is
%                      random, because the result is then always the same.
%     SmallestRelevant - Difference that matters in practice.
%     Finding        - "relevant"  - Large enough to matter and, in a random case, also
%                                    significant.
%                      "small"     - Too small to matter. In a random case, it is
%                                    significant nevertheless.
%                      "equal"     - Not significant, and the interval excludes any
%                                    difference that matters.
%                      "not shown" - Not significant, and a difference that matters is
%                                    still possible.
%                      "stopped"   - No pair was completed.
%     Better         - Better configuration if the finding is relevant. If only one of
%                      them completed a case without randomness, it is that one.

arguments
    trials table
    pair (1,1) struct
    settings (1,1) struct
end

rows = {};
for caseName = unique(trials.Case, "stable").'
    [first, second] = findPairs(trials(trials.Case == caseName, :), pair);
    isComplete = first.Status == "completed" & second.Status == "completed";
    for measure = settings.testedMeasures
        row = table(pair.name, caseName, measure.name, nnz(isComplete), nnz(~isComplete), ...
            'VariableNames', ["Pair", "Case", "Measure", "Pairs", "Incomplete"]);
        row = [row, compareValues(first.(measure.name)(isComplete), ...
            second.(measure.name)(isComplete), settings.confidenceLevel)]; %#ok<AGROW>
        row.SmallestRelevant = measure.smallestRelevant;
        row.Finding = "";
        row.Better = "";
        if ~any(isComplete)
            row.Finding = "stopped";
            row.Better = findSurvivor(first.Status, second.Status, pair);
        end
        rows{end + 1, 1} = row; %#ok<AGROW>
    end
end
differences = judge(vertcat(rows{:}), pair, settings.significanceLevel);
end

function [first, second] = findPairs(trials, pair)
%FINDPAIRS Rows of both configurations in the same order of seeds.
first = sortrows(trials(trials.Configuration == pair.first, :), "Seed");
second = sortrows(trials(trials.Configuration == pair.second, :), "Seed");
isRepeated = ~isnan(first.Seed(1:end - 1)) & diff(first.Seed) == 0;
if isempty(first) || ~isequaln(first.Seed, second.Seed) || any(isRepeated) || ...
        nnz(isnan(first.Seed)) > 1
    error("fuzzyPitch:comparePairedTrials:unmatchedSeeds", ...
        "The configurations ""%s"" and ""%s"" need results for the same seeds in case ""%s"".", ...
        pair.first, pair.second, trials.Case(1));
end
end

function row = compareValues(first, second, confidenceLevel)
%COMPAREVALUES Statistics of the differences between paired values.
names = ["MeanFirst", "MeanSecond", "MeanDifference", "StandardDeviation", ...
    "LowerBound", "UpperBound", "SecondIsLower", "PValue", "AdjustedPValue"];
values = NaN(1, numel(names));
change = second - first;
if ~isempty(change)
    statistics = calculateTrialStatistics(change, confidenceLevel);
    pValue = NaN;
    if numel(change) > 1
        pValue = calculateSignedRankPValue(change);
    end
    values = [mean(first), mean(second), statistics.mean, statistics.standardDeviation, ...
        statistics.lowerBound, statistics.upperBound, nnz(change < 0), pValue, NaN];
end
row = array2table(values, "VariableNames", names);
end

function name = findSurvivor(firstStatus, secondStatus, pair)
%FINDSURVIVOR The configuration that completed the case, if only one of them did.
name = "";
if all(firstStatus == "completed")
    name = pair.first;
elseif all(secondStatus == "completed")
    name = pair.second;
end
end

function differences = judge(differences, pair, significanceLevel)
%JUDGE Separate chance, tiny differences and differences that matter.
isTested = ~isnan(differences.PValue);
differences.AdjustedPValue(isTested) = adjustPValues(differences.PValue(isTested));
isSignificant = differences.AdjustedPValue < significanceLevel;
isLarge = abs(differences.MeanDifference) >= differences.SmallestRelevant;
isExcluded = max(abs([differences.LowerBound, differences.UpperBound]), [], 2) < ...
    differences.SmallestRelevant;
isSingle = ~isTested & differences.Finding ~= "stopped";

differences.Finding(isTested & ~isSignificant) = "not shown";
differences.Finding(isTested & ~isSignificant & isExcluded) = "equal";
isReal = isTested & isSignificant | isSingle;
differences.Finding(isReal & ~isLarge) = "small";
isRelevant = isReal & isLarge;
differences.Finding(isRelevant) = "relevant";
differences.Better(isRelevant & differences.MeanDifference < 0) = pair.second;
differences.Better(isRelevant & differences.MeanDifference > 0) = pair.first;
end
