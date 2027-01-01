classdef ControllerComparisonTest < matlab.unittest.TestCase
    %CONTROLLERCOMPARISONTEST Check that the comparison is fair and loses nothing.
    %   Short simulations are enough, because the tests ask how results are collected
    %   and not how good a controller is.

    properties
        Settings
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/comparison", "src/controllers", "src/evaluation", ...
                "src/fis", "src/optimisation", "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Settings = comparisonConfig();
        end
    end

    methods (Test)
        % --- Design of the comparison ---
        function allFourConfigurationsAreLabelled(testCase)
            configurations = testCase.Settings.configurations;
            testCase.verifyEqual([configurations.name], ...
                ["fuzzy_original", "pid_original", "fuzzy_tuned", "pid_tuned"]);
            expected = {fuzzyConfig(), pidConfig(), tunedFuzzyConfig(), tunedPidConfig()};
            for index = 1:4
                testCase.verifyEqual(configurations(index).config, expected{index});
                testCase.verifyEqual(configurations(index).name, ...
                    configurations(index).controllerType + "_" + configurations(index).settings);
            end
        end

        function pairsNeverMixControllerAndSettings(testCase)
            % A difference has one cause only: the controller or its settings.
            configurations = testCase.Settings.configurations;
            for pair = testCase.Settings.pairs
                first = configurations([configurations.name] == pair.first);
                second = configurations([configurations.name] == pair.second);
                hasOtherController = first.controllerType ~= second.controllerType;
                hasOtherSettings = first.settings ~= second.settings;
                testCase.verifyTrue(xor(hasOtherController, hasOtherSettings), pair.title);
            end
        end

        function everyPlannedExperimentExists(testCase)
            cases = testCase.Settings.cases;
            testCase.verifyEqual(unique([cases.experiment], "stable"), ...
                ["steady_wind", "wind_step", "wind_ramp", "wind_decrease", "turbulent_wind", ...
                "sensor_noise", "sensor_bias", "combined_disturbances"]);
            testCase.verifyEqual(numel(unique([cases.name])), numel(cases));
            for item = cases
                testCase.verifyEqual(item.scenario.name, item.name);
                isRandom = item.scenario.turbulence.isEnabled || item.scenario.sensor.noise.isEnabled;
                testCase.verifyEqual(~isempty(item.seeds), isRandom, item.name);
            end
        end

        function seedsWereNeverUsedForTuning(testCase)
            settings = optimisationConfig();
            known = [settings.tuningCases.scenario, settings.validationCases.scenario, ...
                experimentConfig().scenarios];
            turbulence = [known.turbulence];
            sensors = [known.sensor];
            noise = [sensors.noise];
            usedSeeds = [[turbulence.seed], [noise.seed]];
            for item = testCase.Settings.cases
                testCase.verifyEmpty(intersect(item.seeds, usedSeeds), item.name);
                testCase.verifyEqual(numel(unique(item.seeds)), numel(item.seeds));
            end
        end

        % --- Identical conditions ---
        function onlyTheControllerDiffers(testCase)
            item = testCase.findCase("combined_18");
            experiments = createComparisonExperiments(item, testCase.Settings.configurations, 305);
            testCase.verifyEqual([experiments.controllerType], ["fuzzy", "pid", "fuzzy", "pid"]);
            shared = rmfield(experiments, ["controllerType", "controllerConfig"]);
            for index = 2:4
                testCase.verifyEqual(shared(index), shared(1));
            end
            testCase.verifyEqual(shared(1).wind.turbulence.seed, 305);
            testCase.verifyEqual(shared(1).sensor.noise.seed, 305);
        end

        function differentConditionsStopTheComparison(testCase)
            item = testCase.findCase("combined_18");
            original = createComparisonExperiments(item, testCase.Settings.configurations(1:2), 305);
            identifier = "fuzzyPitch:checkIdenticalConditions:differentConditions";

            changed = original;
            changed(2).wind.turbulence.seed = 306;
            testCase.verifyError(@() checkIdenticalConditions(changed), identifier);
            changed = original;
            changed(2).sensor.filter.isEnabled = true;
            testCase.verifyError(@() checkIdenticalConditions(changed), identifier);
            changed = original;
            changed(2).initialRotorSpeed = 1.01 * changed(2).initialRotorSpeed;
            testCase.verifyError(@() checkIdenticalConditions(changed), identifier);
            changed = original;
            changed(2).actuatorConfig.reference.maxPitchRateDeg = 7;
            testCase.verifyError(@() checkIdenticalConditions(changed), identifier);
            changed = original;
            changed(2).timeStep = 0.025;
            testCase.verifyError(@() checkIdenticalConditions(changed), identifier);
        end

        function differentSignalsStopTheComparison(testCase)
            % The recorded signals are checked as well, and not only the plan.
            item = testCase.shorten("combined_18", 2, 305);
            experiments = createComparisonExperiments(item, testCase.Settings.configurations(1:2), 305);
            results = {simulateExperiment(experiments(1)), simulateExperiment(experiments(2))};
            checkIdenticalConditions(experiments, results);
            testCase.verifyNotEqual(results{1}.rotorSpeed, results{2}.rotorSpeed);

            identifier = "fuzzyPitch:checkIdenticalConditions:differentConditions";
            for name = ["windSpeed", "sensorNoise", "sensorBias", "referenceRotorSpeed"]
                changed = results;
                changed{2}.(name)(50) = changed{2}.(name)(50) + 1e-9;
                testCase.verifyError(@() checkIdenticalConditions(experiments, changed), identifier, name);
            end
            changed = results;
            changed{2}.pitchAngle(1) = changed{2}.pitchAngle(1) + 1e-9;
            testCase.verifyError(@() checkIdenticalConditions(experiments, changed), identifier);
            checkIdenticalConditions(experiments, {results{1}, []}); % after a failed simulation
        end

        % --- Running ---
        function everyTrialBelongsToItsControllerAndSeed(testCase)
            item = testCase.shorten("combined_18", 3, [301 302]);
            comparison = runComparison(item, testCase.Settings, ShowsProgress=false);
            trials = comparison.trials;
            testCase.verifyEqual(height(trials), 8);
            testCase.verifyEqual(trials.Status, repmat("completed", 8, 1));
            for row = [1 4 6 7]
                % Simulated once more without the framework.
                scenario = item.scenario;
                scenario.turbulence.seed = trials.Seed(row);
                scenario.sensor.noise.seed = trials.Seed(row);
                configurations = testCase.Settings.configurations;
                configuration = configurations([configurations.name] == trials.Configuration(row));
                results = simulateExperiment(createExperiment(scenario, trials.Controller(row), ...
                    ControllerConfig=configuration.config));
                metrics = calculatePerformanceMetrics(results, getTurbineParameters(), ...
                    getPitchActuatorParameters());
                testCase.verifyEqual(trials.SpeedRmse(row), metrics.speedRmse);
                testCase.verifyEqual(trials.PitchTravelRate(row), metrics.pitchTravelRate);
            end
            testCase.verifyEqual(comparison.runs.pid_tuned.controllerName, "pid");
            testCase.verifyTrue(all(isnan(trials.Overshoot))); % turbulence never ends
        end

        function comparisonIsRepeatable(testCase)
            item = testCase.shorten("noise_filtered", 3, [301 302]);
            first = runComparison(item, testCase.Settings, ShowsProgress=false);
            second = runComparison(item, testCase.Settings, ShowsProgress=false);
            testCase.verifyEqual(removevars(second.trials, "RunTime"), ...
                removevars(first.trials, "RunTime"));
            testCase.verifyEqual(second.runs, first.runs);
        end

        function lostRotorIsRecordedAndNotHidden(testCase)
            % At 5 m/s, the rotor turns much faster than the turbine model allows. No
            % controller can prevent this, so the simulation must stop at once.
            item = testCase.findCase("drop_25_13");
            item.scenario.windSpeeds = [25 5];
            settings = testCase.Settings;
            settings.configurations = settings.configurations(1:2);
            comparison = runComparison(item, settings, ShowsProgress=false);
            testCase.verifyEqual(comparison.trials.Status, ["stopped"; "stopped"]);
            testCase.verifyTrue(all(startsWith(comparison.trials.Reason, ...
                "After 10.0 s: the rotor turns too fast")));
            testCase.verifyTrue(all(isnan(comparison.trials{:, settings.measures.Name.'}), "all"));
            testCase.verifyFalse(comparison.runs.pid_original.isComplete);
        end

        function simulationErrorsAreRecorded(testCase)
            item = testCase.shorten("steady_18", 2, []);
            settings = testCase.Settings;
            settings.configurations = settings.configurations(2);
            item.scenario.initialSpeedRatio = 5; % outside the table of the turbine
            comparison = runComparison(item, settings, ShowsProgress=false);
            testCase.verifyEqual(comparison.trials.Status, "failed");
            testCase.verifySubstring(comparison.trials.Reason, "cannot start");
        end

        function storedComparisonIsCompleteAndNeverReplaced(testCase)
            folder = string(testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            item = testCase.shorten("steady_18", 2, []);
            configurations = testCase.Settings.configurations;
            comparison = runComparison(item, testCase.Settings, ShowsProgress=false);
            firstPath = saveComparison(comparison, Folder=folder);
            secondPath = saveComparison(comparison, Folder=folder);
            testCase.verifyNotEqual(firstPath, secondPath);
            testCase.verifyTrue(all(isfile([firstPath, secondPath])));
            testCase.verifyEqual(loadComparison(item, configurations, Folder=folder), comparison);

            changed = item;
            changed.scenario.duration = 3;
            testCase.verifyError(@() loadComparison(changed, configurations, Folder=folder), ...
                "fuzzyPitch:loadComparison:outdated");
            configurations(2).config.gains.proportional = 1;
            testCase.verifyError(@() loadComparison(item, configurations, Folder=folder), ...
                "fuzzyPitch:loadComparison:outdated");
            changed.name = "steady_1";
            testCase.verifyError(@() loadComparison(changed, configurations, Folder=folder), ...
                "fuzzyPitch:loadComparison:notFound");
        end

        function unknownCaseIsRejected(testCase)
            testCase.verifyError(@() runComparisonCases(["steady_18", "no_such_case"]), ...
                "fuzzyPitch:runComparisonCases:unknownCase");
        end

        function controllerTimeIsPositive(testCase)
            experiment = createExperiment("wind_step", "pid", Duration=2);
            times = measureControllerTime(experiment, simulateExperiment(experiment), 3);
            testCase.verifySize(times, [3 1]);
            testCase.verifyGreaterThan(times, 0);
        end

        % --- Evaluation ---
        function pairsAreMatchedBySeed(testCase)
            % The second controller is always better by 0.5, in another order of seeds.
            trials = testCase.inventTrials(1:10, 1:10, (1:10) - 0.5);
            trials = trials([1:10, 20:-1:11], :);
            differences = testCase.compare(trials);
            row = differences(differences.Measure == "SpeedRmse", :);
            testCase.verifyEqual(row.Pairs, 10);
            testCase.verifyEqual(row.MeanDifference, -0.5, AbsTol=1e-12);
            testCase.verifyEqual(row.StandardDeviation, 0, AbsTol=1e-12);
            testCase.verifyEqual(row.SecondIsLower, 10);
            testCase.verifyEqual(row.PValue, 2 / 2 ^ 10);
            testCase.verifyEqual(row.Finding, "relevant");
            testCase.verifyEqual(row.Better, "pid_original");
        end

        function tinyDifferencesAreNoAdvantage(testCase)
            % Significant, because all seeds agree, and far too small to matter.
            trials = testCase.inventTrials(1:12, 1:12, (1:12) + 0.001);
            row = testCase.compare(trials);
            row = row(row.Measure == "SpeedRmse", :);
            testCase.verifyLessThan(row.AdjustedPValue, 0.05);
            testCase.verifyEqual([row.Finding, row.Better], ["small", ""]);
        end

        function chanceIsNoAdvantage(testCase)
            change = 3 * repmat([1 -1], 1, 5) .* (1:10);
            row = testCase.compare(testCase.inventTrials(1:10, 50 + zeros(1, 10), 50 + change));
            row = row(row.Measure == "SpeedRmse", :);
            testCase.verifyEqual([row.Finding, row.Better], ["not shown", ""]);
            change = 1e-3 * change;
            row = testCase.compare(testCase.inventTrials(1:10, 50 + zeros(1, 10), 50 + change));
            row = row(row.Measure == "SpeedRmse", :);
            testCase.verifyEqual([row.Finding, row.Better], ["equal", ""]);
        end

        function caseWithoutRandomnessNeedsNoTest(testCase)
            row = testCase.compare(testCase.inventTrials(NaN, 2, 1));
            row = row(row.Measure == "SpeedRmse", :);
            testCase.verifyEqual(row.PValue, NaN);
            testCase.verifyEqual([row.Finding, row.Better], ["relevant", "pid_original"]);
            row = testCase.compare(testCase.inventTrials(NaN, 1, 1.05));
            testCase.verifyEqual(row.Finding(1), "small");
        end

        function lostRotorCountsAgainstItsController(testCase)
            trials = testCase.inventTrials(NaN, NaN, 2);
            trials.Status(1) = "stopped";
            row = testCase.compare(trials);
            testCase.verifyEqual(row.Finding, repmat("stopped", height(row), 1));
            testCase.verifyEqual(row.Better, repmat("pid_original", height(row), 1));
            testCase.verifyEqual(row.Incomplete, ones(height(row), 1));
            % In a random case, the missing seed is counted and not silently dropped.
            trials = testCase.inventTrials(1:10, 1:10, 2:11);
            trials.Status(3) = "stopped";
            row = testCase.compare(trials);
            testCase.verifyEqual([row.Pairs(1), row.Incomplete(1)], [9 1]);
        end

        function missingSeedIsRejected(testCase)
            trials = testCase.inventTrials(1:5, 1:5, 1:5);
            testCase.verifyError(@() testCase.compare(trials(1:9, :)), ...
                "fuzzyPitch:comparePairedTrials:unmatchedSeeds");
            trials.Seed(2) = 1;
            trials.Seed(7) = 1;
            testCase.verifyError(@() testCase.compare(trials), ...
                "fuzzyPitch:comparePairedTrials:unmatchedSeeds");
        end

        function summaryShowsWhatIsMissing(testCase)
            trials = testCase.inventTrials(1:4, [1 2 3 6], [5 5 5 5]);
            trials.Status(4) = "stopped";
            trials.Overshoot(:) = NaN;
            summary = summarizeTrials(trials, ["SpeedRmse", "Overshoot"]);
            row = summary(summary.Configuration == "fuzzy_original" & summary.Measure == "SpeedRmse", :);
            testCase.verifyEqual([row.Trials, row.Completed, row.Values], [4 3 3]);
            testCase.verifyEqual([row.Mean, row.Median, row.Minimum, row.Maximum], [2 2 1 3]);
            row = summary(summary.Configuration == "pid_original" & summary.Measure == "Overshoot", :);
            testCase.verifyEqual(row.Values, 0);
            testCase.verifyEqual(row.Mean, NaN);
        end

        % --- Tables and figures ---
        function tablesAndFiguresCoverEveryCase(testCase)
            settings = testCase.Settings;
            names = ["steady_18", "drop_16_14", "turbulence_20", ...
                "bias_minus_2", "bias_minus_1", "bias_plus_1", "bias_plus_2"];
            settings.cases = settings.cases(ismember([settings.cases.name], names));
            trials = table();
            for index = 1:numel(settings.cases)
                item = settings.cases(index);
                item.scenario.duration = max(3, item.startTime + 2);
                if ~isempty(item.seeds)
                    item.seeds = [301 302 303];
                end
                settings.cases(index) = item;
                comparison = runComparison(item, settings, ShowsProgress=false);
                trials = [trials; comparison.trials]; %#ok<AGROW>
                if item.name == "turbulence_20"
                    runs = comparison.runs;
                    randomCase = item;
                end
            end

            tables = createPerformanceTables(trials, settings);
            for name = ["overall", "speed", "transient", "power", "pitch"]
                testCase.verifyEqual(height(tables.(name)), 7 * 4, name);
                units = string(tables.(name).Properties.VariableUnits);
                testCase.verifyTrue(all(units(6:end) ~= ""), name);
            end
            testCase.verifyEqual(height(tables.differences), 4 * 7 * 6);
            testCase.verifyEqual(unique(tables.statistics.Case), "turbulence_20");
            expected = mean(trials.SpeedRmse(trials.Case == "turbulence_20" & ...
                trials.Configuration == "pid_tuned"));
            actual = tables.speed.SpeedRmse(tables.speed.Case == "turbulence_20" & ...
                tables.speed.Configuration == "pid_tuned");
            testCase.verifyEqual(actual, expected, AbsTol=1e-12);

            configurations = settings.configurations(1:2);
            testCase.verifyDrawing(@() plotControllerResponses(runs, configurations, "Test"), 6);
            testCase.verifyDrawing(@() plotControllerResponses(runs, configurations, "Test", ...
                TimeRange=[1 2]), 6);
            testCase.verifyDrawing(@() plotMeasureAcrossCases(trials, "SettlingTime", settings), 2);
            testCase.verifyDrawing(@() plotTrialDistributions(trials, randomCase, ...
                ["SpeedRmse", "MeanSpeedError"], settings, "Test"), 2);
            testCase.verifyDrawing(@() plotBiasSensitivity(trials, settings), 3);
            testCase.verifyDrawing(@() plotComparisonOverview(tables.differences, ...
                settings.pairs(1), settings), 1);
        end
    end

    methods
        function item = findCase(testCase, name)
            item = testCase.Settings.cases([testCase.Settings.cases.name] == name);
        end

        function item = shorten(testCase, name, duration, seeds)
            %SHORTEN A case with less simulated time and other seeds.
            item = testCase.findCase(name);
            item.scenario.duration = duration;
            item.seeds = seeds;
        end

        function differences = compare(testCase, trials)
            differences = comparePairedTrials(trials, testCase.Settings.pairs(1), ...
                testCase.Settings.statistics);
        end

        function trials = inventTrials(testCase, seeds, first, second)
            %INVENTTRIALS Table in the format of runComparison with chosen results.
            names = testCase.Settings.measures.Name.';
            count = numel(seeds);
            labels = table(repmat("made_up", 2 * count, 1), repmat("made_up", 2 * count, 1), ...
                [seeds(:); seeds(:)], ...
                [repmat("fuzzy_original", count, 1); repmat("pid_original", count, 1)], ...
                repmat("completed", 2 * count, 1), 'VariableNames', ...
                ["Experiment", "Case", "Seed", "Configuration", "Status"]);
            values = repmat([first(:); second(:)], 1, numel(names));
            trials = [labels, array2table(values, "VariableNames", names)];
        end

        function verifyDrawing(testCase, draw, panelCount)
            %VERIFYDRAWING The figure can be drawn and has the expected panels.
            defaultVisibility = get(groot, "defaultFigureVisible");
            set(groot, "defaultFigureVisible", "off");
            restore = onCleanup(@() set(groot, "defaultFigureVisible", defaultVisibility));
            figureHandle = draw();
            closeFigure = onCleanup(@() close(figureHandle));
            testCase.verifyNumElements(findobj(figureHandle, "Type", "axes"), panelCount);
        end
    end
end
