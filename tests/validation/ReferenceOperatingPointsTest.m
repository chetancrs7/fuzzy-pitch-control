classdef ReferenceOperatingPointsTest < matlab.unittest.TestCase
    %REFERENCEOPERATINGPOINTSTEST Compare the model with the NREL report.
    %   The published steady-state pitch angles come from a different and more
    %   detailed aerodynamic code (FAST with AeroDyn v12.58). Exact agreement
    %   is not expected, and no model parameter was adjusted to improve it.
    %   The tolerances record the agreement found when the model was built, so
    %   that later changes cannot make it worse unnoticed.

    properties
        Turbine
        Published
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/turbine"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Published = readtable(fullfile(projectRoot, ...
                "data", "raw", "nrel5mw", "steady_state_pitch.csv"));
        end
    end

    methods (Test)
        function steadyPitchAnglesAreCloseToTheReport(testCase)
            published = testCase.Published(testCase.Published.windSpeed >= 12, :);
            modelled = rad2deg(arrayfun( ...
                @(v) findSteadyPitchAngle(testCase.Turbine, v), published.windSpeed));
            testCase.verifySize(modelled, [14 1]);
            testCase.verifyEqual(modelled, published.pitchAngleDeg, AbsTol=0.5);
        end

        function ratedPowerIsReachedCloseToRatedWindSpeed(testCase)
            turbine = testCase.Turbine;
            excessPower = @(v) calculateAerodynamics( ...
                turbine, v, turbine.ratedRotorSpeed, 0).power - turbine.ratedMechanicalPower;
            modelledRatedWindSpeed = fzero(excessPower, [11 12]);
            testCase.verifyEqual(modelledRatedWindSpeed, turbine.ratedWindSpeed, AbsTol=0.1);
        end

        function powerAtRatedWindSpeedIsCloseToRated(testCase)
            turbine = testCase.Turbine;
            power = calculateAerodynamics( ...
                turbine, turbine.ratedWindSpeed, turbine.ratedRotorSpeed, 0).power;
            testCase.verifyEqual(power, turbine.ratedMechanicalPower, RelTol=0.02);
        end

        function peakPowerCoefficientIsCloseToTheReport(testCase)
            % The report gives 0.482 at a tip-speed ratio of 7.55 (p. 19).
            ratios = 2:0.01:14.5;
            [peak, index] = max(evaluatePowerCoefficient( ...
                testCase.Turbine.rotorPerformance, ratios, 0));
            testCase.verifyEqual(peak, 0.482, RelTol=0.04);
            testCase.verifyEqual(ratios(index), 7.55, AbsTol=0.25);
        end
    end
end
