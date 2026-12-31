classdef FuzzyActuatorInterfaceTest < matlab.unittest.TestCase
    %FUZZYACTUATORINTERFACETEST Check that fuzzy commands fit the actuator.
    %   The speed errors or commands are prescribed, and nothing reacts to the
    %   rotor speed, so these are not closed-loop tests. Only the last test
    %   needs Fuzzy Logic Toolbox and is skipped without it.

    properties
        Actuator
        Turbine
    end

    properties (TestParameter)
        windSpeed = num2cell(12:25) % m/s, the above-rated range
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/fis", "src/turbine", "src/utilities"])));
            testCase.Actuator = getPitchActuatorParameters();
            testCase.Turbine = getTurbineParameters();
        end
    end

    methods (Test)
        function strongestCommandIsNotCutByTheActuator(testCase)
            state = createPitchActuatorState(testCase.Actuator, deg2rad(20));
            for command = [-1 1]
                request = scalePitchRateOutput(fuzzyConfig(), command);
                [~, status] = updatePitchActuator(testCase.Actuator, state, request);
                testCase.verifyFalse(status.isRateLimited);
            end
        end

        function commandSignSetsTheDirectionOfPower(testCase, windSpeed)
            % Positive must turn the blades up and lower the power, and
            % negative the opposite, at every above-rated wind speed.
            startAngle = findSteadyPitchAngle(testCase.Turbine, windSpeed);
            [angleUp, powerUp] = testCase.applyCommand(0.25, windSpeed, startAngle);
            [angleDown, powerDown] = testCase.applyCommand(-0.25, windSpeed, startAngle);
            [angleHeld, powerHeld] = testCase.applyCommand(0, windSpeed, startAngle);

            testCase.verifyEqual(angleHeld, startAngle, AbsTol=1e-12);
            testCase.verifyGreaterThan(angleUp, startAngle);
            testCase.verifyLessThan(angleDown, startAngle);
            testCase.verifyLessThan(powerUp, powerHeld);
            testCase.verifyGreaterThan(powerDown, powerHeld);
        end

        function fuzzyDecisionCorrectsThePower(testCase, windSpeed)
            % From a speed error in rad/s, through the rules and the actuator,
            % to the power: too fast must lower it and too slow must raise it.
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            fis = createPitchFIS();
            startAngle = findSteadyPitchAngle(testCase.Turbine, windSpeed);
            [~, powerHeld] = testCase.applyCommand(0, windSpeed, startAngle);
            for speedError = [-0.05 0.05]
                [errorNorm, rateNorm] = normalizeFuzzyInputs(fuzzyConfig(), speedError, 0);
                [~, power] = testCase.applyCommand( ...
                    evalfis(fis, [errorNorm, rateNorm]), windSpeed, startAngle);
                testCase.verifyEqual(sign(power - powerHeld), -sign(speedError));
            end
        end
    end

    methods (Access = private)
        function [pitchAngle, power] = applyCommand(testCase, command, windSpeed, startAngle)
            % Hold one normalised command for one second.
            request = scalePitchRateOutput(fuzzyConfig(), command);
            pitch = simulatePitchActuator(testCase.Actuator, request, 1, ...
                InitialPitchAngle=startAngle);
            pitchAngle = pitch.pitchAngle(end);
            power = calculateAerodynamics(testCase.Turbine, windSpeed, ...
                testCase.Turbine.ratedRotorSpeed, pitchAngle).power;
        end
    end
end
