classdef ExperimentConfigurationTest < matlab.unittest.TestCase
    %EXPERIMENTCONFIGURATIONTEST Check the description of a simulation.
    %   Most tests use the PID controller, which needs no toolbox.

    properties (TestParameter)
        controllerType = {"fuzzy", "pid"}
        scenarioName = {"wind_step", "combined_disturbances"}
    end

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/fis", "src/simulation", ...
                "src/turbine", "src/utilities"])));
        end
    end

    methods (Test)
        function experimentCollectsTheProjectSettings(testCase)
            experiment = createExperiment("steady_state", "pid");
            turbine = getTurbineParameters();
            testCase.verifyEqual(experiment.name, "steady_state");
            testCase.verifyEqual(experiment.duration, 40);
            testCase.verifyEqual(experiment.timeStep, simulationConfig().timeStep);
            testCase.verifyEqual(experiment.wind.windSpeeds, 18);
            testCase.verifyEqual(experiment.referenceRotorSpeed, turbine.ratedRotorSpeed);
            testCase.verifyEqual(experiment.initialRotorSpeed, 1.05 * turbine.ratedRotorSpeed);
            testCase.verifyEqual(experiment.initialPitchAngle, findSteadyPitchAngle(turbine, 18));
            testCase.verifyEqual(experiment.controllerConfig, pidConfig());
            testCase.verifyEqual(experiment.actuatorConfig, actuatorConfig());
            testCase.verifyEqual(experiment.turbineConfig, turbineConfig());
        end

        function onlyTheControllerDiffers(testCase)
            % Creating the description needs no toolbox, also for "fuzzy".
            fuzzy = createExperiment("wind_step", "FUZZY");
            pid = createExperiment("wind_step", "PID");
            testCase.verifyEqual([fuzzy.controllerType, pid.controllerType], ["fuzzy", "pid"]);
            testCase.verifyEqual(fuzzy.controllerConfig, fuzzyConfig());
            controllerFields = ["controllerType", "controllerConfig"];
            testCase.verifyEqual(rmfield(fuzzy, controllerFields), rmfield(pid, controllerFields));
        end

        function everyOptionReachesTheSimulation(testCase)
            turbineSettings = turbineConfig();
            turbineSettings.reference.ratedElectricalPower = 4.5e6;
            actuatorSettings = actuatorConfig();
            actuatorSettings.reference.maxPitchRateDeg = 2;
            actuatorSettings.assumed.timeConstant = 0.6;
            controllerSettings = pidConfig();
            controllerSettings.gains.proportional = 100;
            controllerSettings.outputLimitDeg = 1.5;
            experiment = createExperiment("wind_step", "pid", Duration=12, TimeStep=0.025, ...
                ReferenceRotorSpeed=1.2, InitialRotorSpeed=1.3, InitialPitchAngle=0.2, ...
                ControllerConfig=controllerSettings, ActuatorConfig=actuatorSettings, ...
                TurbineConfig=turbineSettings);
            results = simulateExperiment(experiment);

            testCase.verifyEqual(results.time, (0:0.025:12).', AbsTol=1e-12);
            testCase.verifyEqual(results.referenceRotorSpeed(1), 1.2);
            testCase.verifyEqual(results.rotorSpeed(1), 1.3);
            testCase.verifyEqual(results.pitchAngle(1), 0.2);
            testCase.verifyEqual(results.controller.proportionalDeg(1), 100 * 0.1, AbsTol=1e-9);
            testCase.verifyEqual(max(results.pitchRateCommandDeg), 1.5);
            testCase.verifyEqual(results.generatorTorque(1), ...
                getTurbineParameters(turbineSettings).generatorTorque);
            % After one time step, a lag of 0.6 s has let 4 % of the command pass.
            testCase.verifyEqual(results.pitchRateDeg(2), 1.5 * (1 - exp(-0.025 / 0.6)), AbsTol=1e-9);
        end

        function changedScenarioIsAccepted(testCase)
            scenario = findScenario("wind_step");
            scenario.name = "small_step";
            scenario.windSpeeds = [15 15.5];
            scenario.duration = 12;
            results = simulateExperiment(createExperiment(scenario, "pid"));
            testCase.verifyEqual(results.windSpeed([1 end]), [15; 15.5]);
            testCase.verifyEqual(results.time(end), 12);
        end

        function simulationReadsNothingButTheExperiment(testCase, controllerType, scenarioName)
            % A stored experiment must give the same result after any change of
            % the project settings. Here, reading them causes an error.
            testCase.assumeTrue(controllerType == "pid" || ~isempty(which("mamfis")), ...
                "Fuzzy Logic Toolbox is not installed.");
            experiment = createExperiment(scenarioName, controllerType, Duration=12);
            expected = simulateExperiment(experiment);
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            for file = ["simulationConfig", "experimentConfig", "disturbanceConfig", "pidConfig", ...
                    "fuzzyConfig", "turbineConfig", "actuatorConfig"]
                writelines(["function config = " + file + "()", ...
                    "error(""test:settingsWereRead"", ""The project settings were read."");", "end"], ...
                    fullfile(folder, file + ".m"));
            end
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(folder));
            testCase.verifyError(@() createExperiment("wind_step", "pid"), "test:settingsWereRead");
            testCase.verifyEqual(simulateExperiment(experiment), expected);
        end

        function slowerActuatorAlsoLimitsTheController(testCase)
            slow = actuatorConfig();
            slow.reference.maxPitchRateDeg = 3;
            experiment = createExperiment("wind_step", "pid", ActuatorConfig=slow);
            testCase.verifyEqual(experiment.controllerConfig.outputLimitDeg, 3);

            % Scaling the fuzzy output would change every command, so the user
            % has to decide.
            testCase.verifyError(@() createExperiment("wind_step", "fuzzy", ActuatorConfig=slow), ...
                "fuzzyPitch:validateFuzzyConfiguration:invalidValue");
            scaled = fuzzyConfig();
            scaled.scaling.pitchRateScaleDeg = 3;
            testCase.verifyWarningFree(@() createExperiment("wind_step", "fuzzy", ...
                ActuatorConfig=slow, ControllerConfig=scaled));
        end

        function fasterActuatorAllowsAHigherLimit(testCase)
            fast = actuatorConfig();
            fast.reference.maxPitchRateDeg = 12;
            controllerSettings = pidConfig();
            controllerSettings.outputLimitDeg = 12;
            experiment = createExperiment("wind_step", "pid", Duration=12, ...
                ActuatorConfig=fast, ControllerConfig=controllerSettings);
            testCase.verifyWarningFree(@() simulateExperiment(experiment));
        end

        function experimentContainsOnlyPlainData(testCase)
            % Functions and objects cannot be trusted to survive in a file.
            for type = ["fuzzy", "pid"]
                testCase.verifyPlainData(createExperiment("multiple_wind_changes", type), type);
            end
        end

        function experimentContainsNoPathOfThisComputer(testCase)
            experiment = createExperiment("wind_step", "pid");
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.verifyFalse(contains(jsonencode(experiment), jsonencode(projectRoot)));
            testCase.verifyTrue(isfile(fullfile(projectRoot, experiment.turbineConfig.aerodynamics.tableFile)));
        end

        function unusableExperimentsAreRejected(testCase)
            invalid = "fuzzyPitch:validateExperiment:invalidValue";
            changes = { ...
                "timeStep", 0
                "timeStep", -0.01
                "timeStep", NaN
                "timeStep", 1000
                "timeStep", "fast"
                "duration", Inf
                "duration", [10 20]
                "referenceRotorSpeed", 0
                "initialRotorSpeed", -1
                "initialPitchAngle", NaN
                "controllerType", "neural"
                "name", "../elsewhere"
                "name", "wind step"};
            for row = 1:size(changes, 1)
                experiment = createExperiment("wind_step", "pid");
                experiment.(changes{row, 1}) = changes{row, 2};
                testCase.verifyError(@() simulateExperiment(experiment), invalid, changes{row, 1});
            end
        end

        function errorNamesTheField(testCase)
            experiment = createExperiment("wind_step", "pid");
            testCase.verifySubstring(captureMessage(@() createExperiment( ...
                "wind_step", "pid", TimeStep=-1)), "timeStep");
            testCase.verifyError(@() simulateExperiment(rmfield(experiment, "duration")), ...
                "fuzzyPitch:validateExperiment:missingValue");
            testCase.verifySubstring(captureMessage(@() simulateExperiment( ...
                rmfield(experiment, "duration"))), "duration");
        end

        function wrongPartsAreRejected(testCase)
            experiment = createExperiment("wind_step", "pid");
            experiment.wind.windSpeeds = 14;
            testCase.verifyError(@() simulateExperiment(experiment), ...
                "fuzzyPitch:createWindProfile:wrongNumberOfSpeeds");

            tooFast = pidConfig();
            tooFast.outputLimitDeg = 10;
            testCase.verifyError(@() createExperiment("wind_step", "pid", ControllerConfig=tooFast), ...
                "fuzzyPitch:validatePidConfiguration:invalidValue");
            testCase.verifyError(@() createExperiment("wind_step", "neural"), ...
                "fuzzyPitch:createExperiment:unknownController");
            testCase.verifyError(@() createExperiment("hurricane", "pid"), ...
                "fuzzyPitch:findScenario:unknownScenario");
            testCase.verifyError(@() createExperiment(struct("name", "x"), "pid"), ...
                "fuzzyPitch:createExperiment:incompleteScenario");
        end
    end

    methods (Access = private)
        function verifyPlainData(testCase, value, label)
            if isstruct(value)
                for name = string(fieldnames(value)).'
                    testCase.verifyPlainData([value.(name)], label + "." + name);
                end
            else
                testCase.verifyTrue(isnumeric(value) || islogical(value) || ischar(value) || ...
                    isstring(value) || iscell(value), label);
            end
        end
    end
end

function message = captureMessage(action)
%CAPTUREMESSAGE Text of the error that the action causes.
message = "";
try
    action();
catch exception
    message = string(exception.message);
end
end
