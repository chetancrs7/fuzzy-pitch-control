classdef DisturbanceExperimentTest < matlab.unittest.TestCase
    %DISTURBANCEEXPERIMENTTEST Check the configured experiments and their reports.
    %   Files are written only to temporary folders.

    properties
        ProjectRoot
        Scenarios
    end

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            testCase.ProjectRoot = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(testCase.ProjectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/fis", ...
                "src/simulation", "src/turbine", "src/utilities"])));
            for scenario = experimentConfig().scenarios
                testCase.Scenarios.(scenario.name) = scenario;
            end
        end
    end

    methods (Test)
        % --- Configuration ---
        function sevenExperimentsExist(testCase)
            testCase.verifyEqual(string(fieldnames(testCase.Scenarios)).', ["baseline", "turbulent_wind", ...
                "sensor_noise", "positive_bias", "negative_bias", "sensor_filter", "combined_disturbances"]);
            allNames = [[simulationConfig().scenarios.name], [experimentConfig().scenarios.name]];
            testCase.verifyEqual(numel(unique(allNames)), 12);
            for name = allNames
                experiment = createExperiment(name, "pid");
                testCase.verifyEqual(experiment.name, name);
            end
        end

        function everythingIsOffUnlessSwitchedOn(testCase)
            settings = disturbanceConfig();
            testCase.verifyFalse(settings.turbulence.isEnabled);
            testCase.verifyFalse(settings.sensor.noise.isEnabled);
            testCase.verifyEqual(settings.sensor.bias.value, 0);
            testCase.verifyFalse(settings.sensor.filter.isEnabled);
            for scenario = simulationConfig().scenarios
                testCase.verifyEqual(scenario.turbulence, settings.turbulence);
                testCase.verifyEqual(scenario.sensor, settings.sensor);
            end
        end

        function everyExperimentDiffersOnlyWhereItShould(testCase)
            s = testCase.Scenarios;
            undisturbed = disturbanceConfig();
            for name = ["sensor_noise", "positive_bias", "negative_bias", "sensor_filter"]
                testCase.verifyEqual(s.(name).turbulence, undisturbed.turbulence, name);
                testCase.verifyEqual(s.(name).windSpeeds, s.baseline.windSpeeds, name);
                testCase.verifyEqual(s.(name).duration, s.baseline.duration, name);
            end
            testCase.verifyEqual(s.baseline.sensor, undisturbed.sensor);
            testCase.verifyEqual(s.turbulent_wind.sensor, undisturbed.sensor);

            % The filter is the only difference between C and F.
            testCase.verifyEqual(s.sensor_filter.sensor.noise, s.sensor_noise.sensor.noise);
            testCase.verifyEqual(s.sensor_filter.sensor.bias, s.sensor_noise.sensor.bias);
            testCase.verifyFalse(s.sensor_noise.sensor.filter.isEnabled);
            testCase.verifyTrue(s.sensor_filter.sensor.filter.isEnabled);

            % D and E are mirror images, and G combines B, C and D.
            testCase.verifyGreaterThan(s.positive_bias.sensor.bias.value, 0);
            testCase.verifyEqual(s.negative_bias.sensor.bias.value, -s.positive_bias.sensor.bias.value);
            combined = s.combined_disturbances;
            testCase.verifyEqual(combined.turbulence, s.turbulent_wind.turbulence);
            testCase.verifyEqual(combined.duration, s.turbulent_wind.duration);
            testCase.verifyEqual(combined.sensor.noise, s.sensor_noise.sensor.noise);
            testCase.verifyEqual(combined.sensor.bias.value, s.positive_bias.sensor.bias.value);
        end

        function experimentRecordsEverySetting(testCase)
            experiment = createExperiment("combined_disturbances", "pid");
            scenario = testCase.Scenarios.combined_disturbances;
            testCase.verifyEqual(experiment.wind.turbulence, scenario.turbulence);
            testCase.verifyEqual(experiment.sensor, scenario.sensor);
            testCase.verifyTrue(all(isfield(experiment, ["name", "controllerType", "controllerConfig", ...
                "duration", "timeStep", "turbineConfig", "actuatorConfig", "referenceRotorSpeed"])));
        end

        function turbulentRunStartsInBalance(testCase)
            experiment = createExperiment("turbulent_wind", "pid");
            turbine = getTurbineParameters();
            wind = createExperimentWind(experiment.wind, turbine.rotorRadius, experiment.duration);
            testCase.verifyEqual(experiment.initialPitchAngle, findSteadyPitchAngle(turbine, wind.valueAt(0)));
            testCase.verifyNotEqual(wind.valueAt(0), experiment.wind.windSpeeds);
        end

        function wrongDisturbancesAreRejected(testCase)
            scenario = testCase.Scenarios.combined_disturbances;
            scenario.sensor.filter.isEnabled = true;
            scenario.sensor.filter.timeConstant = 0;
            testCase.verifyError(@() createExperiment(scenario, "pid"), ...
                "fuzzyPitch:validateSensorConfiguration:invalidValue");

            scenario = testCase.Scenarios.turbulent_wind;
            scenario.turbulence.intensity = 10;
            testCase.verifyError(@() createExperiment(scenario, "pid"), ...
                "fuzzyPitch:validateTurbulenceConfiguration:invalidValue");

            experiment = createExperiment("turbulent_wind", "pid");
            experiment.wind.turbulence.seed = -1;
            testCase.verifyError(@() simulateExperiment(experiment), ...
                "fuzzyPitch:validateTurbulenceConfiguration:invalidValue");
        end

        function experimentFromAnOlderFileStillRuns(testCase)
            % Files from before this feature have no turbulence and no sensor.
            experiment = createExperiment("wind_step", "pid", Duration=12);
            expected = simulateExperiment(experiment);
            experiment = rmfield(experiment, "sensor");
            experiment.wind = rmfield(experiment.wind, "turbulence");
            testCase.verifyEqual(simulateExperiment(experiment), expected);
        end

        % --- Reports ---
        function summaryMatchesTheSignals(testCase)
            [experiment, results] = testCase.runShort("sensor_noise");
            summary = summarizeSimulation(experiment, results, [5 Inf]);
            isUsed = results.time >= 5;
            testCase.verifyEqual([summary.Experiment, summary.Controller], ["sensor_noise", "pid"]);
            testCase.verifyEqual(summary.MeanSpeed, mean(results.rotorSpeedRpm(isUsed)));
            testCase.verifyEqual(summary.HighestSpeed, max(results.rotorSpeedRpm(isUsed)));
            testCase.verifyEqual(summary.ErrorSpread, ...
                std(results.filteredRotorSpeedRpm(isUsed) - results.rotorSpeedRpm(isUsed)), AbsTol=1e-12);
            testCase.verifyEqual(summary.LimitShare, ...
                100 * mean(abs(results.controllerOutputDeg(isUsed)) >= 8 - 1e-6), AbsTol=1e-9);
            testCase.verifyEqual(numel(summary.Properties.VariableUnits), width(summary));
            testCase.verifyError(@() summarizeSimulation(experiment, results), ...
                "fuzzyPitch:summarizeSimulation:emptyRange"); % the run ends before 20 s
        end

        function figureShowsOnlyWhatHappened(testCase)
            expectedPanels = struct("turbulent_wind", 6, "sensor_noise", 6, "combined_disturbances", 8);
            for name = string(fieldnames(expectedPanels)).'
                [~, results] = testCase.runShort(name);
                panels = testCase.drawPanels(results);
                testCase.verifyNumElements(panels, expectedPanels.(name), name);
            end
        end

        function figureSeparatesMeasuredAndActualSpeed(testCase)
            scenario = testCase.Scenarios.sensor_filter;
            scenario.duration = 10;
            results = simulateExperiment(createExperiment(scenario, "pid"));
            panels = testCase.drawPanels(results);
            titles = arrayfun(@(panel) string(panel.Title.String), panels);
            lines = flip(findobj(panels(titles == "Rotor speed: measured and actual"), "Type", "line"));
            testCase.verifyEqual(string({lines.DisplayName}), ["Measured", "Filtered", "Actual", "Reference"]);
            signals = ["measuredRotorSpeedRpm", "filteredRotorSpeedRpm", ...
                "rotorSpeedRpm", "referenceRotorSpeedRpm"];
            for index = 1:4
                testCase.verifyEqual(lines(index).YData.', results.(signals(index)));
            end
            actual = findobj(panels(titles == "Actual rotor speed"), "DisplayName", "Actual");
            testCase.verifyEqual(actual.YData.', results.rotorSpeedRpm);
        end

        function figureCanShowASection(testCase)
            [~, results] = testCase.runShort("sensor_noise");
            panels = testCase.drawPanels(results, TimeRange=[4 6]);
            testCase.verifyEqual(vertcat(panels.XLim), repmat([4 6], numel(panels), 1), AbsTol=1e-9);
            testCase.verifyError(@() plotDisturbanceResults(results, "Test", TimeRange=[50 60]), ...
                "fuzzyPitch:plotDisturbanceResults:emptyRange");
        end

        function runnerStoresDataFigureAndTable(testCase)
            % A copy of the project keeps the real results folder untouched.
            folder = string(testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            copyfile(fullfile(testCase.ProjectRoot, "src"), fullfile(folder, "src"));
            copyfile(fullfile(testCase.ProjectRoot, "data"), fullfile(folder, "data"));
            for output = ["simulations", "figures", "tables"]
                mkdir(fullfile(folder, "results", output));
            end
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(folder, "src"), ...
                IncludingSubfolders=true));
            [text, summary, runs] = evalc("runExperiments(""sensor_noise"", ""PID"")");

            testCase.verifyEqual([summary.Experiment, summary.Controller], ["sensor_noise", "pid"]);
            testCase.verifySubstring(text, "7 of 7 checks passed");
            dataFile = dir(fullfile(folder, "results", "simulations", "sensor_noise", "*.mat"));
            testCase.assertNumElements(dataFile, 1);
            stored = load(fullfile(dataFile.folder, dataFile.name));
            testCase.verifyEqual(stored.results, runs.sensor_noise.pid);
            testCase.verifyEqual(stored.experiment.sensor, testCase.Scenarios.sensor_noise.sensor);
            for file = ["figures/sensor_noise_pid_overview.png", "figures/sensor_noise_pid_detail.png", ...
                    "tables/sensor_noise_summary.csv"]
                testCase.verifyTrue(isfile(fullfile(folder, "results", file)), file);
            end
        end
    end

    methods (Access = private)
        function [experiment, results] = runShort(~, name)
            experiment = createExperiment(name, "pid", Duration=10);
            results = simulateExperiment(experiment);
        end

        function panels = drawPanels(testCase, results, varargin)
            figureHandle = plotDisturbanceResults(results, "Test", varargin{:});
            testCase.addTeardown(@() close(figureHandle));
            panels = findobj(figureHandle, "Type", "axes");
        end
    end
end
