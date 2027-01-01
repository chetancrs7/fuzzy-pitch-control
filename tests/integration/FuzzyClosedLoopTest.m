classdef FuzzyClosedLoopTest < matlab.unittest.TestCase
    %FUZZYCLOSEDLOOPTEST Fuzzy controller, pitch actuator and turbine together.
    %   Every scenario is simulated once, and the tests examine the recorded
    %   signals. The class needs Fuzzy Logic Toolbox and is skipped without it.
    %   Passing tests describe these scenarios. They do not prove stability.

    properties
        Turbine
        Actuator
        Controller
        Runs
    end

    properties (TestParameter)
        scenario = {"steady_state", "wind_step", "wind_ramp", "wind_decrease", "multiple_wind_changes"}
        windSpeed = {12, 18, 25}            % m/s
        initialSpeedRatio = {0.95, 1, 1.05} % rotor speed divided by rated speed
    end

    methods (TestClassSetup)
        function simulateEveryScenario(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/fis", "src/simulation", ...
                "src/turbine", "src/utilities"])));
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
            testCase.Controller = createFuzzyController();
            for name = [simulationConfig().scenarios.name]
                testCase.Runs.(name) = simulateScenario(name, testCase.Controller);
            end
        end
    end

    methods (Test)
        function everySignalIsFinite(testCase, scenario)
            results = testCase.Runs.(scenario);
            testCase.verifyTrue(results.isComplete);
            for group = {results, results.controller}
                for name = string(fieldnames(group{1})).'
                    if isnumeric(group{1}.(name))
                        testCase.verifyTrue(all(isfinite(group{1}.(name))), name);
                    end
                end
            end
        end

        function fuzzySystemReceivesNormalisedInputs(testCase, scenario)
            % Repeat the whole input path from the recorded rotor speed.
            results = testCase.Runs.(scenario);
            errorRate = [0; diff(results.speedError) ./ diff(results.time)];
            [errorNorm, rateNorm] = normalizeFuzzyInputs(fuzzyConfig(), results.speedError, errorRate);
            testCase.verifyEqual(results.controller.speedErrorNorm, errorNorm, AbsTol=1e-9);
            testCase.verifyEqual(results.controller.errorRateNorm, rateNorm, AbsTol=1e-9);
            testCase.verifyLessThanOrEqual(max(abs([errorNorm; rateNorm])), 1);
        end

        function commandIsTheScaledFuzzyOutput(testCase, scenario)
            results = testCase.Runs.(scenario);
            inputs = [results.controller.speedErrorNorm, results.controller.errorRateNorm];
            output = evalfis(createPitchFIS(), inputs);
            testCase.verifyEqual(results.controller.pitchRateCommandNorm, output, AbsTol=1e-9);
            testCase.verifyEqual(results.pitchRateCommandDeg, ...
                scalePitchRateOutput(fuzzyConfig(), output), AbsTol=1e-8);
        end

        function actuatorReceivesTheCommand(testCase, scenario)
            % Replaying the recorded commands must move the blades identically.
            results = testCase.Runs.(scenario);
            request = createInputProfile(results.time, results.pitchRateCommandDeg, "previous");
            replayed = simulatePitchActuator(testCase.Actuator, request, results.time(end), ...
                InitialPitchAngle=results.pitchAngle(1));
            testCase.verifyEqual(results.pitchAngle, replayed.pitchAngle, AbsTol=1e-12);
        end

        function actuatorLimitsAreRespected(testCase, scenario)
            % Differences of the angle check the rate independently.
            results = testCase.Runs.(scenario);
            actualRate = diff(results.pitchAngle) ./ diff(results.time);
            testCase.verifyLessThanOrEqual(max(abs(actualRate)), testCase.Actuator.maxPitchRate + 1e-9);
            testCase.verifyLessThanOrEqual(max(abs(results.pitchRateDeg)), 8 + 1e-9);
            testCase.verifyGreaterThanOrEqual(min(results.pitchAngle), testCase.Actuator.minPitchAngle);
            testCase.verifyLessThanOrEqual(max(results.pitchAngle), testCase.Actuator.maxPitchAngle);
        end

        function turbineReceivesTheActualPitchAngle(testCase, scenario)
            % simulateTurbine only gets the recorded angles, and must arrive at
            % the same rotor speed with its own integration method.
            results = testCase.Runs.(scenario);
            settings = simulationConfig().scenarios([simulationConfig().scenarios.name] == scenario);
            wind = createWindProfile(settings.windType, settings.windSpeeds, ...
                StartTime=settings.startTime, RampDuration=settings.rampDuration);
            pitchAngle = createInputProfile(results.time, results.pitchAngle);
            expected = simulateTurbine(testCase.Turbine, wind, pitchAngle, results.time(end), ...
                InitialRotorSpeed=results.rotorSpeed(1));
            expectedSpeed = interp1(expected.time, expected.rotorSpeed, results.time);
            testCase.verifyEqual(results.rotorSpeed, expectedSpeed, AbsTol=2e-4); % 0.002 rpm
        end

        function rotorReturnsToTheReference(testCase, scenario)
            results = testCase.Runs.(scenario);
            lastPart = results.time >= results.time(end) - 5;
            testCase.verifyEqual(results.rotorSpeedRpm(lastPart), ...
                results.referenceRotorSpeedRpm(lastPart), AbsTol=0.01);
            balanceAngle = findSteadyPitchAngle(testCase.Turbine, results.windSpeed(end));
            testCase.verifyEqual(results.pitchAngleDeg(end), rad2deg(balanceAngle), AbsTol=0.01);
        end

        function everyWindSpeedAndStartIsStabilised(testCase, windSpeed, initialSpeedRatio)
            % Covers a rotor below, at and above the reference.
            results = simulateClosedLoop(testCase.Turbine, testCase.Actuator, testCase.Controller, ...
                createWindProfile("constant", windSpeed), 30, ...
                InitialRotorSpeed=initialSpeedRatio * testCase.Turbine.ratedRotorSpeed);
            testCase.verifyEqual(sign(round(results.pitchRateCommandDeg(1), 6)), sign(initialSpeedRatio - 1));
            testCase.verifyEqual(results.rotorSpeedRpm(end), results.referenceRotorSpeedRpm(end), AbsTol=0.02);
        end

        function bladesCloseWhenTheWindRises(testCase)
            for name = ["wind_step", "wind_ramp"]
                results = testCase.Runs.(name);
                testCase.verifyGreaterThan(results.pitchAngleDeg(end), results.pitchAngleDeg(1) + 3);
            end
        end

        function bladesOpenWhenTheWindFalls(testCase)
            results = testCase.Runs.wind_decrease;
            testCase.verifyLessThan(results.pitchAngleDeg(end), results.pitchAngleDeg(1) - 3);
            testCase.verifyLessThanOrEqual(max(results.speedError), 1e-6);
        end

        function documentedDeviationsAreReproduced(testCase)
            % Extreme speeds in rpm from docs/controller_design/
            % fuzzy_controller_integration.md and docs/engineering/
            % simulation_scenarios.md. A change of the rules, scaling or models
            % must update the documents too.
            expected = struct("steady_state", [11.515 12.705], "wind_step", [11.640 12.427], ...
                "wind_ramp", [12.062 12.152], "wind_decrease", [12.028 12.100], ...
                "multiple_wind_changes", [11.564 12.412]);
            for name = string(fieldnames(expected)).'
                speed = testCase.Runs.(name).rotorSpeedRpm;
                testCase.verifyEqual([min(speed), max(speed)], expected.(name), name, AbsTol=0.002);
            end
        end

        function repeatedRunsAreIdentical(testCase)
            % The controller must not remember anything from earlier runs.
            repeated = simulateScenario("wind_step", testCase.Controller);
            testCase.verifyEqual(repeated.rotorSpeed, testCase.Runs.wind_step.rotorSpeed);
        end
    end
end
