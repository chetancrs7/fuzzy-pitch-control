classdef PitchFISTest < matlab.unittest.TestCase
    %PITCHFISTEST Check the structure and membership functions of the system.
    %   There are no rules yet, so no test asks the system for a decision.
    %   The tests are skipped where Fuzzy Logic Toolbox is not installed.

    properties
        System
    end

    properties (TestParameter)
        % Group, position and expected contents of every variable.
        variable = struct( ...
            "speedError", {{"Inputs", 1, "speed_error_norm", ...
                ["Negative", "Zero", "Positive"], ["trapmf", "trimf", "trapmf"]}}, ...
            "errorRate", {{"Inputs", 2, "error_rate_norm", ...
                ["Falling", "Stable", "Rising"], ["trapmf", "trimf", "trapmf"]}}, ...
            "pitchRateCommand", {{"Outputs", 1, "pitch_rate_command_norm", ...
                ["DecreaseFast", "Decrease", "Hold", "Increase", "IncreaseFast"], ...
                ["trapmf", "trimf", "trimf", "trimf", "trapmf"]}})
    end

    properties (Constant)
        Values = linspace(-1, 1, 2001)
    end

    methods (TestClassSetup)
        function buildSystem(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/fis"])));
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            testCase.System = createPitchFIS();
        end
    end

    methods (Test)
        function systemIsTypeOneMamdani(testCase)
            % Type-2 and Sugeno systems have other classes.
            testCase.verifyClass(testCase.System, "mamfis");
            testCase.verifyEqual(testCase.System.Name, "WindTurbinePitchController");
        end

        function systemHasTwoInputsAndOneOutput(testCase)
            testCase.verifyNumElements(testCase.System.Inputs, 2);
            testCase.verifyNumElements(testCase.System.Outputs, 1);
        end

        function inferenceMethodsAreSet(testCase)
            testCase.verifyEqual(testCase.System.AndMethod, "min");
            testCase.verifyEqual(testCase.System.OrMethod, "max");
            testCase.verifyEqual(testCase.System.ImplicationMethod, "min");
            testCase.verifyEqual(testCase.System.AggregationMethod, "max");
            testCase.verifyEqual(testCase.System.DefuzzificationMethod, "centroid");
        end

        function systemHasNoRules(testCase)
            testCase.verifyEmpty(testCase.System.Rules);
        end

        function variableHasTheExpectedFunctions(testCase, variable)
            [group, position, name, labels, types] = variable{:};
            actual = testCase.System.(group)(position);
            testCase.verifyEqual(actual.Name, name);
            testCase.verifyEqual(actual.Range, [-1 1]);
            testCase.verifyEqual([actual.MembershipFunctions.Name], labels);
            testCase.verifyEqual([actual.MembershipFunctions.Type], types);
        end

        function membershipStaysBetweenZeroAndOne(testCase, variable)
            degrees = testCase.evaluate(variable);
            testCase.verifyGreaterThanOrEqual(degrees, 0);
            testCase.verifyLessThanOrEqual(degrees, 1);
        end

        function everyValueIsCovered(testCase, variable)
            % Somewhere, one function must describe each value at least half.
            strongest = max(testCase.evaluate(variable), [], 1);
            testCase.verifyGreaterThanOrEqual(strongest, 0.5 - 1e-12);
        end

        function neighboursBlendEvenly(testCase, variable)
            % The degrees add up to 1, and never more than two overlap.
            degrees = testCase.evaluate(variable);
            testCase.verifyEqual(sum(degrees, 1), ones(size(testCase.Values)), AbsTol=1e-12);
            testCase.verifyLessThanOrEqual(sum(degrees > 1e-12, 1), 2);
        end

        function everyNeighbourPairOverlaps(testCase, variable)
            degrees = testCase.evaluate(variable);
            for index = 2:height(degrees)
                shared = min(degrees(index - 1, :), degrees(index, :));
                testCase.verifyEqual(max(shared), 0.5, AbsTol=1e-3);
            end
        end

        function endsBelongOnlyToTheOuterFunctions(testCase, variable)
            degrees = testCase.evaluate(variable);
            testCase.verifyEqual(degrees(:, 1), [1; zeros(height(degrees) - 1, 1)]);
            testCase.verifyEqual(degrees(:, end), [zeros(height(degrees) - 1, 1); 1]);
        end

        function zeroBelongsOnlyToTheMiddleFunction(testCase, variable)
            degrees = testCase.evaluate(variable);
            expected = zeros(height(degrees), 1);
            expected((height(degrees) + 1) / 2) = 1;
            testCase.verifyEqual(degrees(:, testCase.Values == 0), expected, AbsTol=1e-12);
        end

        function functionsAreSymmetric(testCase, variable)
            % Too fast and too slow must be described in the same way.
            degrees = testCase.evaluate(variable);
            testCase.verifyEqual(degrees, rot90(degrees, 2), AbsTol=1e-12);
        end

        function knownDegreesAreReproduced(testCase)
            % A speed error of 0.3 is halfway between Zero and Positive.
            functions = testCase.System.Inputs(1).MembershipFunctions;
            testCase.verifyEqual(evalmf(functions(2), 0.3), 0.5, AbsTol=1e-12);
            testCase.verifyEqual(evalmf(functions(3), 0.3), 0.5, AbsTol=1e-12);
            testCase.verifyEqual(evalmf(functions(3), 0.6), 1, AbsTol=1e-12);
        end

        function changedConfigurationChangesTheSystem(testCase)
            config = fuzzyConfig();
            config.inference.andMethod = "prod";
            config.variables.speedError.membershipFunctions(2).parameters = [-0.5 0 0.5];
            system = createPitchFIS(config);
            testCase.verifyEqual(system.AndMethod, "prod");
            testCase.verifyEqual(system.Inputs(1).MembershipFunctions(2).Parameters, [-0.5 0 0.5]);
        end

        function invalidConfigurationIsRejected(testCase)
            config = fuzzyConfig();
            config.scaling.maxSpeedError = 0;
            testCase.verifyError(@() createPitchFIS(config), ...
                "fuzzyPitch:validateFuzzyConfiguration:invalidValue");
        end
    end

    methods (Access = private)
        function degrees = evaluate(testCase, variable)
            % One row per membership function, one column per value.
            functions = testCase.System.(variable{1})(variable{2}).MembershipFunctions;
            degrees = zeros(numel(functions), numel(testCase.Values));
            for index = 1:numel(functions)
                degrees(index, :) = evalmf(functions(index), testCase.Values);
            end
        end
    end
end
