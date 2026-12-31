classdef ActuatorTurbineInterfaceTest < matlab.unittest.TestCase
    %ACTUATORTURBINEINTERFACETEST Check that actuator output fits the turbine.
    %   The requested pitch rates are prescribed. There is no controller and
    %   nothing reacts to the rotor speed, so these are not closed-loop tests.

    properties
        Actuator
        Turbine
        SteadyPitchAngle % rad, balances the rotor at 16 m/s
    end

    properties (Constant)
        WindSpeed = 16 % m/s
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/turbine", "src/utilities"])));
            testCase.Actuator = getPitchActuatorParameters();
            testCase.Turbine = getTurbineParameters();
            testCase.SteadyPitchAngle = findSteadyPitchAngle(testCase.Turbine, testCase.WindSpeed);
        end
    end

    methods (Test)
        function bothModelsUseTheSameAngleLimits(testCase)
            testCase.verifyEqual(testCase.Actuator.minPitchAngle, testCase.Turbine.minPitchAngle);
            testCase.verifyEqual(testCase.Actuator.maxPitchAngle, testCase.Turbine.maxPitchAngle);
        end

        function restingActuatorKeepsTheRotorInBalance(testCase)
            % This fails if the two models use different angle units.
            pitch = testCase.simulateRequest(0, 5);
            aerodynamics = testCase.evaluateTurbine(pitch.pitchAngle(end));
            testCase.verifyEqual(aerodynamics.torque, testCase.Turbine.generatorTorque, RelTol=1e-6);
        end

        function positiveRequestReducesAerodynamicPower(testCase)
            before = testCase.evaluateTurbine(testCase.SteadyPitchAngle);
            increased = testCase.simulateRequest(2, 1);
            decreased = testCase.simulateRequest(-2, 1);
            testCase.verifyLessThan( ...
                testCase.evaluateTurbine(increased.pitchAngle(end)).power, before.power);
            testCase.verifyGreaterThan( ...
                testCase.evaluateTurbine(decreased.pitchAngle(end)).power, before.power);
        end

        function actuatorMovementSlowsTheRotorDown(testCase)
            % The recorded blade movement becomes a prescribed turbine input.
            request = createInputProfile([0 1 2], [0 1 0], "previous");
            pitch = testCase.simulateRequest(request, 20);
            results = simulateTurbine(testCase.Turbine, testCase.WindSpeed, ...
                createInputProfile(pitch.time, pitch.pitchAngle), 20);
            testCase.verifyTrue(results.isComplete);
            testCase.verifyEqual(results.pitchAngle(end) - results.pitchAngle(1), ...
                deg2rad(1), AbsTol=1e-6);
            testCase.verifyLessThan(results.rotorSpeed(end), results.rotorSpeed(1));
        end
    end

    methods (Access = private)
        function results = simulateRequest(testCase, request, duration)
            results = simulatePitchActuator(testCase.Actuator, request, duration, ...
                InitialPitchAngle=testCase.SteadyPitchAngle);
        end

        function aerodynamics = evaluateTurbine(testCase, pitchAngle)
            aerodynamics = calculateAerodynamics(testCase.Turbine, testCase.WindSpeed, ...
                testCase.Turbine.ratedRotorSpeed, pitchAngle);
        end
    end
end
