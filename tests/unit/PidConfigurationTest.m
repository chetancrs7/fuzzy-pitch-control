classdef PidConfigurationTest < matlab.unittest.TestCase
    %PIDCONFIGURATIONTEST Check the PID design values and their validation.

    properties (TestParameter)
        % Each entry changes one value so that it cannot be used.
        unusableValue = { ...
            {["gains", "proportional"], -1}, {["gains", "integral"], -0.1}, ...
            {["gains", "derivative"], -5}, {["gains", "proportional"], NaN}, ...
            {["gains", "derivative"], Inf}, {["gains", "integral"], [1 2]}, ...
            {"gainStatus", "optimal"}, {"gainStatus", 3}, ...
            {"derivativeFilterTime", -0.1}, {"derivativeFilterTime", Inf}, ...
            {"outputLimitDeg", 0}, {"outputLimitDeg", 8.1}, {"outputLimitDeg", NaN}, ...
            {"integralLimitDeg", 0}, {"integralLimitDeg", NaN}, ...
            {"hasAntiWindup", 1}, {"sampleTime", 0}, {"sampleTime", NaN}, ...
            {["initial", "integralDeg"], 1.5}, {["initial", "integralDeg"], NaN}, ...
            {["initial", "speedError"], Inf}}
        missingField = {"gains", "gainStatus", "derivativeFilterTime", "outputLimitDeg", ...
            "integralLimitDeg", "hasAntiWindup", "sampleTime", "initial"}
    end

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/controllers"])));
        end
    end

    methods (Test)
        function projectValuesAreValid(testCase)
            testCase.verifyWarningFree(@() validatePidConfiguration(pidConfig()));
        end

        function limitsAndTimeStepComeFromTheActuator(testCase)
            % One source for each value, so controller and actuator cannot disagree.
            testCase.verifyEqual(pidConfig().outputLimitDeg, actuatorConfig().reference.maxPitchRateDeg);
            testCase.verifyEqual(pidConfig().sampleTime, simulationConfig().timeStep);
        end

        function gainsAreNotCalledValidated(testCase)
            % Turbulence and noise have not been simulated yet.
            testCase.verifyEqual(pidConfig().gainStatus, "tuned");
        end

        function unusableValuesAreRejected(testCase, unusableValue)
            path = cellstr(unusableValue{1});
            config = setfield(pidConfig(), path{:}, unusableValue{2});
            testCase.verifyError(@() createPidController(config), ...
                "fuzzyPitch:validatePidConfiguration:invalidValue");
        end

        function missingValuesAreReported(testCase, missingField)
            config = rmfield(pidConfig(), missingField);
            testCase.verifyError(@() createPidController(config), ...
                "fuzzyPitch:validatePidConfiguration:missingValue");
        end

        function missingGainsAreReported(testCase)
            for name = ["proportional", "integral", "derivative"]
                config = pidConfig();
                config.gains = rmfield(config.gains, name);
                testCase.verifyError(@() createPidController(config), ...
                    "fuzzyPitch:validatePidConfiguration:missingValue");
            end
        end

        function specialValuesAreAccepted(testCase)
            config = pidConfig();
            config.derivativeFilterTime = 0;  % no filter
            config.integralLimitDeg = Inf;    % no limit
            config.gains.integral = 0;        % no integral part
            config.initial.speedError = 0.01; % an earlier measurement
            testCase.verifyWarningFree(@() createPidController(config));
        end
    end
end
