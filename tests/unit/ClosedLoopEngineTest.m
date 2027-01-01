classdef ClosedLoopEngineTest < matlab.unittest.TestCase
    %CLOSEDLOOPENGINETEST Check the simulation engine with simple controllers.
    %   The controllers in this file follow a fixed plan instead of fuzzy rules.
    %   The right result is then known, and no toolbox is needed.

    properties
        Turbine
        Actuator
        ConstantWind
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
            testCase.ConstantWind = createWindProfile("constant", 18);
        end
    end

    methods (Test)
        function fixedPitchMatchesTheTurbineSimulation(testCase)
            % Without pitch motion, the result must agree with simulateTurbine,
            % which uses a different integration method.
            wind = createWindProfile("step", [14 15], StartTime=5);
            results = testCase.simulate(plannedController(@(time) 0), wind, 30);
            expected = simulateTurbine(testCase.Turbine, wind, results.pitchAngle(1), 30);
            expectedSpeed = interp1(expected.time, expected.rotorSpeed, results.time);
            testCase.verifyEqual(results.rotorSpeed, expectedSpeed, AbsTol=1e-4); % 0.001 rpm
        end

        function movingPitchMatchesTheTurbineSimulation(testCase)
            % The recorded pitch angle is the one that really drives the turbine.
            results = testCase.simulate(plannedController(@(time) sin(time)), testCase.ConstantWind, 20);
            pitchAngle = createInputProfile(results.time, results.pitchAngle);
            expected = simulateTurbine(testCase.Turbine, testCase.ConstantWind, pitchAngle, 20);
            expectedSpeed = interp1(expected.time, expected.rotorSpeed, results.time);
            testCase.verifyEqual(results.rotorSpeed, expectedSpeed, AbsTol=1e-4);
        end

        function bladesFollowTheActuatorModel(testCase)
            results = testCase.simulate(plannedController(@(time) 3 * sin(time)), testCase.ConstantWind, 10);
            request = createInputProfile(results.time, results.pitchRateCommandDeg, "previous");
            expected = simulatePitchActuator(testCase.Actuator, request, 10, ...
                InitialPitchAngle=results.pitchAngle(1));
            testCase.verifyEqual(results.pitchAngle, expected.pitchAngle, AbsTol=1e-12);
            testCase.verifyEqual(results.pitchRateDeg, expected.pitchRateDeg, AbsTol=1e-10);
        end

        function controllerSeesTheCurrentSpeed(testCase)
            % A hidden delay of one step would show up here.
            results = testCase.simulate(plannedController(@(time) sin(time)), testCase.ConstantWind, 5);
            testCase.verifyEqual(results.controller.receivedSpeed, results.rotorSpeed);
            testCase.verifyEqual(results.controller.receivedTime, results.time);
            testCase.verifyEqual(results.controller.receivedReference, results.referenceRotorSpeed);
        end

        function commandActsInTheNextStep(testCase)
            % The command appears at 1 s, so the blades must have moved at the
            % very next sample, but not before.
            results = testCase.simulate(plannedController(@(time) 4 * (time >= 1)), testCase.ConstantWind, 2);
            firstCommand = find(results.pitchRateCommandDeg > 0, 1);
            testCase.verifyEqual(results.time(firstCommand), 1, AbsTol=1e-12);
            testCase.verifyEqual(results.pitchAngle(firstCommand), results.pitchAngle(1));
            testCase.verifyGreaterThan(results.pitchAngle(firstCommand + 1), results.pitchAngle(1));
        end

        function everySignalCoversTheWholeTime(testCase)
            % The second duration is not a multiple of the time step.
            for duration = [2 1.234]
                results = testCase.simulate(plannedController(@(time) 1), testCase.ConstantWind, duration, ...
                    InitialRotorSpeed=1.3, InitialPitchAngle=0.25);
                testCase.verifyEqual(results.time([1 end]), [0; duration], AbsTol=1e-12);
                testCase.verifyGreaterThan(min(diff(results.time)), 0);
                testCase.verifyEqual([results.rotorSpeed(1), results.pitchAngle(1)], [1.3, 0.25]);
                for group = {results, results.controller}
                    for name = string(fieldnames(group{1})).'
                        signal = group{1}.(name);
                        if isnumeric(signal) || (islogical(signal) && name ~= "isComplete")
                            testCase.verifySize(signal, size(results.time), name);
                        end
                    end
                end
            end
        end

        function roundingNeverCreatesATinyStep(testCase)
            % 0.3 is not exactly three times 0.1 in binary numbers. A leftover
            % step of 1e-17 s would give the controller a meaningless trend.
            for timeStep = [0.1 0.05 0.0125 0.01 0.03]
                for stepCount = [1 3 7 23]
                    results = testCase.simulate(plannedController(@(time) 0), ...
                        testCase.ConstantWind, stepCount * timeStep, TimeStep=timeStep);
                    testCase.verifySize(results.time, [stepCount + 1, 1]);
                end
            end
        end

        function limitsOfTheActuatorAreRespected(testCase)
            results = testCase.simulate(plannedController(@(time) -20), testCase.ConstantWind, 3);
            testCase.verifyGreaterThanOrEqual(min(results.pitchRateDeg), -8 - 1e-9);
            testCase.verifyEqual(min(results.pitchAngleDeg), 0, AbsTol=1e-12);
            testCase.verifyTrue(all(results.isRateLimited(2:end)));
            testCase.verifyTrue(results.isAngleLimited(end));
        end

        function simulationStartsInBalanceByDefault(testCase)
            results = testCase.simulate(plannedController(@(time) 0), testCase.ConstantWind, 10);
            testCase.verifyEqual(results.rotorSpeed, ...
                repmat(testCase.Turbine.ratedRotorSpeed, size(results.time)), AbsTol=1e-9);
        end

        function referenceSpeedCanBeChanged(testCase)
            results = testCase.simulate(plannedController(@(time) 0), testCase.ConstantWind, 1, ...
                ReferenceRotorSpeed=1.2);
            testCase.verifyEqual(results.controller.receivedReference(1), 1.2);
            testCase.verifyEqual(results.speedError, results.rotorSpeed - 1.2);
        end

        function shorterStepsGiveTheSameMotion(testCase)
            controller = plannedController(@(time) 2 * (time >= 1));
            coarse = testCase.simulate(controller, testCase.ConstantWind, 5, TimeStep=0.02);
            fine = testCase.simulate(controller, testCase.ConstantWind, 5, TimeStep=0.002);
            testCase.verifyEqual(coarse.rotorSpeed, fine.rotorSpeed(1:10:end), AbsTol=1e-5);
        end

        function halfTheStepGivesAQuarterOfTheError(testCase)
            % This is the property of a second-order method. The wind jumps
            % between two updates, which must not make the result worse.
            controller = plannedController(@(time) sin(0.2 * floor(time / 0.2 + 1e-9)));
            wind = createWindProfile("step", [16 18], StartTime=2.0333);
            simulate = @(timeStep) testCase.simulate(controller, wind, 4, TimeStep=timeStep);
            precise = simulate(0.2 / 512);
            errors = zeros(1, 3);
            for index = 1:3
                results = simulate(0.2 / 2 ^ (index + 1));
                expected = interp1(precise.time, precise.rotorSpeed, results.time);
                errors(index) = max(abs(results.rotorSpeed - expected));
            end
            testCase.verifyEqual(errors(1:2) ./ errors(2:3), [4 4], RelTol=0.1);
            testCase.verifyLessThan(errors(3), 1e-6); % rad/s
        end

        function rawOutputIsRecordedBeforeTheLimit(testCase)
            % A controller reports it in a field of its state. Without this
            % field, there is no limit and both signals are equal.
            limited = plannedController(@(time) 2);
            limited.initialState.unlimitedCommandDeg = 5;
            results = testCase.simulate(limited, testCase.ConstantWind, 1);
            testCase.verifyEqual(unique(results.controllerOutputDeg), 5);
            testCase.verifyEqual(unique(results.pitchRateCommandDeg), 2);

            results = testCase.simulate(plannedController(@(time) sin(time)), testCase.ConstantWind, 1);
            testCase.verifyEqual(results.controllerOutputDeg, results.pitchRateCommandDeg);
        end

        function brokenControllerIsNamedInTheError(testCase)
            for wrongCommand = {NaN, Inf, [1 2], [], 1i, "fast"}
                controller = plannedController(@(time) wrongCommand{1});
                testCase.verifyError(@() testCase.simulate(controller, testCase.ConstantWind, 1), ...
                    "fuzzyPitch:simulateClosedLoop:invalidCommand");
            end
        end

        function leavingTheAerodynamicDataStopsTheSimulation(testCase)
            % The actuator can pass 30 degrees, where the table ends. Closed
            % blades in weak wind let the rotor slow down until the table ends.
            stopped = "fuzzyPitch:simulateClosedLoop:leftTable";
            closing = testCase.verifyWarning(@() testCase.simulate( ...
                plannedController(@(time) 8), testCase.ConstantWind, 20), stopped);
            slowing = testCase.verifyWarning(@() testCase.simulate( ...
                plannedController(@(time) 0), createWindProfile("step", [18 12], StartTime=1), 60), stopped);

            testCase.verifySubstring(closing.stopReason, "pitch angle");
            testCase.verifyLessThanOrEqual(max(closing.pitchAngleDeg), 30);
            testCase.verifySubstring(slowing.stopReason, "too slowly");
            for results = [closing, slowing]
                testCase.verifyFalse(results.isComplete);
                testCase.verifyTrue(all(isfinite(results.aerodynamicTorque)));
                testCase.verifySize(results.pitchRateCommandDeg, size(results.time));
            end
        end

        function unusableInputsAreRejected(testCase)
            controller = plannedController(@(time) 0);
            wind = testCase.ConstantWind;
            testCase.verifyError(@() testCase.simulate(controller, struct("valueAt", 1), 5), ...
                "fuzzyPitch:simulateClosedLoop:invalidWind");
            testCase.verifyError(@() testCase.simulate(controller, ...
                createInputProfile([0 1], [12 -1]), 5), "fuzzyPitch:simulateClosedLoop:invalidWind");
            testCase.verifyError(@() testCase.simulate(struct("name", "x"), wind, 5), ...
                "fuzzyPitch:simulateClosedLoop:invalidController");
            testCase.verifyError(@() testCase.simulate(controller, wind, 5, InitialRotorSpeed=0.01), ...
                "fuzzyPitch:simulateClosedLoop:initialStateOutOfRange");
            testCase.verifyError(@() testCase.simulate(controller, wind, 5, InitialPitchAngle=deg2rad(45)), ...
                "fuzzyPitch:simulateClosedLoop:initialStateOutOfRange");
            testCase.verifyError(@() testCase.simulate(controller, wind, 5, TimeStep=0), ...
                "MATLAB:validators:mustBePositive");
            testCase.verifyError(@() testCase.simulate(controller, wind, 5, TimeStep=-0.01), ...
                "MATLAB:validators:mustBePositive");
            testCase.verifyError(@() testCase.simulate(controller, wind, 5, TimeStep=6), ...
                "fuzzyPitch:simulateClosedLoop:timeStepTooLong");
            testCase.verifyError(@() testCase.simulate(controller, wind, NaN), ...
                "MATLAB:validators:mustBeFinite");
        end

        function unknownScenarioIsRejected(testCase)
            testCase.verifyError(@() simulateScenario("hurricane", plannedController(@(time) 0)), ...
                "fuzzyPitch:simulateScenario:unknownScenario");
        end
    end

    methods (Access = private)
        function results = simulate(testCase, controller, wind, duration, varargin)
            results = simulateClosedLoop(testCase.Turbine, testCase.Actuator, ...
                controller, wind, duration, varargin{:});
        end
    end
end

function controller = plannedController(commandAt)
%PLANNEDCONTROLLER Controller that follows a plan and records its inputs.
controller.name = "planned";
controller.initialState = struct("receivedSpeed", NaN, "receivedReference", NaN, "receivedTime", NaN);
controller.update = @update;

    function [state, command] = update(state, rotorSpeed, referenceRotorSpeed, time)
        state.receivedSpeed = rotorSpeed;
        state.receivedReference = referenceRotorSpeed;
        state.receivedTime = time;
        command = commandAt(time);
    end
end
