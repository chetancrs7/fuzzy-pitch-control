classdef PidControllerTest < matlab.unittest.TestCase
    %PIDCONTROLLERTEST Check each part, the limits and the memory of the PID.
    %   Rotor speeds are prescribed here, so nothing reacts to the commands.
    %   Most tests switch single parts off to see the others alone, and use round
    %   gains so that the expected values can be calculated by hand.

    properties
        Reference
    end

    properties (Constant)
        TimeStep = 0.0125 % s
    end

    properties (TestParameter)
        invalidNumber = {NaN, Inf, -Inf}
        direction = {-1, 1}
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/controllers"])));
            testCase.Reference = turbineConfig().reference.ratedRotorSpeedRpm * 2 * pi / 60;
        end
    end

    methods (Test) % The three parts
        function proportionalPartFollowsTheError(testCase, direction)
            config = withGains(10, 0, 0);
            for speedError = direction * [0 0.01 0.05 0.2]
                [states, commands] = testCase.feed(config, [0; speedError], [0; 1]);
                testCase.verifyEqual(commands(2), 10 * speedError, AbsTol=1e-10);
                testCase.verifyEqual(states(2).proportionalDeg, commands(2), AbsTol=1e-12);
            end
        end

        function aFastRotorTurnsTheBladesTowardsFeather(testCase)
            % The sign decides between regulating and destroying the turbine, so
            % it is checked for every part alone.
            tooFast = [0; 0.01; 0.03];
            time = [0; 1; 2];
            for config = [withGains(10, 0, 0), withGains(0, 10, 0), withGains(0, 0, 10)]
                [~, commands] = testCase.feed(config, tooFast, time);
                testCase.verifyGreaterThan(commands(end), 0);
                [~, commands] = testCase.feed(config, -tooFast, time);
                testCase.verifyLessThan(commands(end), 0);
            end
        end

        function integralPartAddsUpTheError(testCase)
            % 0.02 rad/s for 10 s and a gain of 3 give 0.6 deg/s.
            time = (0:testCase.TimeStep:10).';
            [states, commands] = testCase.feed(withGains(0, 3, 0), 0.02 * ones(size(time)), time);
            testCase.verifyEqual(commands(end), 0.6, AbsTol=1e-10);
            testCase.verifyEqual([states.integralDeg].', 3 * 0.02 * time, AbsTol=1e-10);
        end

        function integralPartRemainsWhenTheErrorIsGone(testCase)
            [states, ~] = testCase.feed(withGains(0, 3, 0), [0.02; 0.02; 0; 0], [0; 1; 2; 3]);
            testCase.verifyEqual([states.integralDeg], [0 0.06 0.06 0.06], AbsTol=1e-12);
        end

        function integralDoesNotDependOnTheTimeStep(testCase)
            finalValue = zeros(1, 3);
            timeSteps = [0.05 0.0125 0.1];
            for index = 1:3
                time = (0:timeSteps(index):5).';
                states = testCase.feed(withGains(0, 3, 0), 0.01 * ones(size(time)), time);
                finalValue(index) = states(end).integralDeg;
            end
            testCase.verifyEqual(finalValue, 0.15 * ones(1, 3), AbsTol=1e-10);
        end

        function derivativePartFollowsTheTrend(testCase)
            % Uneven spacing shows that the step is measured and not assumed.
            config = withGains(0, 0, 10);
            config.derivativeFilterTime = 0;
            states = testCase.feed(config, [0.010; 0.012; 0.007], [2.0; 2.1; 2.6]);
            testCase.verifyEqual([states.speedErrorRate], [0 0.02 -0.01], AbsTol=1e-10);
            testCase.verifyEqual([states.derivativeDeg], [0 0.2 -0.1], AbsTol=1e-9);
        end

        function commandIsTheSumOfTheParts(testCase)
            time = (0:testCase.TimeStep:3).';
            [states, commands] = testCase.feed(pidConfig(), 0.02 * sin(time), time);
            total = [states.proportionalDeg] + [states.integralDeg] + [states.derivativeDeg];
            testCase.verifyEqual(commands.', total, AbsTol=1e-12);
            testCase.verifyFalse(any([states.isOutputLimited]));
        end
    end

    methods (Test) % Derivative filter
        function filterFollowsAFirstOrderLag(testCase)
            % From the second update on, the true rate is constant. The filter
            % must reach 1 - exp(-t / filter time) of it.
            config = withGains(0, 0, 10);
            config.derivativeFilterTime = 0.1;
            time = (0:testCase.TimeStep:0.5).';
            states = testCase.feed(config, 0.02 * time, time);
            testCase.verifyEqual([states.filteredErrorRate].', 0.02 * (1 - exp(-time / 0.1)), AbsTol=1e-10);
        end

        function filterReducesASingleWrongMeasurement(testCase)
            config = withGains(0, 0, 10);
            speedError = zeros(20, 1);
            speedError(10) = 0.001;
            time = (0:19).' * testCase.TimeStep;
            highest = zeros(1, 3);
            filterTimes = [0 0.1 0.3];
            for index = 1:3
                config.derivativeFilterTime = filterTimes(index);
                [~, commands] = testCase.feed(config, speedError, time);
                highest(index) = max(abs(commands));
            end
            testCase.verifyEqual(highest, 10 * 0.001 / testCase.TimeStep * ...
                [1, 1 - exp(-testCase.TimeStep ./ [0.1 0.3])], RelTol=1e-9);
        end

        function filterKeepsAConstantTrend(testCase)
            config = withGains(0, 0, 10);
            time = (0:testCase.TimeStep:2).';
            states = testCase.feed(config, 0.02 * time, time);
            testCase.verifyEqual(states(end).filteredErrorRate, 0.02, RelTol=1e-6);
        end
    end

    methods (Test) % Limits and anti-windup
        function outputStaysWithinTheLimit(testCase, direction)
            config = withGains(100, 0, 0);
            [states, commands] = testCase.feed(config, direction * [0.01; 0.5; 1], [0; 1; 2]);
            testCase.verifyEqual(commands.', direction * [1 8 8], AbsTol=1e-10);
            testCase.verifyEqual([states.unlimitedCommandDeg], direction * [1 50 100], AbsTol=1e-9);
            testCase.verifyEqual([states.isOutputLimited], [false true true]);
        end

        function integralStopsWhileTheOutputIsLimited(testCase, direction)
            % 0.2 rad/s already gives more than the limit without the integral.
            time = (0:0.1:60).';
            states = testCase.feed(withoutIntegralLimit(50, 2, 0), direction * 0.2 * ones(size(time)), time);
            testCase.verifyTrue(all([states(2:end).isIntegralHeld]));
            testCase.verifyEqual(states(end).integralDeg, 0);
        end

        function commandLeavesTheLimitAtOnce(testCase, direction)
            % After one minute at the limit, the error changes its sign. With
            % anti-windup, the command follows in the same step. Without it, the
            % integral has reached 24 deg/s and has to be worked off first.
            time = (0:0.1:120).';
            speedError = direction * 0.2 * ones(size(time));
            speedError(time >= 60) = -direction * 0.1;
            config = withoutIntegralLimit(50, 2, 0);
            [~, commands] = testCase.feed(config, speedError, time);
            atChange = find(time >= 60, 1);
            testCase.verifyEqual(commands(atChange - 1), direction * 8);
            testCase.verifyLessThan(direction * commands(atChange), 0);

            config.hasAntiWindup = false;
            [states, commands] = testCase.feed(config, speedError, time);
            testCase.verifyEqual(abs(states(atChange - 1).integralDeg), 24, AbsTol=0.1);
            stillLimited = time(find(direction * commands >= 8, 1, "last")) - 60;
            testCase.verifyGreaterThan(stillLimited, 30);
        end

        function integralMayReturnWhileTheOutputIsLimited(testCase, direction)
            % The integral is too large from before. An error of the other sign
            % must reduce it, although the output is still at the limit.
            config = withoutIntegralLimit(0, 2, 0);
            config.initial.integralDeg = direction * 12;
            states = testCase.feed(config, -direction * 0.5 * ones(4, 1), (0:3).');
            testCase.verifyEqual([states.isOutputLimited], [true true true true]);
            testCase.verifyEqual([states.integralDeg], direction * [12 11 10 9], AbsTol=1e-10);
        end

        function integralNeverExceedsItsOwnLimit(testCase, direction)
            % The output is far from its limit here, so anti-windup is not active.
            config = withGains(0, 1, 0);
            config.integralLimitDeg = 0.5;
            time = (0:0.1:100).';
            states = testCase.feed(config, direction * 0.02 * ones(size(time)), time);
            testCase.verifyEqual(states(end).integralDeg, direction * 0.5);
            testCase.verifyLessThanOrEqual(max(abs([states.integralDeg])), 0.5);
            testCase.verifyFalse(any([states.isIntegralHeld]));
        end
    end

    methods (Test) % First step, memory and reset
        function firstUpdateHasNoTrendAndNoIntegral(testCase)
            states = testCase.feed(pidConfig(), 0.05, 0);
            testCase.verifyEqual(states.speedErrorRate, 0);
            testCase.verifyEqual([states.derivativeDeg, states.integralDeg], [0 0]);
            testCase.verifyEqual(states.pitchRateCommandDeg, ...
                pidConfig().gains.proportional * 0.05, AbsTol=1e-10);
        end

        function startingValuesAreUsed(testCase)
            % An earlier error is taken to be one sample time old.
            config = withGains(0, 2, 10);
            config.derivativeFilterTime = 0;
            config.initial.integralDeg = 0.3;
            config.initial.speedError = 0.010;
            states = testCase.feed(config, 0.012, 5);
            testCase.verifyEqual(states.speedErrorRate, 0.002 / config.sampleTime, AbsTol=1e-9);
            testCase.verifyEqual(states.integralDeg, 0.3 + 2 * 0.012 * config.sampleTime, AbsTol=1e-12);
        end

        function memorySurvivesBetweenUpdates(testCase)
            % Stopping and continuing with the stored state changes nothing.
            time = (0:testCase.TimeStep:2).';
            speedError = 0.03 * sin(3 * time);
            together = testCase.feed(pidConfig(), speedError, time);
            controller = createPidController();
            half = 80;
            first = testCase.feed(controller, speedError(1:half), time(1:half));
            second = testCase.feed(controller, speedError(half + 1:end), time(half + 1:end), first(end));
            testCase.verifyEqual([first; second], together);
        end

        function newStateResetsTheController(testCase)
            controller = createPidController();
            time = (0:0.1:30).';
            fresh = testCase.feed(controller, 0.01, 0);
            used = testCase.feed(controller, 0.2 * ones(size(time)), time);
            testCase.verifyNotEqual(used(end).speedError, controller.initialState.speedError);

            afterReset = testCase.feed(controller, 0.01, 0, controller.initialState);
            testCase.verifyEqual(afterReset, fresh);
            testCase.verifyEqual(createPidControllerState(pidConfig()), controller.initialState);
        end

        function oneControllerServesSeveralSimulations(testCase)
            % Alternating between two rotors must not mix their memories.
            controller = createPidController();
            alone = testCase.feed(controller, [0.02; 0.03], [0; 0.1]);
            first = testCase.feed(controller, 0.02, 0);
            testCase.feed(controller, -0.06, 5);
            first(2, 1) = testCase.feed(controller, 0.03, 0.1, first);
            testCase.verifyEqual(first, alone);
        end
    end

    methods (Test) % Invalid input
        function timeMustIncrease(testCase)
            controller = createPidController();
            state = testCase.feed(controller, 0.01, 1);
            for time = [1 0.5]
                testCase.verifyError(@() testCase.feed(controller, 0.01, time, state), ...
                    "fuzzyPitch:updatePidController:timeNotIncreasing");
            end
        end

        function nonFiniteInputsAreRejected(testCase, invalidNumber)
            controller = createPidController();
            for inputs = {{invalidNumber, 1.2, 0}, {1.2, invalidNumber, 0}, {1.2, 1.2, invalidNumber}}
                testCase.verifyError(@() controller.update(controller.initialState, inputs{1}{:}), ...
                    "MATLAB:validators:mustBeFinite");
            end
        end

        function impossibleSpeedsAreRejected(testCase)
            controller = createPidController();
            state = controller.initialState;
            testCase.verifyError(@() controller.update(state, -0.1, 1.2, 0), ...
                "MATLAB:validators:mustBeNonnegative");
            testCase.verifyError(@() controller.update(state, 1.2, 0, 0), ...
                "MATLAB:validators:mustBePositive");
        end
    end

    methods (Access = private)
        function [states, commands] = feed(testCase, source, speedErrors, times, state)
            %FEED Give prescribed speed errors to a controller, one by one.
            controller = source;
            if ~isfield(source, "update")
                controller = createPidController(source);
            end
            if nargin < 5
                state = controller.initialState;
            end
            states = repmat(state, numel(times), 1);
            commands = zeros(numel(times), 1);
            for index = 1:numel(times)
                [state, commands(index)] = controller.update(state, ...
                    testCase.Reference + speedErrors(index), testCase.Reference, times(index));
                states(index) = state;
            end
        end
    end
end

function config = withGains(proportional, integral, derivative)
%WITHGAINS PID configuration with other gains.
config = pidConfig();
config.gains = struct("proportional", proportional, "integral", integral, "derivative", derivative);
end

function config = withoutIntegralLimit(proportional, integral, derivative)
%WITHOUTINTEGRALLIMIT Only the anti-windup logic can stop the integral.
config = withGains(proportional, integral, derivative);
config.integralLimitDeg = Inf;
end
