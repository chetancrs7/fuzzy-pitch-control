classdef FuzzyControllerTest < matlab.unittest.TestCase
    %FUZZYCONTROLLERTEST Check single updates and the memory of the controller.
    %   Rotor speeds are prescribed here, so nothing reacts to the commands. The
    %   whole class needs Fuzzy Logic Toolbox and is skipped without it.

    properties
        Config
        Controller
        Reference
    end

    properties (TestParameter)
        invalidNumber = {NaN, Inf, -Inf}
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/controllers", "src/fis"])));
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            testCase.Config = fuzzyConfig();
            testCase.Controller = createFuzzyController();
            testCase.Reference = turbineConfig().reference.ratedRotorSpeedRpm * 2 * pi / 60;
        end
    end

    methods (Test)
        function firstUpdateUsesAnErrorRateOfZero(testCase)
            state = testCase.update(testCase.Controller.initialState, 0.05, 0);
            testCase.verifyEqual(state.speedErrorRate, 0);
            testCase.verifyEqual(state.speedError, 0.05, AbsTol=1e-12);
        end

        function errorRateUsesTheRealTimeBetweenUpdates(testCase)
            % Uneven spacing shows that the step is measured and not assumed.
            state = testCase.update(testCase.Controller.initialState, 0.010, 2.0);
            state = testCase.update(state, 0.012, 2.1);
            testCase.verifyEqual(state.speedErrorRate, 0.02, AbsTol=1e-10);
            state = testCase.update(state, 0.007, 2.6);
            testCase.verifyEqual(state.speedErrorRate, -0.01, AbsTol=1e-10);
        end

        function everyStepUsesTheExistingFunctions(testCase)
            state = testCase.update(testCase.Controller.initialState, 0.030, 0);
            [state, command] = testCase.update(state, 0.0305, 0.05); % rate 0.01 rad/s^2

            [errorNorm, rateNorm] = normalizeFuzzyInputs(testCase.Config, 0.0305, 0.01);
            output = evalfis(createPitchFIS(), [errorNorm, rateNorm]);
            testCase.verifyEqual(state.speedErrorNorm, errorNorm, AbsTol=1e-10);
            testCase.verifyEqual(state.errorRateNorm, rateNorm, AbsTol=1e-10);
            testCase.verifyEqual(state.pitchRateCommandNorm, output, AbsTol=1e-10);
            testCase.verifyEqual(command, scalePitchRateOutput(testCase.Config, output), AbsTol=1e-9);
            testCase.verifyEqual(state.pitchRateCommandDeg, command);
        end

        function commandHasTheRightDirection(testCase)
            initial = testCase.Controller.initialState;
            [~, tooSlow] = testCase.update(initial, -0.05, 0);
            [~, atReference] = testCase.update(initial, 0, 0);
            [~, tooFast] = testCase.update(initial, 0.05, 0);
            testCase.verifyLessThan(tooSlow, 0);
            testCase.verifyEqual(atReference, 0, AbsTol=1e-12);
            testCase.verifyGreaterThan(tooFast, 0);
        end

        function risingErrorGivesMorePitchThanFallingError(testCase)
            % The rotor is 0.05 rad/s too fast in both cases.
            earlier = testCase.update(testCase.Controller.initialState, 0.045, 0);
            [~, rising] = testCase.update(earlier, 0.05, 0.1);
            earlier = testCase.update(testCase.Controller.initialState, 0.055, 0);
            [~, falling] = testCase.update(earlier, 0.05, 0.1);
            testCase.verifyGreaterThan(rising, falling);
            testCase.verifyGreaterThan(falling, 0);
        end

        function extremeSpeedsStayInTheNormalisedRange(testCase)
            [state, command] = testCase.update(testCase.Controller.initialState, 5, 0);
            testCase.verifyEqual(state.speedErrorNorm, 1);
            [state, commandAfterDrop] = testCase.update(state, -testCase.Reference, 0.0125);
            testCase.verifyEqual([state.speedErrorNorm, state.errorRateNorm], [-1 -1]);
            testCase.verifyTrue(all(isfinite([command, commandAfterDrop])));
        end

        function oneControllerServesSeveralSimulations(testCase)
            % Alternating between two rotors must not mix their memories.
            alone = testCase.update(testCase.Controller.initialState, 0.02, 0);
            alone = testCase.update(alone, 0.03, 0.1);

            first = testCase.update(testCase.Controller.initialState, 0.02, 0);
            other = testCase.update(testCase.Controller.initialState, -0.06, 5);
            first = testCase.update(first, 0.03, 0.1);
            testCase.verifyEqual(first, alone);
            testCase.verifyEqual(other.time, 5);
        end

        function timeMustIncrease(testCase)
            state = testCase.update(testCase.Controller.initialState, 0.01, 1);
            for time = [1 0.5]
                testCase.verifyError(@() testCase.update(state, 0.01, time), ...
                    "fuzzyPitch:updateFuzzyController:timeNotIncreasing");
            end
        end

        function invalidInputsAreRejected(testCase, invalidNumber)
            update = testCase.Controller.update;
            state = testCase.Controller.initialState;
            for inputs = {{invalidNumber, 1.2, 0}, {1.2, invalidNumber, 0}, {1.2, 1.2, invalidNumber}}
                testCase.verifyError(@() update(state, inputs{1}{:}), ...
                    "MATLAB:validators:mustBeFinite");
            end
        end

        function impossibleSpeedsAreRejected(testCase)
            update = testCase.Controller.update;
            state = testCase.Controller.initialState;
            testCase.verifyError(@() update(state, -0.1, 1.2, 0), "MATLAB:validators:mustBeNonnegative");
            testCase.verifyError(@() update(state, 1.2, 0, 0), "MATLAB:validators:mustBePositive");
        end
    end

    methods (Access = private)
        function [state, command] = update(testCase, state, speedError, time)
            [state, command] = testCase.Controller.update( ...
                state, testCase.Reference + speedError, testCase.Reference, time);
        end
    end
end
