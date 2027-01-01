classdef ClosedLoopEvaluationTest < matlab.unittest.TestCase
    %CLOSEDLOOPEVALUATIONTEST Check the functions that examine a simulation.

    properties
        Turbine
        Actuator
        Results
    end

    methods (TestClassSetup)
        function simulateOnce(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", ...
                "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
            testCase.Results = simulateExperiment(createExperiment("wind_step", "pid", Duration=20));
        end
    end

    methods (Test)
        function realSimulationIsConsistent(testCase)
            checks = checkPhysicalConsistency(testCase.Results, testCase.Turbine, testCase.Actuator);
            testCase.verifyTrue(all(checks.IsPassed));
        end

        function everyKindOfDamageIsFound(testCase)
            jump = @(time) double(time > 5);
            damages = { ... check, signal, damaged values
                "Energy balance of the rotor", "rotorSpeed", @(r) r.rotorSpeed + 0.02 * jump(r.time)
                "Torque balance of the rotor", "angularAcceleration", @(r) 1.01 * r.angularAcceleration
                "Power coefficient (Betz limit)", "powerCoefficient", @(r) r.powerCoefficient + 0.5
                "Fastest recorded pitch rate", "pitchRateDeg", @(r) 4 * r.pitchRateDeg
                "Fastest change of the pitch angle", "pitchAngle", @(r) r.pitchAngle + 0.01 * jump(r.time)
                "Pitch angle outside its limits", "pitchAngle", @(r) r.pitchAngle - 0.3
                "Pitch rate moving away from the command", "pitchRateCommandDeg", @(r) -r.pitchRateCommandDeg};
            for row = 1:size(damages, 1)
                [name, signal, damage] = damages{row, :};
                damaged = testCase.Results;
                damaged.(signal) = damage(testCase.Results);
                checks = checkPhysicalConsistency(damaged, testCase.Turbine, testCase.Actuator);
                testCase.verifyFalse(checks.IsPassed(checks.Check == name), name);
            end
        end

        function responsesAreMeasuredPerChange(testCase)
            % A hand-made signal: 2 % too fast for 1 s after the change at 2 s,
            % and 3 % too slow from the change at 6 s until the end.
            time = (0:0.5:10).';
            speedError = 0.02 * (time >= 2.5 & time < 3.5) - 0.03 * (time >= 7);
            signal = struct("time", time, "windSpeed", 14 + 2 * (time >= 2) - 3 * (time >= 6), ...
                "referenceRotorSpeed", ones(size(time)), "speedError", speedError, ...
                "rotorSpeedRpm", 10 * (1 + speedError), "pitchAngleDeg", time, ...
                "pitchRateCommandDeg", speedError, "pitchRateDeg", speedError / 2);
            responses = measureWindResponses(signal, [2 6]);
            testCase.verifyEqual(responses.StartTime, [2; 6]);
            testCase.verifyEqual(responses.WindSpeeds, [14 16; 16 13]);
            testCase.verifyEqual(responses.HighestSpeedRpm, [10.2; 10], AbsTol=1e-12);
            testCase.verifyEqual(responses.LowestSpeedRpm, [10; 9.7], AbsTol=1e-12);
            testCase.verifyEqual(responses.PeakDelay, [0.5; 1]);
            testCase.verifyEqual(responses.RecoveryTime, [1.5; NaN]);
            testCase.verifyEqual(responses.PitchAnglesDeg, [2 5.5; 6 10]);
            testCase.verifyEqual(responses.LargestCommandDeg, [0.02; -0.03]);
            testCase.verifyEqual(responses.LargestPitchRateDeg, [0.01; -0.015]);
        end

        function calmRotorNeedsNoRecovery(testCase)
            responses = measureWindResponses(testCase.Results, [0 1000]);
            testCase.verifySize(responses, [1 9]); % a change after the end is ignored
            calm = testCase.Results;
            calm.speedError = zeros(size(calm.time));
            testCase.verifyEqual(measureWindResponses(calm, 10).RecoveryTime, 0);
        end

        function figuresShareTheirAxes(testCase)
            other = simulateExperiment(createExperiment("steady_state", "pid", Duration=20));
            first = testCase.plotRun(testCase.Results);
            second = testCase.plotRun(other);
            testCase.verifyNumElements(first, 8);
            testCase.verifyEqual(vertcat(first.YLim), vertcat(second.YLim));
            for axesHandle = reshape(first, 1, [])
                % Each axis names its unit in parentheses.
                testCase.verifyMatches(string(axesHandle.YLabel.String), "\(.+\)");
            end
        end

        function largeSignalsAreNotCutOff(testCase)
            large = testCase.Results;
            large.controllerOutputDeg(100) = 30;
            panels = testCase.plotRun(large);
            titles = arrayfun(@(axesHandle) string(axesHandle.Title.String), panels);
            panel = panels(titles == "Controller output before its limit");
            testCase.verifyGreaterThan(panel.YLim(2), 30);
            testCase.verifyEqual(panel.YLim(1), -5);
        end
    end

    methods (Access = private)
        function panels = plotRun(testCase, results)
            figureHandle = plotClosedLoopResults(results, "Test");
            testCase.addTeardown(@() close(figureHandle));
            panels = findobj(figureHandle, "Type", "axes");
        end
    end
end
