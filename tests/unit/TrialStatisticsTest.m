classdef TrialStatisticsTest < matlab.unittest.TestCase
    %TRIALSTATISTICSTEST Check the statistics of repeated simulations.
    %   The expected numbers come from published tables or can be counted by hand.

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/evaluation", "src/simulation", "src/turbine", ...
                "src/utilities", "src/fis"])));
        end
    end

    methods (Test)
        function descriptionHasKnownValues(testCase)
            % The sum of squares around the mean of 5 is 32.
            statistics = calculateTrialStatistics([2 4 4 4 5 5 7 9]);
            testCase.verifyEqual(statistics.count, 8);
            testCase.verifyEqual(statistics.mean, 5);
            testCase.verifyEqual(statistics.standardDeviation, sqrt(32 / 7), AbsTol=1e-12);
            testCase.verifyEqual(statistics.median, 4.5);
            testCase.verifyEqual([statistics.minimum, statistics.maximum], [2 9]);
        end

        function confidenceIntervalUsesThePublishedFactors(testCase)
            % Two-sided factors of Student's t distribution from standard tables.
            table = [2 0.95 12.706; 5 0.95 2.776; 10 0.95 2.262; 20 0.95 2.093; 20 0.99 2.861];
            for row = table.'
                values = (1:row(1)).';
                statistics = calculateTrialStatistics(values, row(2));
                factor = (statistics.upperBound - statistics.mean) / (std(values) / sqrt(row(1)));
                testCase.verifyEqual(factor, row(3), AbsTol=6e-4);
                testCase.verifyEqual(statistics.mean - statistics.lowerBound, ...
                    statistics.upperBound - statistics.mean, AbsTol=1e-12);
            end
        end

        function confidenceIntervalContainsTheTrueMean(testCase)
            % 95 % of 4000 repeated studies must contain the true mean of 3. The
            % standard error of this share is 0.34 %.
            stream = RandStream("Threefry", "Seed", 5);
            isInside = false(4000, 1);
            for study = 1:numel(isInside)
                statistics = calculateTrialStatistics(3 + 2 * randn(stream, 20, 1));
                isInside(study) = statistics.lowerBound < 3 && statistics.upperBound > 3;
            end
            testCase.verifyEqual(mean(isInside), 0.95, AbsTol=0.012);
        end

        function singleValueHasNoSpread(testCase)
            statistics = calculateTrialStatistics(4);
            testCase.verifyEqual([statistics.mean, statistics.median], [4 4]);
            testCase.verifyEqual([statistics.standardDeviation, statistics.lowerBound, ...
                statistics.upperBound], [NaN NaN NaN]);
        end

        function missingValuesAreNotIgnored(testCase)
            testCase.verifyError(@() calculateTrialStatistics([1 NaN 3]), ...
                "MATLAB:validators:mustBeFinite");
            testCase.verifyError(@() calculateSignedRankPValue([1 NaN 3]), ...
                "MATLAB:validators:mustBeFinite");
        end

        function signedRanksCanBeCountedByHand(testCase)
            % All n differences agree: two of 2^n sign patterns are as extreme.
            testCase.verifyEqual(calculateSignedRankPValue(1:5), 2 / 32);
            testCase.verifyEqual(calculateSignedRankPValue(-(1:20)), 2 / 2 ^ 20);
            % Ranks 1 to 4 with rank 1 on the other side: the sums 0 and 1 are
            % reached by one pattern each, so 2 * 2 / 16.
            testCase.verifyEqual(calculateSignedRankPValue([-1 2 3 4]), 0.25);
            % A perfect balance is the most ordinary result.
            testCase.verifyEqual(calculateSignedRankPValue([1 -1]), 1);
        end

        function signedRanksAgreeWithThePublishedTable(testCase)
            % Largest rank sum that is significant at 5 % (two-sided): 8 for n = 10
            % and 52 for n = 20.
            for entry = [10 20; 8 52]
                testCase.verifyLessThanOrEqual(pValueOfRankSum(entry(1), entry(2)), 0.05);
                testCase.verifyGreaterThan(pValueOfRankSum(entry(1), entry(2) + 1), 0.05);
            end
        end

        function directionAndUnitDoNotMatter(testCase)
            differences = [0.3 -0.1 0.7 0.9 -0.2 0.5 1.1];
            expected = calculateSignedRankPValue(differences);
            testCase.verifyEqual(calculateSignedRankPValue(-differences), expected);
            testCase.verifyEqual(calculateSignedRankPValue(1000 * differences), expected);
        end

        function zerosAndEqualSizesAreHandled(testCase)
            testCase.verifyEqual(calculateSignedRankPValue([0 0 0]), 1);
            testCase.verifyEqual(calculateSignedRankPValue([0 1 2 3]), calculateSignedRankPValue([1 2 3]));
            % Three equal sizes share the rank 2: only the number of signs counts.
            testCase.verifyEqual(calculateSignedRankPValue([5 5 5]), 2 / 8);
            testCase.verifyEqual(calculateSignedRankPValue([5 5 -5]), 1);
        end

        function falseAlarmsAreAsRareAsPromised(testCase)
            % Without any real difference, at most 5 % of the tests may be significant.
            stream = RandStream("Threefry", "Seed", 6);
            isAlarm = false(2000, 1);
            for study = 1:numel(isAlarm)
                isAlarm(study) = calculateSignedRankPValue(randn(stream, 12, 1)) < 0.05;
            end
            testCase.verifyEqual(mean(isAlarm), 0.047, AbsTol=0.015);
        end

        function tooManyValuesAreRejected(testCase)
            testCase.verifyError(@() calculateSignedRankPValue(1:51), ...
                "fuzzyPitch:calculateSignedRankPValue:tooManyValues");
        end

        function correctionFollowsHolm(testCase)
            % Sorted 0.01, 0.02, 0.03, 0.04 times 4, 3, 2, 1, never falling.
            testCase.verifyEqual(adjustPValues([0.04; 0.01; 0.03; 0.02]), ...
                [0.06; 0.04; 0.06; 0.06], AbsTol=1e-12);
            testCase.verifyEqual(adjustPValues(0.03), 0.03);
            testCase.verifyEqual(adjustPValues([0.6 0.7]), [1 1]);
        end
    end
end

function pValue = pValueOfRankSum(count, smallerSum)
%PVALUEOFRANKSUM Build differences whose negative ranks add up to a given sum.
differences = 1:count;
for rank = count:-1:1
    if rank <= smallerSum
        differences(rank) = -rank;
        smallerSum = smallerSum - rank;
    end
end
pValue = calculateSignedRankPValue(differences);
end
