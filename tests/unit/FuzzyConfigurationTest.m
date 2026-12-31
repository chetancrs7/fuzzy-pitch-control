classdef FuzzyConfigurationTest < matlab.unittest.TestCase
    %FUZZYCONFIGURATIONTEST Check the fuzzy design values and their validation.
    %   These tests need no toolbox.

    properties (TestParameter)
        variable = {"speedError", "errorRate", "pitchRateCommand"}
        scalingConstant = {"maxSpeedError", "maxSpeedErrorRate", "pitchRateScaleDeg"}
        unusableConstant = struct("zero", 0, "negative", -1, "infinite", Inf, ...
            "notANumber", NaN, "array", [1 2], "empty", [], "text", "1", "complex", 1 + 1i)
        % Corners for the triangle in the middle of the speed error.
        unusableCorners = struct( ...
            "decreasing", [0.6 0 -0.6], ...
            "outsideTheRange", [-0.6 0 1.1], ...
            "withoutWidth", [0 0 0], ...
            "tooFew", [-0.6 0.6], ...
            "tooMany", [-0.6 0 0 0.6], ...
            "notANumber", [-0.6 NaN 0.6], ...
            "column", [-0.6; 0; 0.6])
        unusableRules = struct( ...
            "unknownCommand", {{"commands", ["Decrease" "Decrease" "Hold"; "Hold" "Stop" "Increase"; ...
                "Increase" "IncreaseFast" "IncreaseFast"]}}, ...
            "missingColumn", {{"commands", ["Decrease" "Decrease"; "Hold" "Hold"; "Increase" "Increase"]}}, ...
            "noText", {{"commands", ones(3)}}, ...
            "weightIsZero", {{"weights", [1 1 1; 1 0 1; 1 1 1]}}, ...
            "weightAboveOne", {{"weights", [1 1 1; 1 1.1 1; 1 1 1]}}, ...
            "weightIsNaN", {{"weights", [1 1 1; 1 NaN 1; 1 1 1]}}, ...
            "oneWeightForAll", {{"weights", 1}})
        requiredField = struct( ...
            "systemName", {{"systemName"}}, ...
            "andMethod", {{"inference", "andMethod"}}, ...
            "defuzzificationMethod", {{"inference", "defuzzificationMethod"}}, ...
            "output", {{"variables", "pitchRateCommand"}}, ...
            "range", {{"variables", "errorRate", "range"}}, ...
            "functions", {{"variables", "errorRate", "membershipFunctions"}}, ...
            "ruleCommands", {{"rules", "commands"}}, ...
            "ruleWeights", {{"rules", "weights"}}, ...
            "outputScale", {{"scaling", "pitchRateScaleDeg"}})
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/fis"])));
        end
    end

    methods (Test)
        function defaultConfigurationIsAccepted(testCase)
            testCase.verifyWarningFree(@() validateFuzzyConfiguration(fuzzyConfig()));
        end

        function everyVariableIsNormalised(testCase, variable)
            testCase.verifyEqual(fuzzyConfig().variables.(variable).range, [-1 1]);
        end

        function inferenceSettingsMatchTheDesign(testCase)
            inference = fuzzyConfig().inference;
            testCase.verifyEqual(inference.andMethod, "min");
            testCase.verifyEqual(inference.orMethod, "max");
            testCase.verifyEqual(inference.implicationMethod, "min");
            testCase.verifyEqual(inference.aggregationMethod, "max");
            testCase.verifyEqual(inference.defuzzificationMethod, "centroid");
        end

        function speedErrorScaleIsTenPercentOfRatedSpeed(testCase)
            % Rated speed is 12.1 rpm, so the scale is 1.21 rpm.
            testCase.verifyEqual(fuzzyConfig().scaling.maxSpeedError, ...
                1.21 * 2 * pi / 60, RelTol=1e-12);
        end

        function outputScaleRespectsTheActuator(testCase)
            testCase.verifyLessThanOrEqual(fuzzyConfig().scaling.pitchRateScaleDeg, ...
                actuatorConfig().reference.maxPitchRateDeg);
        end

        function outputScaleAboveTheActuatorLimitIsRejected(testCase)
            config = fuzzyConfig();
            config.scaling.pitchRateScaleDeg = actuatorConfig().reference.maxPitchRateDeg + 0.1;
            testCase.verifyInvalidValue(config);
        end

        function unusableScalingConstantsAreRejected(testCase, scalingConstant, unusableConstant)
            config = fuzzyConfig();
            config.scaling.(scalingConstant) = unusableConstant;
            testCase.verifyInvalidValue(config);
        end

        function unusableCornersAreRejected(testCase, unusableCorners)
            config = fuzzyConfig();
            config.variables.speedError.membershipFunctions(2).parameters = unusableCorners;
            testCase.verifyInvalidValue(config);
        end

        function gapBetweenFunctionsIsRejected(testCase)
            % Nothing would describe a speed error between -0.6 and -0.5.
            config = fuzzyConfig();
            config.variables.speedError.membershipFunctions(1).parameters = [-1 -1 -0.8 -0.6];
            config.variables.speedError.membershipFunctions(2).parameters = [-0.5 0 0.6];
            testCase.verifyInvalidValue(config);
        end

        function functionsThatOnlyTouchAreRejected(testCase)
            % Both functions are zero at the point where they touch.
            config = fuzzyConfig();
            config.variables.speedError.membershipFunctions(1).parameters = [-1 -1 -0.8 -0.6];
            testCase.verifyInvalidValue(config);
        end

        function uncoveredEndOfTheRangeIsRejected(testCase)
            config = fuzzyConfig();
            config.variables.speedError.membershipFunctions(3).parameters = [0 0.6 0.9 1];
            testCase.verifyInvalidValue(config);
        end

        function wrongOrderIsRejected(testCase)
            config = fuzzyConfig();
            functions = config.variables.speedError.membershipFunctions;
            config.variables.speedError.membershipFunctions = functions([2 1 3]);
            testCase.verifyInvalidValue(config);
        end

        function repeatedFunctionNameIsRejected(testCase)
            config = fuzzyConfig();
            config.variables.speedError.membershipFunctions(2).name = "Negative";
            testCase.verifyInvalidValue(config);
        end

        function unknownFunctionTypeIsRejected(testCase)
            config = fuzzyConfig();
            config.variables.speedError.membershipFunctions(2).type = "gaussmf";
            testCase.verifyInvalidValue(config);
        end

        function otherRangeIsRejected(testCase, variable)
            config = fuzzyConfig();
            config.variables.(variable).range = [-2 2];
            testCase.verifyInvalidValue(config);
        end

        function unknownInferenceMethodIsRejected(testCase)
            config = fuzzyConfig();
            config.inference.andMethod = "average";
            testCase.verifyInvalidValue(config);
        end

        function unusableRulesAreRejected(testCase, unusableRules)
            [name, value] = unusableRules{:};
            config = fuzzyConfig();
            config.rules.(name) = value;
            testCase.verifyInvalidValue(config);
        end

        function missingToolboxIsExplained(testCase)
            % Hide the toolbox, so that this also works where it is installed.
            originalPath = path;
            testCase.addTeardown(@() path(originalPath));
            location = which("mamfis");
            if ~isempty(location)
                rmpath(fileparts(location));
            end
            testCase.assertEmpty(which("mamfis"));
            testCase.verifyError(@() createPitchFIS(), "fuzzyPitch:createPitchFIS:missingToolbox");
        end

        function missingValueIsNamed(testCase, requiredField)
            config = removeValue(fuzzyConfig(), requiredField{:});
            testCase.verifyError(@() validateFuzzyConfiguration(config), ...
                "fuzzyPitch:validateFuzzyConfiguration:missingValue");
            try
                validateFuzzyConfiguration(config);
            catch exception
                testCase.verifySubstring(exception.message, char(requiredField{end}));
            end
        end
    end

    methods (Access = private)
        function verifyInvalidValue(testCase, config)
            testCase.verifyError(@() validateFuzzyConfiguration(config), ...
                "fuzzyPitch:validateFuzzyConfiguration:invalidValue");
        end
    end
end

function value = removeValue(value, name, varargin)
%REMOVEVALUE Remove a field, which may be nested in other structures.
if isempty(varargin)
    value = rmfield(value, name);
else
    value.(name) = removeValue(value.(name), varargin{:});
end
end
