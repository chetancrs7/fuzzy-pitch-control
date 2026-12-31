classdef FuzzyRuleBaseTest < matlab.unittest.TestCase
    %FUZZYRULEBASETEST Check the nine rules and the decisions they produce.
    %   Every test gives the system single inputs. Nothing reacts to the
    %   commands, so these tests say nothing about stability or performance.
    %   The tests are skipped where Fuzzy Logic Toolbox is not installed.

    properties
        System
        SpeedError  % Grid of normalised inputs, the error along the columns
        ErrorRate
        Command     % Output for every grid point
    end

    properties (TestParameter)
        % The intended design, written out here and not read from the
        % configuration: words, a point where both are fully true, and command.
        rule = struct( ...
            "tooSlowAndFalling", {{"Negative", "Falling", [-0.8 -0.8], "Decrease"}}, ...
            "tooSlowAndStable",  {{"Negative", "Stable",  [-0.8  0.0], "Decrease"}}, ...
            "tooSlowAndRising",  {{"Negative", "Rising",  [-0.8  0.8], "Hold"}}, ...
            "ratedAndFalling",   {{"Zero",     "Falling", [ 0.0 -0.8], "Hold"}}, ...
            "ratedAndStable",    {{"Zero",     "Stable",  [ 0.0  0.0], "Hold"}}, ...
            "ratedAndRising",    {{"Zero",     "Rising",  [ 0.0  0.8], "Increase"}}, ...
            "tooFastAndFalling", {{"Positive", "Falling", [ 0.8 -0.8], "Increase"}}, ...
            "tooFastAndStable",  {{"Positive", "Stable",  [ 0.8  0.0], "IncreaseFast"}}, ...
            "tooFastAndRising",  {{"Positive", "Rising",  [ 0.8  0.8], "IncreaseFast"}})
        boundaryError = {-1, -0.6, 0, 0.6, 1}
        boundaryRate = {-1, -0.6, 0, 0.6, 1}
    end

    methods (TestClassSetup)
        function buildSystem(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/fis"])));
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            testCase.System = createPitchFIS();

            [testCase.SpeedError, testCase.ErrorRate] = meshgrid(linspace(-1, 1, 101));
            testCase.Command = reshape(evalfis(testCase.System, ...
                [testCase.SpeedError(:), testCase.ErrorRate(:)]), size(testCase.SpeedError));
        end
    end

    methods (Test)
        % --- Structure of the rules ---

        function thereAreExactlyNineRules(testCase)
            testCase.verifyNumElements(testCase.System.Rules, 9);
        end

        function everyCombinationHasOneRule(testCase)
            combinations = vertcat(testCase.System.Rules.Antecedent);
            [rate, error] = meshgrid(1:3);
            testCase.verifyEqual(sortrows(combinations), sortrows([error(:), rate(:)]));
        end

        function ruleHasTheIntendedWords(testCase, rule)
            [errorWord, rateWord, ~, commandWord] = rule{:};
            errorIndex = testCase.findWord(testCase.System.Inputs(1), errorWord);
            rateIndex = testCase.findWord(testCase.System.Inputs(2), rateWord);
            commandIndex = testCase.findWord(testCase.System.Outputs(1), commandWord);

            combinations = vertcat(testCase.System.Rules.Antecedent);
            isRule = ismember(combinations, [errorIndex, rateIndex], "rows");
            testCase.assertEqual(nnz(isRule), 1);
            testCase.verifyEqual(testCase.System.Rules(isRule).Consequent, commandIndex);
        end

        function allRulesCountEqually(testCase)
            testCase.verifyEqual([testCase.System.Rules.Weight], ones(1, 9));
        end

        function allRulesUseAnd(testCase)
            % The toolbox stores AND as 1 and OR as 2.
            testCase.verifyEqual([testCase.System.Rules.Connection], ones(1, 9));
        end

        % --- Decisions ---

        function ruleDecidesWhereItsWordsAreFullyTrue(testCase, rule)
            [~, ~, inputs, commandWord] = rule{:};
            % Balance point of each complete output shape. For IncreaseFast it
            % is 47/60 = 0.783, and not the middle of its flat part at 0.9.
            balancePoints = struct("Decrease", -0.4, "Hold", 0, "Increase", 0.4, ...
                "IncreaseFast", 47 / 60);
            % 101 sample points shift the balance point slightly.
            testCase.verifyEqual(evalfis(testCase.System, inputs), ...
                balancePoints.(commandWord), AbsTol=0.01);
        end

        function inferenceMatchesACalculationByHand(testCase)
            % Repeats the inference without the toolbox, at random inputs.
            stream = RandStream("twister", Seed=5);
            inputs = 2 * rand(stream, 200, 2) - 1;
            expected = zeros(200, 1);
            for index = 1:200
                expected(index) = inferByHand(inputs(index, 1), inputs(index, 2));
            end
            testCase.verifyEqual(evalfis(testCase.System, inputs), expected, AbsTol=1e-10);
        end

        function boundaryInputsGiveUsableOutputs(testCase, boundaryError, boundaryRate)
            % EVALFIS warns when an input is out of range or no rule applies.
            output = testCase.verifyWarningFree( ...
                @() evalfis(testCase.System, [boundaryError, boundaryRate]));
            testCase.verifyTrue(isfinite(output));
            testCase.verifyLessThanOrEqual(abs(output), 1);
        end

        function outputsAreFiniteAndInRange(testCase)
            testCase.verifyTrue(all(isfinite(testCase.Command), "all"));
            testCase.verifyGreaterThanOrEqual(testCase.Command, -1);
            testCase.verifyLessThanOrEqual(testCase.Command, 1);
        end

        function bladesRestWhenNothingIsWrong(testCase)
            testCase.verifyEqual(evalfis(testCase.System, [0 0]), 0, AbsTol=1e-12);
        end

        function strongGustGivesTheStrongestCommand(testCase)
            % Values far beyond the scaling range are clipped before.
            [errorNorm, rateNorm] = normalizeFuzzyInputs(fuzzyConfig(), 5, 5);
            testCase.verifyEqual(evalfis(testCase.System, [errorNorm, rateNorm]), ...
                max(testCase.Command, [], "all"), AbsTol=1e-12);
        end

        function directionIsRightWhenBothInputsAgree(testCase)
            isTooFastAndRising = testCase.SpeedError >= 0 & testCase.ErrorRate >= 0;
            isTooSlowAndFalling = testCase.SpeedError <= 0 & testCase.ErrorRate <= 0;
            testCase.verifyGreaterThanOrEqual(testCase.Command(isTooFastAndRising), -1e-12);
            testCase.verifyLessThanOrEqual(testCase.Command(isTooSlowAndFalling), 1e-12);
        end

        function smallErrorsAlreadyMoveTheBlades(testCase)
            testCase.verifyGreaterThan(evalfis(testCase.System, [0.01 0]), 0);
            testCase.verifyLessThan(evalfis(testCase.System, [-0.01 0]), 0);
        end

        function fallingTrendSoftensTheReaction(testCase)
            % A rotor that is too fast but already slowing down needs less.
            outputs = evalfis(testCase.System, [0.8 0; 0.8 -0.8]);
            testCase.verifyLessThan(outputs(2), outputs(1));
            testCase.verifyGreaterThan(outputs(2), 0);
        end

        function recoveringRotorIsLeftAlone(testCase)
            % Too slow but speeding up equally strongly.
            values = [0.2; 0.5; 0.8; 1];
            testCase.verifyEqual(evalfis(testCase.System, [-values, values]), ...
                zeros(4, 1), AbsTol=1e-12);
        end

        function largerErrorNeverWeakensTheCommand(testCase)
            testCase.verifyGreaterThanOrEqual(diff(testCase.Command, 1, 2), -1e-12);
        end

        function outputHasNoJumps(testCase)
            % A jump would keep its size when the steps become smaller. A
            % steep but continuous slope shrinks with them.
            values = linspace(-1, 1, 2001).';                   % steps of 0.001
            for fixed = -1:0.2:1
                other = repmat(fixed, size(values));
                alongError = evalfis(testCase.System, [values, other]);
                alongRate = evalfis(testCase.System, [other, values]);
                testCase.verifyLessThan(abs(diff([alongError, alongRate])), 0.01);
            end
        end

        function knownDipAlongTheTrendStaysSmall(testCase)
            % KNOWN WEAKNESS: at a speed error near 0.5, a growing trend first
            % weakens the command, by up to 0.08. The control surface analysis
            % explains it. This test fails if a change makes it worse. If a
            % change removes it, tighten the limit and update the document.
            dip = max(cummax(testCase.Command, 1) - testCase.Command, [], "all");
            testCase.verifyGreaterThan(dip, 0.01);
            testCase.verifyLessThan(dip, 0.085);
        end

        % --- Construction ---

        function changedMatrixChangesTheRule(testCase)
            config = fuzzyConfig();
            config.rules.commands(1, 1) = "DecreaseFast";
            config.rules.weights(1, 1) = 0.5;
            system = createPitchFIS(config);
            testCase.verifyEqual(system.Rules(1).Consequent, 1);
            testCase.verifyEqual(system.Rules(1).Weight, 0.5);
            testCase.verifyEqual(system.Rules(2), testCase.System.Rules(2));
        end

        function rulesCannotBeAddedTwice(testCase)
            testCase.verifyError(@() addPitchRules(testCase.System, fuzzyConfig()), ...
                "fuzzyPitch:addPitchRules:rulesExist");
        end
    end

    methods (Access = private)
        function index = findWord(testCase, variable, word)
            index = find([variable.MembershipFunctions.Name] == word);
            testCase.assertNumElements(index, 1);
        end
    end
end

function output = inferByHand(speedError, errorRate)
%INFERBYHAND Mamdani inference with minimum, maximum and centroid.
%   Uses no function and no value of the project, so that a mistake in one
%   place cannot hide in the other.
lower = @(x) min(max(-x / 0.6, 0), 1);          % Negative or Falling
middle = @(x) max(1 - abs(x) / 0.6, 0);         % Zero or Stable
upper = @(x) min(max(x / 0.6, 0), 1);           % Positive or Rising
errorDegrees = [lower(speedError), middle(speedError), upper(speedError)];
rateDegrees = [lower(errorRate), middle(errorRate), upper(errorRate)];

y = linspace(-1, 1, 101);
triangle = @(centre) max(1 - abs(y - centre) / 0.4, 0);
shapes = {triangle(-0.4), triangle(0), triangle(0.4), min(max((y - 0.4) / 0.4, 0), 1)};
commands = [1 1 2; 2 2 3; 3 4 4];               % 1 Decrease ... 4 IncreaseFast

combined = zeros(size(y));
for row = 1:3
    for column = 1:3
        strength = min(errorDegrees(row), rateDegrees(column));
        combined = max(combined, min(shapes{commands(row, column)}, strength));
    end
end
output = sum(y .* combined) / sum(combined);
end
