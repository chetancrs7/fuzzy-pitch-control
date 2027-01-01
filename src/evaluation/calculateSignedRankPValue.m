function pValue = calculateSignedRankPValue(differences)
%CALCULATESIGNEDRANKPVALUE Could paired differences be the result of chance alone?
%   PVALUE = CALCULATESIGNEDRANKPVALUE(DIFFERENCES) performs the two-sided Wilcoxon
%   signed-rank test. Each difference belongs to one seed: result of one controller
%   minus result of the other one in the same wind.
%
%   Idea: sort the differences by their size and give them the ranks 1, 2, 3 and so
%   on. If neither controller were better, each rank would belong to either of them
%   with a chance of one half, like the toss of a coin. PVALUE is the probability
%   that coins give an imbalance at least as large as the observed one.
%
%   The test assumes that the seeds are independent and that the differences are
%   about symmetric around their centre. Unlike the paired t-test, it does not need
%   a normal distribution, and one extreme seed cannot decide the result.
%
%   The probability is exact: all combinations of signs are counted. Differences of
%   zero say nothing about the direction and are left out. Equal sizes share the
%   mean of their ranks. Without any difference, PVALUE is 1.

arguments
    differences (:,1) double {mustBeFinite}
end

differences = differences(differences ~= 0);
count = numel(differences);
if count == 0
    pValue = 1;
    return
elseif count > 50
    error("fuzzyPitch:calculateSignedRankPValue:tooManyValues", ...
        "The exact test supports up to 50 differences, but there are %d.", count);
end

% Mean ranks can end in one half. Twice the rank is always a whole number.
sizes = abs(differences);
doubleRanks = arrayfun(@(value) sum(sizes < value) + sum(sizes <= value) + 1, sizes);

% combinations(k + 1) is the number of ways to reach the sum k with some of the ranks.
total = sum(doubleRanks);
combinations = [1, zeros(1, total)];
for rank = doubleRanks.'
    combinations = combinations + [zeros(1, rank), combinations(1:end - rank)];
end

positiveSum = sum(doubleRanks(differences > 0));
smallerSum = min(positiveSum, total - positiveSum);
pValue = min(1, 2 * sum(combinations(1:smallerSum + 1)) / 2 ^ count);
end
