classdef FuzzyScalingTest < matlab.unittest.TestCase
    %FUZZYSCALINGTEST Check the conversion to and from normalised values.
    %   These tests need no toolbox.

    properties
        Config
    end

    properties (TestParameter)
        nonFinite = struct("notANumber", NaN, "infinite", Inf, "minusInfinite", -Inf, ...
            "insideAnArray", [0 NaN])
        % Value and the check that must reject it.
        unusableOutput = struct( ...
            "aboveOne", {{1.001, "mustBeBetweenScalarBounds"}}, ...
            "belowMinusOne", {{-1.001, "mustBeBetweenScalarBounds"}}, ...
            "notANumber", {{NaN, "mustBeFinite"}}, ...
            "infinite", {{Inf, "mustBeFinite"}})
        unusableConstant = struct("zero", 0, "negative", -1, "infinite", Inf, "notANumber", NaN)
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/fis"])));
        end
    end

    methods (TestMethodSetup)
        function useSimpleConstants(testCase)
            % Round numbers keep the expected results easy to check by hand.
            testCase.Config = fuzzyConfig();
            testCase.Config.scaling.maxSpeedError = 0.2;
            testCase.Config.scaling.maxSpeedErrorRate = 0.05;
            testCase.Config.scaling.pitchRateScaleDeg = 6;
        end
    end

    methods (Test)
        function inputsAreDividedByTheirOwnConstant(testCase)
            [errorNorm, rateNorm] = normalizeFuzzyInputs(testCase.Config, 0.1, -0.01);
            testCase.verifyEqual(errorNorm, 0.5, AbsTol=1e-12);
            testCase.verifyEqual(rateNorm, -0.2, AbsTol=1e-12);
        end

        function signsAreKept(testCase)
            [errorNorm, rateNorm] = normalizeFuzzyInputs(testCase.Config, -0.05, 0.025);
            testCase.verifyEqual(errorNorm, -0.25, AbsTol=1e-12);
            testCase.verifyEqual(rateNorm, 0.5, AbsTol=1e-12);
        end

        function zeroStaysZero(testCase)
            [errorNorm, rateNorm] = normalizeFuzzyInputs(testCase.Config, 0, 0);
            testCase.verifyEqual([errorNorm, rateNorm], [0 0]);
        end

        function largeInputsAreClipped(testCase)
            [errorNorm, rateNorm] = normalizeFuzzyInputs(testCase.Config, ...
                [-5 -0.2 0.2 5], [-1 -0.05 0.05 1]);
            testCase.verifyEqual(errorNorm, [-1 -1 1 1]);
            testCase.verifyEqual(rateNorm, [-1 -1 1 1]);
        end

        function rotorAtRatedSpeedPlusFivePercentGivesOneHalf(testCase)
            % Uses the real constants: 5 % of 12.1 rpm is half of the scale.
            errorNorm = normalizeFuzzyInputs(fuzzyConfig(), 0.05 * 12.1 * 2 * pi / 60, 0);
            testCase.verifyEqual(errorNorm, 0.5, AbsTol=1e-12);
        end

        function nonFiniteSpeedErrorIsRejected(testCase, nonFinite)
            testCase.verifyError(@() normalizeFuzzyInputs(testCase.Config, nonFinite, 0), ...
                "MATLAB:validators:mustBeFinite");
        end

        function nonFiniteErrorRateIsRejected(testCase, nonFinite)
            testCase.verifyError(@() normalizeFuzzyInputs(testCase.Config, 0, nonFinite), ...
                "MATLAB:validators:mustBeFinite");
        end

        function unusableInputConstantIsRejected(testCase, unusableConstant)
            testCase.Config.scaling.maxSpeedErrorRate = unusableConstant;
            testCase.verifyError(@() normalizeFuzzyInputs(testCase.Config, 0, 0), ...
                "fuzzyPitch:normalizeFuzzyInputs:invalidScaling");
        end

        function outputIsConvertedToDegreesPerSecond(testCase)
            testCase.verifyEqual( ...
                scalePitchRateOutput(testCase.Config, [-1 -0.5 0 0.25 1]), ...
                [-6 -3 0 1.5 6], AbsTol=1e-12);
        end

        function unusableOutputIsRejected(testCase, unusableOutput)
            % A value beyond 1 means that something else than the fuzzy
            % output was connected, so it is not clipped silently.
            [value, check] = unusableOutput{:};
            testCase.verifyError(@() scalePitchRateOutput(testCase.Config, value), ...
                "MATLAB:validators:" + check);
        end

        function unusableOutputConstantIsRejected(testCase, unusableConstant)
            testCase.Config.scaling.pitchRateScaleDeg = unusableConstant;
            testCase.verifyError(@() scalePitchRateOutput(testCase.Config, 0.5), ...
                "fuzzyPitch:scalePitchRateOutput:invalidScaling");
        end
    end
end
