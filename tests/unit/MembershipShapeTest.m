classdef MembershipShapeTest < matlab.unittest.TestCase
    %MEMBERSHIPSHAPETEST Check that the tuning can only build usable functions.

    properties
        Config
        Settings
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/fis", ...
                "src/optimisation", "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Config = fuzzyConfig();
            testCase.Settings = optimisationConfig();
        end
    end

    methods (Test)
        function originalShapeSurvivesTheRoundTrip(testCase)
            shape = getMembershipShape(testCase.Config);
            expected = struct("errorZeroWidth", 0.6, "errorOuterStart", 0, "rateZeroWidth", 0.6, ...
                "rateOuterStart", 0, "slowPosition", 0.4, "fastPosition", 0.8);
            testCase.verifyEqual(shape, expected);
            testCase.verifyEqual(setMembershipShape(testCase.Config, shape), testCase.Config);
        end

        function oneValueChangesOnlyItsFunctions(testCase)
            config = setMembershipShape(testCase.Config, struct("rateZeroWidth", 0.8));
            testCase.verifyEqual(config.variables.errorRate.membershipFunctions(2).parameters, ...
                [-0.8 0 0.8]);
            config.variables.errorRate = testCase.Config.variables.errorRate;
            testCase.verifyEqual(config, testCase.Config);
        end

        function shapesStaySymmetric(testCase)
            config = setMembershipShape(testCase.Config, struct("errorOuterStart", 0.2, ...
                "errorZeroWidth", 0.5, "slowPosition", 0.25, "fastPosition", 0.7));
            for name = string(fieldnames(config.variables)).'
                functions = config.variables.(name).membershipFunctions;
                for index = 1:numel(functions)
                    mirrored = -flip(functions(end + 1 - index).parameters);
                    testCase.verifyEqual(functions(index).parameters, mirrored, name);
                end
            end
        end

        function rulesAndStructureNeverChange(testCase)
            values = [0.8 0.1 0.5 0.15 0.3 0.7];
            config = applyParameters(testCase.Config, ...
                testCase.Settings.searches.fuzzyShape.parameters, values);
            testCase.verifyEqual(config.rules, testCase.Config.rules);
            testCase.verifyEqual(config.inference, testCase.Config.inference);
            fis = createPitchFIS(config);
            testCase.verifyEqual(arrayfun(@(input) numel(input.MembershipFunctions), fis.Inputs), [3 3]);
            testCase.verifyNumElements(fis.Outputs.MembershipFunctions, 5);
            testCase.verifyNumElements(fis.Rules, 9);
        end

        function overlapHasKnownValues(testCase)
            overlap = @(config, name) calculateMembershipOverlap(config.variables.(name));
            testCase.verifyEqual(overlap(testCase.Config, "speedError"), [0.5 0.5], AbsTol=1e-12);
            testCase.verifyEqual(overlap(testCase.Config, "pitchRateCommand"), ...
                0.5 * ones(1, 4), AbsTol=1e-12);
            % Zero ends at 0.4, and Positive rises from 0.2 to 0.6:
            % 1 - x / 0.4 = (x - 0.2) / 0.4 at x = 0.3, where both are 0.25.
            config = setMembershipShape(testCase.Config, ...
                struct("errorZeroWidth", 0.4, "errorOuterStart", 0.2));
            testCase.verifyEqual(overlap(config, "speedError"), [0.25 0.25], AbsTol=1e-12);
        end

        function gapsAndWrongOrderAreRejected(testCase)
            limits = testCase.Settings.limits;
            [isAccepted, reason] = checkCandidate("fuzzy", testCase.Config, limits);
            testCase.verifyTrue(isAccepted);
            testCase.verifyEqual(reason, "");

            narrow = setMembershipShape(testCase.Config, ...
                struct("errorZeroWidth", 0.3, "errorOuterStart", 0.3));
            [isAccepted, reason] = checkCandidate("fuzzy", narrow, limits);
            testCase.verifyFalse(isAccepted);
            testCase.verifySubstring(reason, "speedError");

            wrongOrder = setMembershipShape(testCase.Config, ...
                struct("slowPosition", 0.6, "fastPosition", 0.5));
            testCase.verifyFalse(checkCandidate("fuzzy", wrongOrder, limits));
        end

        function everyAcceptedSampleCoversTheWholeRange(testCase)
            % Examines what the search could really propose.
            search = testCase.Settings.searches.fuzzyShape;
            values = convertFromUnitRange(search.parameters, ...
                sampleCandidates(numel(search.parameters), 200, 5));
            points = linspace(-1, 1, 401);
            acceptedCount = 0;
            for index = 1:height(values)
                config = applyParameters(testCase.Config, search.parameters, values(index, :));
                if ~checkCandidate("fuzzy", config, testCase.Settings.limits)
                    continue
                end
                acceptedCount = acceptedCount + 1;
                for name = ["speedError", "errorRate", "pitchRateCommand"]
                    degrees = evaluateFunctions(config.variables.(name), points);
                    testCase.assertGreaterThanOrEqual(min(max(degrees)), 0.25 - 1e-9);
                end
            end
            testCase.verifyGreaterThan(acceptedCount, 50);
        end

        function outputStaysInItsUniverseAndRestsAtZero(testCase)
            search = testCase.Settings.searches.fuzzyShape;
            values = convertFromUnitRange(search.parameters, ...
                sampleCandidates(numel(search.parameters), 12, 6));
            [speedError, errorRate] = meshgrid(linspace(-1, 1, 15));
            options = evalfisOptions(OutOfRangeInputValueMessage="error");
            for index = 1:height(values)
                config = applyParameters(testCase.Config, search.parameters, values(index, :));
                if ~checkCandidate("fuzzy", config, testCase.Settings.limits)
                    continue
                end
                fis = createPitchFIS(config);
                output = evalfis(fis, [speedError(:), errorRate(:)], options);
                testCase.verifyTrue(all(isfinite(output)) && all(abs(output) <= 1));
                testCase.verifyEqual(evalfis(fis, [0 0]), 0, AbsTol=1e-12);
            end
        end

        function movingTheCornerEqualsAnotherScale(testCase)
            % The reason why the corner at 0.6 is not a search parameter: half the
            % corner and twice the scale give the same degree for every speed error.
            speedErrors = linspace(-0.3, 0.3, 301);
            variable = testCase.Config.variables.speedError;
            scale = testCase.Config.scaling.maxSpeedError;
            normalise = @(limit) min(max(speedErrors / limit, -1), 1);
            expected = evaluateFunctions(variable, normalise(scale));

            variable.membershipFunctions(1).parameters = [-1 -1 -0.3 0];
            variable.membershipFunctions(2).parameters = [-0.3 0 0.3];
            variable.membershipFunctions(3).parameters = [0 0.3 1 1];
            testCase.verifyEqual(evaluateFunctions(variable, normalise(2 * scale)), ...
                expected, AbsTol=1e-12);
        end

        function unknownShapeValueIsRejected(testCase)
            testCase.verifyError(@() setMembershipShape(testCase.Config, struct("width", 1)), ...
                "fuzzyPitch:setMembershipShape:unknownField");
        end
    end
end

function degrees = evaluateFunctions(variable, points)
%EVALUATEFUNCTIONS Degree of every function (rows) at every point (columns).
functions = variable.membershipFunctions;
degrees = zeros(numel(functions), numel(points));
for index = 1:numel(functions)
    corners = functions(index).parameters;
    if functions(index).type == "trimf"
        degrees(index, :) = trimf(points, corners);
    else
        degrees(index, :) = trapmf(points, corners);
    end
end
end
