classdef ScenarioSimulationTest < matlab.unittest.TestCase
    %SCENARIOSIMULATIONTEST Every scenario with both controllers.
    %   The tests cover the complete chain: description, simulation, checks and
    %   stored file. The fuzzy runs need Fuzzy Logic Toolbox and are skipped
    %   without it. No test compares the quality of the controllers.

    properties
        Runs = struct()
    end

    properties (TestParameter)
        scenario = {"steady_state", "wind_step", "wind_ramp", "wind_decrease", "multiple_wind_changes"}
        controllerType = {"fuzzy", "pid"}
    end

    methods (TestClassSetup)
        function simulateEverything(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/fis", ...
                "src/simulation", "src/turbine", "src/utilities"])));
            types = ["fuzzy", "pid"];
            if isempty(which("mamfis"))
                types = "pid";
            end
            for name = [simulationConfig().scenarios.name]
                for type = types
                    experiment = createExperiment(name, type);
                    testCase.Runs.(name).(type) = struct("experiment", experiment, ...
                        "results", simulateExperiment(experiment));
                end
            end
        end
    end

    methods (Test)
        function everyScenarioIsTested(testCase)
            % A new scenario must also be added to the parameter of this class.
            property = findprop(testCase, "scenario");
            testCase.verifyEqual(sort(string(fieldnames(testCase.Runs))), ...
                sort([property.DefaultValue{:}]).');
        end

        function simulationReachesItsEnd(testCase, scenario, controllerType)
            run = testCase.getRun(scenario, controllerType);
            testCase.verifyTrue(run.results.isComplete);
            testCase.verifyEqual(run.results.stopReason, "");
            testCase.verifyEqual(run.results.time(end), run.experiment.duration, AbsTol=1e-12);
            testCase.verifyEqual(run.results.controllerName, controllerType);
        end

        function startValuesAreTheFirstRow(testCase, scenario, controllerType)
            run = testCase.getRun(scenario, controllerType);
            testCase.verifyEqual(run.results.time(1), 0);
            testCase.verifyEqual(run.results.rotorSpeed(1), run.experiment.initialRotorSpeed);
            testCase.verifyEqual(run.results.pitchAngle(1), run.experiment.initialPitchAngle);
            testCase.verifyEqual(run.results.pitchRateDeg(1), 0);
            testCase.verifyEqual(run.results.windSpeed(1), run.experiment.wind.windSpeeds(1));
            testCase.verifyEqual(run.results.controller.speedErrorRate(1), 0);
        end

        function physicalLawsHold(testCase, scenario, controllerType)
            run = testCase.getRun(scenario, controllerType);
            checks = checkPhysicalConsistency(run.results, ...
                getTurbineParameters(run.experiment.turbineConfig), ...
                getPitchActuatorParameters(run.experiment.actuatorConfig));
            testCase.verifyTrue(all(checks.IsPassed), join(checks.Check(~checks.IsPassed), ", "));
        end

        function commandCountersAGrowingError(testCase, scenario, controllerType)
            % A rotor that is more than 1 % too fast and speeds up needs blades
            % that turn towards feather, and the other way round.
            results = testCase.getRun(scenario, controllerType).results;
            direction = sign(results.speedError);
            isGrowing = abs(results.speedError) > 0.01 * results.referenceRotorSpeed & ...
                direction .* results.angularAcceleration > 0;
            testCase.verifyGreaterThan( ...
                min([1; direction(isGrowing) .* results.pitchRateCommandDeg(isGrowing)]), 0);
        end

        function bothControllersFaceTheSameConditions(testCase, scenario)
            fuzzy = testCase.getRun(scenario, "fuzzy").results;
            pid = testCase.getRun(scenario, "pid").results;
            for name = ["time", "windSpeed", "referenceRotorSpeed"]
                testCase.verifyEqual(pid.(name), fuzzy.(name), name);
            end
            for name = ["rotorSpeed", "pitchAngle", "pitchRateDeg"]
                testCase.verifyEqual(pid.(name)(1), fuzzy.(name)(1), name);
            end
        end

        function storedRunCanBeRepeated(testCase, controllerType)
            run = testCase.getRun("steady_state", controllerType);
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder;
            stored = load(saveSimulationResult(run.experiment, run.results, Folder=folder));
            testCase.verifyEqual(stored.signals, describeSignals(controllerType));
            testCase.verifyEqual(simulateExperiment(stored.experiment), stored.results);
        end
    end

    methods (Access = private)
        function run = getRun(testCase, scenario, controllerType)
            testCase.assumeTrue(isfield(testCase.Runs.(scenario), controllerType), ...
                "Fuzzy Logic Toolbox is not installed.");
            run = testCase.Runs.(scenario).(controllerType);
        end
    end
end
