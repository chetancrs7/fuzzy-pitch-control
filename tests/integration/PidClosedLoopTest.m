classdef PidClosedLoopTest < matlab.unittest.TestCase
    %PIDCLOSEDLOOPTEST PID controller, pitch actuator and turbine together.
    %   Every scenario is simulated once, and the tests examine the recorded
    %   signals. No toolbox is needed. Passing tests describe these scenarios.
    %   They do not prove stability.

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
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/simulation", ...
                "src/turbine", "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
            testCase.Controller = createController("pid");
            for name = [simulationConfig().scenarios.name]
                testCase.Runs.(name) = simulateScenario(name, testCase.Controller);
            end
        end
    end

    methods (Test)
        function everySignalIsFinite(testCase, scenario)
            results = testCase.Runs.(scenario);
            testCase.verifyTrue(results.isComplete);
            testCase.verifyEqual(results.controllerName, "pid");
            for group = {results, results.controller}
                for name = string(fieldnames(group{1})).'
                    if isnumeric(group{1}.(name))
                        testCase.verifyTrue(all(isfinite(group{1}.(name))), name);
                        testCase.verifySize(group{1}.(name), size(results.time), name);
                    end
                end
            end
        end

        function contributionsFollowFromTheRotorSpeed(testCase, scenario)
            % Repeat the calculation for the whole run at once, with other
            % functions than the controller.
            results = testCase.Runs.(scenario);
            config = pidConfig();
            timeSteps = [0; diff(results.time)];
            errorRate = [0; diff(results.speedError) ./ diff(results.time)];
            share = 1 - exp(-config.sampleTime / config.derivativeFilterTime);
            filteredRate = filter(share, [1, share - 1], errorRate);

            signals = results.controller;
            testCase.verifyEqual(signals.proportionalDeg, ...
                config.gains.proportional * results.speedError, AbsTol=1e-9);
            testCase.verifyEqual(signals.integralDeg, ...
                config.gains.integral * cumsum(results.speedError .* timeSteps), AbsTol=1e-9);
            testCase.verifyEqual(signals.derivativeDeg, config.gains.derivative * filteredRate, AbsTol=1e-7);
            testCase.verifyEqual(results.pitchRateCommandDeg, signals.proportionalDeg + ...
                signals.integralDeg + signals.derivativeDeg, AbsTol=1e-9);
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
            testCase.verifyLimits(testCase.Runs.(scenario));
        end

        function rotorReturnsToTheReference(testCase, scenario)
            % The integral removes the last part slowly. At most 0.25 % of rated
            % speed may remain, and it must still be shrinking.
            results = testCase.Runs.(scenario);
            lastPart = results.time >= results.time(end) - 5;
            testCase.verifyEqual(results.rotorSpeedRpm(lastPart), ...
                results.referenceRotorSpeedRpm(lastPart), RelTol=0.0025);
            remaining = abs(results.speedError(lastPart));
            testCase.verifyLessThan(remaining(end), remaining(1));
            balanceAngle = findSteadyPitchAngle(testCase.Turbine, results.windSpeed(end));
            testCase.verifyEqual(results.pitchAngleDeg(end), rad2deg(balanceAngle), AbsTol=0.02);
        end

        function everyWindSpeedAndStartIsStabilised(testCase, windSpeed, initialSpeedRatio)
            % Covers a rotor below, at and above the reference.
            results = simulateClosedLoop(testCase.Turbine, testCase.Actuator, testCase.Controller, ...
                createWindProfile("constant", windSpeed), 60, ...
                InitialRotorSpeed=initialSpeedRatio * testCase.Turbine.ratedRotorSpeed);
            testCase.verifyEqual(sign(round(results.pitchRateCommandDeg(1), 6)), sign(initialSpeedRatio - 1));
            testCase.verifyEqual(results.rotorSpeedRpm(end), results.referenceRotorSpeedRpm(end), AbsTol=0.02);
        end

        function extremeWindDropSaturatesSafely(testCase)
            % The command reaches its limit, and the blades reach 0 degrees.
            results = simulateClosedLoop(testCase.Turbine, testCase.Actuator, testCase.Controller, ...
                createWindProfile("step", [25 12], StartTime=5), 90);
            testCase.verifyTrue(results.isComplete);
            testCase.verifyLimits(results);
            testCase.verifyTrue(any(results.controller.isOutputLimited));
            testCase.verifyTrue(any(results.isAngleLimited));
            testCase.verifyEqual(results.rotorSpeedRpm(end), results.referenceRotorSpeedRpm(end), AbsTol=0.05);
        end

        function antiWindupShortensTheRecovery(testCase)
            wind = createWindProfile("step", [25 14], StartTime=5);
            simulate = @(config) simulateClosedLoop(testCase.Turbine, testCase.Actuator, ...
                createPidController(config), wind, 60);
            config = pidConfig();
            protected = simulate(config);
            config.hasAntiWindup = false;
            config.integralLimitDeg = Inf;
            unprotected = simulate(config);
            testCase.verifyLessThan(max(protected.rotorSpeed), max(unprotected.rotorSpeed));
            testCase.verifyLessThan(findSettlingTime(protected), findSettlingTime(unprotected) - 5);
        end

        function simulationConfirmsTheCalculatedDamping(testCase)
            % A small swing with P alone fades as the linear calculation says.
            % This connects the tuning calculation with the complete model.
            config = pidConfig();
            config.gains = struct("proportional", 20, "integral", 0, "derivative", 0);
            results = simulateClosedLoop(testCase.Turbine, testCase.Actuator, ...
                createPidController(config), createWindProfile("constant", 18), 60, ...
                InitialRotorSpeed=1.002 * testCase.Turbine.ratedRotorSpeed);
            speedError = results.speedError;
            isPeak = [false; speedError(2:end-1) > speedError(1:end-2) & ...
                speedError(2:end-1) > speedError(3:end); false];
            peaks = speedError(isPeak);
            decay = mean(log(peaks(1:3) ./ peaks(2:4)));
            measured = decay / hypot(2 * pi, decay);
            calculated = calculateLoopDamping(linearizeTurbine(testCase.Turbine, 18), config, testCase.Actuator);
            testCase.verifyEqual(measured, calculated, AbsTol=0.003);
        end

        function documentedDeviationsAreReproduced(testCase)
            % Extreme speeds in rpm from docs/controller_design/pid_tuning.md and
            % docs/engineering/simulation_scenarios.md. A change of the gains or
            % models must update the documents too.
            expected = struct("steady_state", [12.053 12.705], "wind_step", [12.060 12.466], ...
                "wind_ramp", [12.046 12.205], "wind_decrease", [12.047 12.184], ...
                "multiple_wind_changes", [11.756 12.446]);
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

    methods (Access = private)
        function verifyLimits(testCase, results)
            %VERIFYLIMITS Check the commands and the real motion of the blades.
            testCase.verifyTrue(all(isfinite(results.pitchRateCommandDeg)));
            testCase.verifyLessThanOrEqual(max(abs(results.pitchRateCommandDeg)), 8);
            actualRate = diff(results.pitchAngle) ./ diff(results.time);
            testCase.verifyLessThanOrEqual(max(abs(actualRate)), testCase.Actuator.maxPitchRate + 1e-9);
            testCase.verifyGreaterThanOrEqual(min(results.pitchAngle), testCase.Actuator.minPitchAngle);
            testCase.verifyLessThanOrEqual(max(results.pitchAngle), testCase.Actuator.maxPitchAngle);
        end
    end
end
