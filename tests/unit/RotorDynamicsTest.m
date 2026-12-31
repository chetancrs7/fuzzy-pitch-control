classdef RotorDynamicsTest < matlab.unittest.TestCase
    %ROTORDYNAMICSTEST Check the torque balance and the time simulation.

    properties
        Turbine
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/turbine", "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
        end
    end

    methods (Test)
        function accelerationFollowsTheTorqueBalance(testCase)
            turbine.drivetrainInertia = 4;
            turbine.rotorDamping = 3;
            % (20 - 6 - 3*2) / 4 = 2
            testCase.verifyEqual(calculateRotorAcceleration(turbine, 20, 6, 2), 2);
        end

        function torqueSignsAreCorrect(testCase)
            turbine = testCase.Turbine;
            torque = turbine.generatorTorque;
            speed = turbine.ratedRotorSpeed;
            testCase.verifyEqual(calculateRotorAcceleration(turbine, torque, torque, speed), 0);
            testCase.verifyGreaterThan( ...
                calculateRotorAcceleration(turbine, 1.1 * torque, torque, speed), 0);
            testCase.verifyLessThan( ...
                calculateRotorAcceleration(turbine, torque, 1.1 * torque, speed), 0);
        end

        function profilesReproduceStepsAndRamps(testCase)
            step = createInputProfile([0 20], [14 15], "previous");
            testCase.verifyEqual(step.valueAt([0; 19.999; 20; 50]), [14; 14; 15; 15]);
            ramp = createInputProfile([10 20], [12 16]);
            testCase.verifyEqual(ramp.valueAt([0; 10; 15; 20; 50]), [12; 12; 14; 16; 16], ...
                AbsTol=1e-12);
        end

        function invalidProfilesAreRejected(testCase)
            testCase.verifyError(@() createInputProfile([0 1 2], [1 2]), ...
                "fuzzyPitch:createInputProfile:sizeMismatch");
            testCase.verifyError(@() createInputProfile([0 2 1], [1 2 3]), ...
                "fuzzyPitch:createInputProfile:timeNotIncreasing");
        end

        function resultsAreCompleteAndConsistent(testCase)
            results = testCase.simulateAtSteadyPitch(14, 14, 10.05);
            expectedSignals = ["time", "windSpeed", "pitchAngle", "rotorSpeed", ...
                "rotorSpeedRpm", "tipSpeedRatio", "powerCoefficient", ...
                "aerodynamicPower", "aerodynamicTorque", "generatorTorque", ...
                "electricalPower", "angularAcceleration"];
            testCase.verifyTrue(all(isfield(results, expectedSignals)));
            for name = expectedSignals
                testCase.verifySize(results.(name), size(results.time));
                testCase.verifyTrue(all(isfinite(results.(name))));
            end
            testCase.verifyTrue(results.isComplete);
            testCase.verifyTrue(issorted(results.time, "strictascend"));
            testCase.verifyEqual(results.time([1 end]), [0; 10.05]);
        end

        function constantInputsStayConstant(testCase)
            results = testCase.simulateAtSteadyPitch(14, 14, 10);
            testCase.verifyEqual(results.windSpeed, repmat(14, size(results.time)));
            testCase.verifyEqual(max(results.pitchAngle), min(results.pitchAngle));
        end

        function balancedTorqueKeepsRatedSpeed(testCase)
            results = testCase.simulateAtSteadyPitch(16, 16, 60);
            testCase.verifyEqual(results.rotorSpeedRpm, repmat(12.1, size(results.time)), ...
                AbsTol=1e-4);
            testCase.verifyEqual(results.electricalPower(end), 5e6, RelTol=1e-4);
        end

        function moreWindSpeedsTheRotorUp(testCase)
            results = testCase.simulateAtSteadyPitch(16, 16.5, 30);
            testCase.verifyGreaterThan(results.angularAcceleration(1), 0);
            testCase.verifyGreaterThan(results.rotorSpeed(end), results.rotorSpeed(1));
        end

        function morePitchSlowsTheRotorDown(testCase)
            steadyPitch = findSteadyPitchAngle(testCase.Turbine, 16);
            results = simulateTurbine(testCase.Turbine, 16, steadyPitch + deg2rad(0.5), 30);
            testCase.verifyLessThan(results.angularAcceleration(1), 0);
            testCase.verifyLessThan(results.rotorSpeed(end), results.rotorSpeed(1));
        end

        function windStepAppearsAtTheRightTime(testCase)
            pitchAngle = findSteadyPitchAngle(testCase.Turbine, 16);
            wind = createInputProfile([0 5], [16 17], "previous");
            results = simulateTurbine(testCase.Turbine, wind, pitchAngle, 10);
            isBefore = results.time < 5 - 1e-9;
            testCase.verifyEqual(unique(results.windSpeed(isBefore)), 16);
            testCase.verifyEqual(unique(results.windSpeed(~isBefore)), 17);
            testCase.verifyEqual(results.rotorSpeed(isBefore), ...
                repmat(testCase.Turbine.ratedRotorSpeed, nnz(isBefore), 1), AbsTol=1e-5);
            testCase.verifyGreaterThan(results.rotorSpeed(end), results.rotorSpeed(1));
        end

        function shortGustIsNotSkippedBySolver(testCase)
            % The rotor is in balance before the gust, so a solver without a
            % step limit could take one large step and miss it.
            pitchAngle = findSteadyPitchAngle(testCase.Turbine, 16);
            wind = createInputProfile([0 30 30.5 60], [16 18 16 16], "previous");
            results = simulateTurbine(testCase.Turbine, wind, pitchAngle, 60);
            testCase.verifyGreaterThan(max(results.rotorSpeedRpm), 12.11);
        end

        function speedChangeMatchesTheIntegratedAcceleration(testCase)
            results = testCase.simulateAtSteadyPitch(16, 17, 30);
            speedChange = trapz(results.time, results.angularAcceleration);
            testCase.verifyEqual(results.rotorSpeed(end) - results.rotorSpeed(1), ...
                speedChange, RelTol=1e-3);
        end

        function finerSolverSettingsGiveTheSameResult(testCase)
            pitchAngle = findSteadyPitchAngle(testCase.Turbine, 16);
            wind = createInputProfile([0 5.03], [16 17], "previous");
            solver = turbineConfig().solver;
            coarse = simulateTurbine(testCase.Turbine, wind, pitchAngle, 20, Solver=solver);
            solver.maxStep = solver.maxStep / 10;
            solver.relativeTolerance = solver.relativeTolerance / 100;
            fine = simulateTurbine(testCase.Turbine, wind, pitchAngle, 20, Solver=solver);
            testCase.verifyEqual(coarse.rotorSpeedRpm, fine.rotorSpeedRpm, AbsTol=1e-3);
        end

        function repeatedRunsAreIdentical(testCase)
            first = testCase.simulateAtSteadyPitch(14, 15, 20);
            second = testCase.simulateAtSteadyPitch(14, 15, 20);
            testCase.verifyEqual(first, second);
        end

        function leavingTheTableStopsTheSimulation(testCase)
            % Weak wind cannot balance the constant rated generator torque, so
            % the rotor slows down until the table has no data for it.
            simulate = @() simulateTurbine(testCase.Turbine, 9, 0, 300);
            results = testCase.verifyWarning(simulate, "fuzzyPitch:simulateTurbine:leftTable");
            testCase.verifyFalse(results.isComplete);
            testCase.verifyLessThan(results.time(end), 300);
            testCase.verifyEqual(results.tipSpeedRatio(end), ...
                testCase.Turbine.rotorPerformance.minTipSpeedRatio, AbsTol=1e-6);
            testCase.verifyTrue(all(isfinite(results.rotorSpeed)));
        end

        function impossibleInputsAreRejected(testCase)
            turbine = testCase.Turbine;
            testCase.verifyError(@() simulateTurbine(turbine, 0, 0.1, 10), ...
                "fuzzyPitch:simulateTurbine:invalidWindSpeed");
            testCase.verifyError(@() simulateTurbine(turbine, 14, -0.1, 10), ...
                "fuzzyPitch:simulateTurbine:invalidPitchAngle");
            testCase.verifyError(@() simulateTurbine(turbine, "14", 0.1, 10), ...
                "fuzzyPitch:simulateTurbine:invalidInput");
            testCase.verifyError(@() simulateTurbine(turbine, 14, 0.1, 10, ...
                InitialRotorSpeed=0.01), "fuzzyPitch:simulateTurbine:initialStateOutOfRange");
        end

        function steadyPitchNeedsEnoughWind(testCase)
            testCase.verifyError(@() findSteadyPitchAngle(testCase.Turbine, 9), ...
                "fuzzyPitch:findSteadyPitchAngle:notEnoughWind");
        end
    end

    methods (Access = private)
        function results = simulateAtSteadyPitch(testCase, balancedWindSpeed, windSpeed, duration)
            % Fix the pitch angle that balances one wind speed, then simulate
            % with another one.
            pitchAngle = findSteadyPitchAngle(testCase.Turbine, balancedWindSpeed);
            results = simulateTurbine(testCase.Turbine, windSpeed, pitchAngle, duration);
        end
    end
end
