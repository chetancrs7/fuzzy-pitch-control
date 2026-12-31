classdef AerodynamicsTest < matlab.unittest.TestCase
    %AERODYNAMICSTEST Check wind power, torque and the power coefficient.

    properties (Constant)
        BetzLimit = 16 / 27 % largest share of wind power that any rotor can capture
    end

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
        function sweptAreaFollowsTheCircleFormula(testCase)
            testCase.verifyEqual(calculateSweptArea(2), 4 * pi, RelTol=1e-12);
            testCase.verifyError(@() calculateSweptArea(0), "MATLAB:validators:mustBePositive");
        end

        function tipSpeedRatioFollowsItsDefinition(testCase)
            testCase.verifyEqual(calculateTipSpeedRatio(2, 10, 50), 10);
            testCase.verifyEqual(calculateTipSpeedRatio([0 1 2], [10 10 20], 50), [0 5 5]);
        end

        function tableValuesAreReproducedAtGridPoints(testCase)
            % Two entries read directly from the published file.
            performance = testCase.Turbine.rotorPerformance;
            testCase.verifyEqual(evaluatePowerCoefficient(performance, 7.5, 0), ...
                0.465861, AbsTol=1e-9);
            testCase.verifyEqual(evaluatePowerCoefficient(performance, 5, deg2rad(10)), ...
                0.223439, AbsTol=1e-9);
        end

        function powerFollowsTheGoverningEquation(testCase)
            % Independent calculation at a grid point: lambda = 5, beta = 10 deg.
            windSpeed = 14;
            rotorSpeed = 5 * windSpeed / 63;
            sweptArea = pi * (63 * cosd(2.5))^2;
            expectedPower = 0.5 * 1.225 * sweptArea * 0.223439 * windSpeed^3;

            result = calculateAerodynamics(testCase.Turbine, windSpeed, rotorSpeed, deg2rad(10));

            testCase.verifyEqual(result.power, expectedPower, RelTol=1e-9);
            testCase.verifyEqual(result.torque, expectedPower / rotorSpeed, RelTol=1e-9);
        end

        function torqueTimesSpeedIsAlwaysPower(testCase)
            [windSpeed, rotorSpeed, pitchAngle] = ndgrid( ...
                linspace(5, 25, 9), linspace(0, 2, 15), deg2rad(linspace(0, 30, 13)));
            result = calculateAerodynamics(testCase.Turbine, windSpeed, rotorSpeed, pitchAngle);
            testCase.verifyEqual(result.torque .* rotorSpeed, result.power, ...
                AbsTol=1e-3, RelTol=1e-9);
        end

        function resultsAreFiniteAndBelowTheBetzLimit(testCase)
            % Dense sweep between the grid points, where interpolation could
            % overshoot, over all speeds from standstill to twice rated.
            rated = testCase.Turbine.ratedRotorSpeed;
            [windSpeed, rotorSpeed, pitchAngle] = ndgrid( ...
                linspace(3, 25, 45), linspace(0, 2 * rated, 81), deg2rad(-5:0.25:30));
            result = calculateAerodynamics(testCase.Turbine, windSpeed, rotorSpeed, pitchAngle);
            testCase.verifyTrue(all(isfinite(result.power), "all"));
            testCase.verifyTrue(all(isfinite(result.torque), "all"));
            testCase.verifyLessThan(max(result.powerCoefficient, [], "all"), testCase.BetzLimit);
        end

        function standstillGivesTorqueButNoPower(testCase)
            result = calculateAerodynamics(testCase.Turbine, 14, 0, 0);
            testCase.verifyEqual(result.power, 0);
            testCase.verifyGreaterThan(result.torque, 0);
            testCase.verifyFalse(result.isWithinTable);
        end

        function torqueIsContinuousNearStandstillAndAtTheTableEdge(testCase)
            turbine = testCase.Turbine;
            windSpeed = 14;
            torqueAt = @(speed) calculateAerodynamics(turbine, windSpeed, speed, 0).torque;
            edgeSpeed = turbine.rotorPerformance.minTipSpeedRatio * windSpeed / turbine.rotorRadius;
            testCase.verifyEqual(torqueAt(1e-12), torqueAt(0), RelTol=1e-9);
            testCase.verifyEqual(torqueAt(edgeSpeed - 1e-9), torqueAt(edgeSpeed + 1e-9), ...
                RelTol=1e-6);
        end

        function tableLimitsAreReported(testCase)
            performance = testCase.Turbine.rotorPerformance;
            [~, ~, isWithinTable] = evaluatePowerCoefficient(performance, [1.9 2 14.5 14.6], 0);
            testCase.verifyEqual(isWithinTable, [false true true false]);
            testCase.verifyError( ...
                @() evaluatePowerCoefficient(performance, 7, deg2rad(31)), ...
                "fuzzyPitch:evaluatePowerCoefficient:pitchOutOfRange");
        end

        function invalidWindSpeedIsRejected(testCase)
            calculate = @(windSpeed) calculateAerodynamics(testCase.Turbine, windSpeed, 1.2, 0);
            testCase.verifyError(@() calculate(0), "MATLAB:validators:mustBePositive");
            testCase.verifyError(@() calculate(-5), "MATLAB:validators:mustBePositive");
            testCase.verifyError(@() calculate(NaN), "MATLAB:validators:mustBeFinite");
            testCase.verifyError(@() calculate(Inf), "MATLAB:validators:mustBeFinite");
        end

        function negativeRotorSpeedIsRejected(testCase)
            testCase.verifyError( ...
                @() calculateAerodynamics(testCase.Turbine, 14, -0.1, 0), ...
                "MATLAB:validators:mustBeNonnegative");
        end

        function pitchingFromTheSteadyAngleReducesPower(testCase)
            % Checked only from each steady operating pitch angle upwards, at
            % rated rotor speed. It is not true for every angle: see the test
            % below.
            turbine = testCase.Turbine;
            for windSpeed = 12:25
                angles = findSteadyPitchAngle(turbine, windSpeed):deg2rad(0.1):deg2rad(30);
                power = calculateAerodynamics( ...
                    turbine, windSpeed, turbine.ratedRotorSpeed, angles).power;
                testCase.verifyLessThan(max(diff(power)), 0, ...
                    sprintf("Power rises with pitch at %d m/s.", windSpeed));
            end
        end

        function pitchingCanRaisePowerFarFromTheOperatingPoint(testCase)
            % At high wind and small pitch angles the blades are stalled, so
            % pitching first increases the captured power.
            turbine = testCase.Turbine;
            power = calculateAerodynamics( ...
                turbine, 24, turbine.ratedRotorSpeed, deg2rad([0 5])).power;
            testCase.verifyGreaterThan(power(2), power(1));
        end
    end
end
