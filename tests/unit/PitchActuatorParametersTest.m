classdef PitchActuatorParametersTest < matlab.unittest.TestCase
    %PITCHACTUATORPARAMETERSTEST Check actuator values, units and validation.

    properties (TestParameter)
        % Group, field and a value that must be rejected.
        unusableValue = struct( ...
            "rateIsZero", {{"reference", "maxPitchRateDeg", 0}}, ...
            "rateIsNegative", {{"reference", "maxPitchRateDeg", -8}}, ...
            "rateIsInfinite", {{"reference", "maxPitchRateDeg", Inf}}, ...
            "rateIsText", {{"reference", "maxPitchRateDeg", "8"}}, ...
            "maximumEqualsMinimum", {{"reference", "maxPitchAngleDeg", 0}}, ...
            "minimumAboveMaximum", {{"reference", "minPitchAngleDeg", 91}}, ...
            "angleIsNaN", {{"reference", "minPitchAngleDeg", NaN}}, ...
            "timeConstantIsNegative", {{"assumed", "timeConstant", -0.1}}, ...
            "timeConstantIsNaN", {{"assumed", "timeConstant", NaN}}, ...
            "sampleTimeIsZero", {{"simulation", "sampleTime", 0}}, ...
            "sampleTimeIsArray", {{"simulation", "sampleTime", [0.1 0.2]}}, ...
            "startIsBelowMinimum", {{"simulation", "initialPitchAngleDeg", -1}}, ...
            "startIsAboveMaximum", {{"simulation", "initialPitchAngleDeg", 90.1}})
        requiredField = struct( ...
            "minPitchAngleDeg", {{"reference", "minPitchAngleDeg"}}, ...
            "maxPitchAngleDeg", {{"reference", "maxPitchAngleDeg"}}, ...
            "maxPitchRateDeg", {{"reference", "maxPitchRateDeg"}}, ...
            "timeConstant", {{"assumed", "timeConstant"}}, ...
            "sampleTime", {{"simulation", "sampleTime"}}, ...
            "initialPitchAngleDeg", {{"simulation", "initialPitchAngleDeg"}})
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture( ...
                fullfile(projectRoot, ["config", "src/actuator"])));
        end
    end

    methods (Test)
        function limitsMatchTheRadianValuesInTheReport(testCase)
            % The controller source code in Appendix C of the NREL report
            % repeats the limits in radians: PC_MinPit, PC_MaxPit, PC_MaxRat.
            actuator = getPitchActuatorParameters();
            testCase.verifyEqual(actuator.minPitchAngle, 0);
            testCase.verifyEqual(actuator.maxPitchAngle, 1.570796, AbsTol=1e-6);
            testCase.verifyEqual(actuator.maxPitchRate, 0.1396263, AbsTol=1e-7);
        end

        function defaultValuesDescribeAUsableActuator(testCase)
            actuator = getPitchActuatorParameters();
            testCase.verifyGreaterThan(actuator.maxPitchAngle, actuator.minPitchAngle);
            testCase.verifyGreaterThan(actuator.maxPitchRate, 0);
            % Without a lag the model would be the instantaneous connection
            % that this module exists to avoid.
            testCase.verifyGreaterThan(actuator.timeConstant, 0);
            % The controller must act several times within the response time.
            testCase.verifyLessThan(actuator.sampleTime, actuator.timeConstant / 5);
        end

        function changedConfigurationChangesTheParameters(testCase)
            config = actuatorConfig();
            config.reference.maxPitchRateDeg = 180;
            config.assumed.timeConstant = 0.5;
            config.simulation.initialPitchAngleDeg = 45;
            actuator = getPitchActuatorParameters(config);
            testCase.verifyEqual(actuator.maxPitchRate, pi, RelTol=1e-12);
            testCase.verifyEqual(actuator.timeConstant, 0.5);
            testCase.verifyEqual(actuator.initialPitchAngle, pi / 4, RelTol=1e-12);
        end

        function missingParameterIsNamed(testCase, requiredField)
            [group, name] = requiredField{:};
            config = actuatorConfig();
            config.(group) = rmfield(config.(group), name);
            testCase.verifyError(@() getPitchActuatorParameters(config), ...
                "fuzzyPitch:getPitchActuatorParameters:missingParameter");
            try
                getPitchActuatorParameters(config);
            catch exception
                testCase.verifySubstring(exception.message, char(group + "." + name));
            end
        end

        function unusableValuesAreRejected(testCase, unusableValue)
            [group, name, value] = unusableValue{:};
            config = actuatorConfig();
            config.(group).(name) = value;
            testCase.verifyError(@() getPitchActuatorParameters(config), ...
                "fuzzyPitch:getPitchActuatorParameters:invalidParameter");
        end
    end
end
