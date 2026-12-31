classdef PitchActuatorTest < matlab.unittest.TestCase
    %PITCHACTUATORTEST Check limits, response and numerical behaviour.

    properties
        Actuator
    end

    properties (TestParameter)
        direction = struct("positive", 1, "negative", -1)
        invalidNumber = struct("notANumber", NaN, "infinite", Inf, "negativeInfinite", -Inf)
        invalidTimeStep = struct("zero", 0, "negative", -0.1, "notANumber", NaN, "infinite", Inf)
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/actuator", "src/utilities"])));
            testCase.Actuator = getPitchActuatorParameters();
        end
    end

    methods (Test)
        % --- Pitch rate ---
        function requestWithinTheLimitIsReached(testCase, direction)
            results = testCase.simulateFrom(45, direction * 3, 5);
            % After 5 s, or 17 time constants, 4e-8 of the difference is left.
            testCase.verifyEqual(results.pitchRateDeg(end), direction * 3, AbsTol=1e-6);
            testCase.verifyFalse(any(results.isRateLimited));
            testCase.verifyGreaterThan(direction * diff(results.pitchAngleDeg), 0);
        end

        function excessiveRequestStopsAtTheRateLimit(testCase, direction)
            results = testCase.simulateFrom(45, direction * 20, 5);
            testCase.verifyLessThanOrEqual(abs(results.pitchRateDeg), 8 + 1e-12);
            testCase.verifyEqual(results.pitchRateDeg(end), direction * 8, AbsTol=1e-6);
            testCase.verifyTrue(all(results.isRateLimited(2:end)));
        end

        function requestAtTheRateLimitIsNotReportedAsLimited(testCase, direction)
            state = createPitchActuatorState(testCase.Actuator, pi / 4);
            [~, status] = updatePitchActuator(testCase.Actuator, state, direction * 8);
            testCase.verifyFalse(status.isRateLimited);
            [~, status] = updatePitchActuator(testCase.Actuator, state, direction * 8.001);
            testCase.verifyTrue(status.isRateLimited);
        end

        % --- Pitch angle ---
        function bladesStopExactlyAtTheAngleLimit(testCase, direction)
            [start, limit] = testCase.nearLimit(direction);
            results = testCase.simulateFrom(start, direction * 5, 4);
            testCase.verifyEqual(results.pitchAngle(end), limit);
            testCase.verifyEqual(results.pitchRate(end), 0);
            testCase.verifyTrue(results.isAngleLimited(end));
            testCase.verifyGreaterThanOrEqual(results.pitchAngle, testCase.Actuator.minPitchAngle);
            testCase.verifyLessThanOrEqual(results.pitchAngle, testCase.Actuator.maxPitchAngle);
        end

        function pushingAtTheAngleLimitDoesNotMoveTheBlades(testCase, direction)
            [~, limit] = testCase.nearLimit(direction);
            results = testCase.simulateFrom(rad2deg(limit), direction * 5, 2);
            testCase.verifyEqual(results.pitchAngle, repmat(limit, size(results.time)));
            testCase.verifyEqual(results.pitchRate, zeros(size(results.time)));
            testCase.verifyTrue(all(results.isAngleLimited(2:end)));
        end

        function timeSpentAtTheLimitDoesNotDelayTheReturn(testCase, direction)
            % If anything built up while the blades were held at the limit,
            % ten seconds of pushing would slow down the way back.
            [~, limit] = testCase.nearLimit(direction);
            rested = createPitchActuatorState(testCase.Actuator, limit);
            pushed = rested;
            for step = 1:800
                pushed = updatePitchActuator(testCase.Actuator, pushed, direction * 5);
            end
            rested = updatePitchActuator(testCase.Actuator, rested, -direction * 5);
            [pushed, status] = updatePitchActuator(testCase.Actuator, pushed, -direction * 5);
            testCase.verifyEqual(pushed, rested);
            testCase.verifyGreaterThan(direction * (limit - pushed.pitchAngle), 0);
            testCase.verifyFalse(status.isAngleLimited);
        end

        function restingAtTheAngleLimitIsNotReportedAsLimited(testCase, direction)
            [~, limit] = testCase.nearLimit(direction);
            state = createPitchActuatorState(testCase.Actuator, limit);
            [state, status] = updatePitchActuator(testCase.Actuator, state, 0);
            testCase.verifyEqual(state.pitchAngle, limit);
            testCase.verifyFalse(status.isAngleLimited);
        end

        function changingRequestsNeverBreakALimit(testCase)
            stream = RandStream("mt19937ar", "Seed", 3);
            time = (0:3:240).'; % long enough to cross the whole angle range
            request = createInputProfile(time, 80 * rand(stream, size(time)) - 40, "previous");
            results = testCase.simulateFrom(45, request, 240);
            testCase.verifyTrue(all(isfinite([results.pitchAngle; results.pitchRate])));
            testCase.verifyGreaterThanOrEqual(results.pitchAngleDeg, 0);
            testCase.verifyLessThanOrEqual(results.pitchAngleDeg, 90 + 1e-12);
            testCase.verifyLessThanOrEqual(abs(results.pitchRateDeg), 8 + 1e-12);
            movedRate = diff(results.pitchAngleDeg) ./ diff(results.time);
            testCase.verifyLessThanOrEqual(abs(movedRate), 8 + 1e-9);
            % The test is only useful if the requests reach every limit.
            testCase.verifyTrue(any(results.isRateLimited));
            testCase.verifyTrue(any(results.pitchAngleDeg == 0 & results.isAngleLimited));
            testCase.verifyTrue(any(results.pitchAngleDeg > 89.9 & results.isAngleLimited));
        end

        % --- Response ---
        function stepResponseFollowsTheAnalyticalSolution(testCase, direction)
            results = testCase.simulateFrom(45, direction * 5, 2);
            lag = testCase.Actuator.timeConstant;
            share = 1 - exp(-results.time / lag);
            testCase.verifyEqual(results.pitchRateDeg, direction * 5 * share, AbsTol=1e-10);
            testCase.verifyEqual(results.pitchAngleDeg, ...
                45 + direction * 5 * (results.time - lag * share), AbsTol=1e-10);
        end

        function responseAgreesWithAnIndependentSolver(testCase)
            % Smoothly changing requests, integrated by ode45 step by step.
            requests = 10 * sin(0.7 * (0:0.1:10));
            limit = 8;
            lag = testCase.Actuator.timeConstant;
            expected = [45; 0];
            state = createPitchActuatorState(testCase.Actuator, pi / 4);
            solverOptions = odeset("RelTol", 1e-10, "AbsTol", 1e-12);
            for request = requests
                permitted = max(min(request, limit), -limit);
                [~, solution] = ode45(@(~, y) [y(2); (permitted - y(2)) / lag], ...
                    [0 0.1], expected, solverOptions);
                expected = solution(end, :).';
                state = updatePitchActuator(testCase.Actuator, state, request, 0.1);
            end
            testCase.verifyEqual(rad2deg([state.pitchAngle; state.pitchRate]), ...
                expected, AbsTol=1e-6);
        end

        function zeroRequestAtRestCausesNoMovement(testCase)
            results = testCase.simulateFrom(20, 0, 10);
            testCase.verifyEqual(results.pitchAngle, ...
                repmat(deg2rad(20), size(results.time)));
            testCase.verifyEqual(results.pitchRate, zeros(size(results.time)));
        end

        function movingBladesCoastBeforeTheyStop(testCase)
            % After a zero request, the blades travel rate * time constant.
            state.pitchAngle = deg2rad(20);
            state.pitchRate = deg2rad(4);
            for step = 1:1000
                state = updatePitchActuator(testCase.Actuator, state, 0);
            end
            testCase.verifyEqual(rad2deg(state.pitchAngle), ...
                20 + 4 * testCase.Actuator.timeConstant, AbsTol=1e-9);
            testCase.verifyEqual(state.pitchRate, 0, AbsTol=1e-12);
        end

        function longerTimeConstantRespondsMoreSlowly(testCase)
            rateAfterStep = zeros(1, 3);
            timeConstants = [0.1 0.3 0.5];
            for index = 1:3
                actuator = testCase.Actuator;
                actuator.timeConstant = timeConstants(index);
                results = simulatePitchActuator(actuator, 5, 0.3);
                rateAfterStep(index) = results.pitchRateDeg(end);
            end
            testCase.verifyLessThan(diff(rateAfterStep), 0);
            testCase.verifyEqual(rateAfterStep(2), 5 * (1 - exp(-1)), AbsTol=1e-9);
        end

        function zeroTimeConstantRemovesTheLagButKeepsTheLimits(testCase)
            actuator = testCase.Actuator;
            actuator.timeConstant = 0;
            state = createPitchActuatorState(actuator, pi / 4);
            state = updatePitchActuator(actuator, state, 20, 0.5);
            testCase.verifyEqual(rad2deg([state.pitchRate, state.pitchAngle]), [8 49], ...
                AbsTol=1e-12);
        end

        % --- Numerical behaviour ---
        function resultDoesNotDependOnTheTimeStep(testCase)
            request = createInputProfile([0 1 2 3], [5 -12 0 3], "previous");
            coarse = testCase.Actuator;
            coarse.sampleTime = 0.5;
            fine = testCase.Actuator;
            fine.sampleTime = 1 / 128; % a power of two hits the changes exactly
            coarseResults = simulatePitchActuator(coarse, request, 4, InitialPitchAngle=0.5);
            fineResults = simulatePitchActuator(fine, request, 4, InitialPitchAngle=0.5);
            testCase.verifyEqual(fineResults.pitchAngle(1:64:end), ...
                coarseResults.pitchAngle, AbsTol=1e-12);
        end

        function invalidRequestIsRejected(testCase, invalidNumber)
            state = createPitchActuatorState(testCase.Actuator);
            testCase.verifyError(@() updatePitchActuator(testCase.Actuator, state, ...
                invalidNumber), "MATLAB:validators:mustBeFinite");
        end

        function invalidTimeStepIsRejected(testCase, invalidTimeStep)
            state = createPitchActuatorState(testCase.Actuator);
            wasRejected = false;
            try
                updatePitchActuator(testCase.Actuator, state, 1, invalidTimeStep);
            catch exception
                wasRejected = startsWith(exception.identifier, "MATLAB:validators:");
            end
            testCase.verifyTrue(wasRejected);
        end

        function startOutsideTheLimitsIsRejected(testCase)
            for angle = [-0.01, pi / 2 + 0.01]
                testCase.verifyError(@() createPitchActuatorState(testCase.Actuator, angle), ...
                    "fuzzyPitch:createPitchActuatorState:invalidPitchAngle");
            end
        end

        % --- Simulation function ---
        function resultsAreCompleteAndOrdered(testCase)
            results = testCase.simulateFrom(10, 2, 1.01); % not a multiple of the step
            for name = string(fieldnames(results)).'
                testCase.verifySize(results.(name), size(results.time));
            end
            testCase.verifyTrue(issorted(results.time, "strictascend"));
            testCase.verifyEqual(results.time([1 end]), [0; 1.01]);
            testCase.verifyEqual(results.pitchAngleDeg(1), 10, AbsTol=1e-12);
            testCase.verifyEqual(results.pitchAngleDeg, rad2deg(results.pitchAngle));
            testCase.verifyEqual(results.pitchRateDeg, rad2deg(results.pitchRate));
        end

        function repeatedRunsAreIdentical(testCase)
            request = createInputProfile([0 2 4], [6 -15 1], "previous");
            testCase.verifyEqual(testCase.simulateFrom(30, request, 6), ...
                testCase.simulateFrom(30, request, 6));
        end

        function unusableRequestTypeIsRejected(testCase)
            testCase.verifyError(@() simulatePitchActuator(testCase.Actuator, "fast", 1), ...
                "fuzzyPitch:simulatePitchActuator:invalidRequest");
        end
    end

    methods (Access = private)
        function results = simulateFrom(testCase, startAngleDeg, request, duration)
            results = simulatePitchActuator(testCase.Actuator, request, duration, ...
                InitialPitchAngle=deg2rad(startAngleDeg));
        end

        function [startAngleDeg, limit] = nearLimit(testCase, direction)
            % A starting angle 10 degrees away from the limit in DIRECTION.
            if direction > 0
                limit = testCase.Actuator.maxPitchAngle;
            else
                limit = testCase.Actuator.minPitchAngle;
            end
            startAngleDeg = rad2deg(limit) - direction * 10;
        end
    end
end
