classdef SimulationStorageTest < matlab.unittest.TestCase
    %SIMULATIONSTORAGETEST Check the recorded signals and the stored files.
    %   Every file is written to a temporary folder, never to results.

    properties
        Experiment
        Results
        Folder
    end

    methods (TestClassSetup)
        function simulateOnce(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/fis", "src/simulation", ...
                "src/turbine", "src/utilities"])));
            testCase.Experiment = createExperiment("wind_step", "pid", Duration=12);
            testCase.Results = simulateExperiment(testCase.Experiment);
        end
    end

    methods (TestMethodSetup)
        function createFolder(testCase)
            fixture = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.Folder = string(fixture.Folder);
        end
    end

    methods (Test)
        function everyRecordedSignalIsDescribed(testCase)
            % A new signal without a unit would be useless in a stored file.
            signals = describeSignals("pid");
            recorded = setdiff(string(fieldnames(testCase.Results)), ...
                ["controller", "controllerName", "isComplete", "stopReason"]);
            inner = "controller." + string(fieldnames(testCase.Results.controller));
            testCase.verifyEqual(sort(signals.Name), sort([recorded; inner]));
            testCase.verifyEqual(numel(unique(signals.Name)), height(signals));
            testCase.verifyTrue(all(strlength(signals.Unit) > 0 & strlength(signals.Description) > 0));
        end

        function descriptionMatchesTheFuzzyController(testCase)
            signals = describeSignals("fuzzy");
            inner = signals.Name(startsWith(signals.Name, "controller."));
            testCase.verifyEqual(sort(erase(inner, "controller.")), ...
                sort(string(fieldnames(createFuzzyControllerState()))));
        end

        function damagedResultsAreFound(testCase)
            damaged = testCase.Results;
            damaged.rotorSpeed(5) = NaN;
            testCase.verifyError(@() validateResults(damaged), "fuzzyPitch:validateResults:nonFiniteValue");

            damaged = testCase.Results;
            damaged.controller.integralDeg(end) = [];
            testCase.verifyError(@() validateResults(damaged), "fuzzyPitch:validateResults:sizeMismatch");

            damaged = rmfield(testCase.Results, "electricalPower");
            testCase.verifyError(@() validateResults(damaged), "fuzzyPitch:validateResults:missingSignal");

            damaged = testCase.Results;
            damaged.time(3) = damaged.time(2);
            testCase.verifyError(@() validateResults(damaged), "fuzzyPitch:validateResults:invalidTime");
        end

        function fileContainsTheCompleteRun(testCase)
            filePath = testCase.save(testCase.Experiment, testCase.Results);
            stored = load(filePath);
            testCase.verifyEqual(stored.experiment, testCase.Experiment);
            testCase.verifyEqual(stored.results, testCase.Results);
            testCase.verifyEqual(stored.signals, describeSignals("pid"));
            [folder, name] = fileparts(filePath);
            testCase.verifyEqual(stored.metadata.identifier, name);
            testCase.verifyEqual(folder, fullfile(testCase.Folder, "wind_step"));
            testCase.verifyMatches(name, "^wind_step_pid_\d{8}_\d{6}$");
            testCase.verifyEqual(stored.metadata.matlabRelease, "R" + version("-release"));
            testCase.verifyLessThan(abs(datetime("now") - stored.metadata.createdAt), minutes(5));
        end

        function storedExperimentGivesTheSameResult(testCase)
            stored = load(testCase.save(testCase.Experiment, testCase.Results));
            testCase.verifyEqual(simulateExperiment(stored.experiment), stored.results);
        end

        function earlierFilesAreNeverReplaced(testCase)
            % Three files within the same second need three names.
            paths = strings(1, 3);
            for index = 1:3
                paths(index) = testCase.save(testCase.Experiment, testCase.Results);
            end
            testCase.verifyEqual(numel(unique(paths)), 3);
            testCase.verifyTrue(all(isfile(paths)));
            testCase.verifyEqual(load(paths(1)).results, testCase.Results);
        end

        function earlyStopIsVisibleInTheFileName(testCase)
            % Less than half the rated speed as reference closes the blades
            % beyond the 30 degrees at which the aerodynamic data end.
            stoppedExperiment = createExperiment("wind_step", "pid", ReferenceRotorSpeed=0.5);
            results = testCase.verifyWarning(@() simulateExperiment(stoppedExperiment), ...
                "fuzzyPitch:simulateClosedLoop:leftTable");
            testCase.assertFalse(results.isComplete);
            filePath = testCase.save(stoppedExperiment, results);
            testCase.verifySubstring(filePath, "_stopped");
            testCase.verifyGreaterThan(strlength(load(filePath).results.stopReason), 0);
        end

        function resultsOfAnotherControllerAreRejected(testCase)
            other = createExperiment("wind_step", "fuzzy", Duration=12);
            testCase.verifyError(@() testCase.save(other, testCase.Results), ...
                "fuzzyPitch:saveSimulationResult:wrongResults");
        end
    end

    methods (Access = private)
        function filePath = save(testCase, experiment, results)
            filePath = saveSimulationResult(experiment, results, Folder=testCase.Folder);
        end
    end
end
