classdef ParameterSearchTest < matlab.unittest.TestCase
    %PARAMETERSEARCHTEST Check candidates, their rating, the search and its storage.
    %   The searches here use one short simulation and few candidates. They test the
    %   procedure and do not look for good parameters.

    properties
        Settings      % as in the project
        QuickSettings % the same with one short tuning case
    end

    properties (TestParameter)
        searchName = {"pid", "fuzzyScaling", "fuzzyShape"}
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/fis", ...
                "src/optimisation", "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Settings = optimisationConfig();
            testCase.QuickSettings = testCase.Settings;
            item = testCase.Settings.tuningCases(1);
            item.scenario.duration = 3;
            testCase.QuickSettings.tuningCases = item;
        end
    end

    methods (Test)
        function originalParametersLieWithinTheBounds(testCase, searchName)
            search = testCase.Settings.searches.(searchName);
            original = getOriginal(search.controllerType);
            values = readParameters(original, search.parameters);
            testCase.verifyGreaterThan(values, [search.parameters.lower] - 1e-12);
            testCase.verifyLessThan(values, [search.parameters.upper] + 1e-12);
            % Writing the same values back must change nothing.
            testCase.verifyEqual(applyParameters(original, search.parameters, values), original);
        end

        function actuatorLimitsAreNoParameters(testCase, searchName)
            paths = [testCase.Settings.searches.(searchName).parameters.path];
            testCase.verifyEmpty(intersect(paths, ["outputLimitDeg", "sampleTime", "rules.commands"]));
        end

        function parametersReachTheConfiguration(testCase)
            search = testCase.Settings.searches.pid;
            config = applyParameters(pidConfig(), search.parameters, [20 1 30 0.2]);
            testCase.verifyEqual(config.gains, ...
                struct("proportional", 20, "integral", 1, "derivative", 30));
            testCase.verifyEqual(config.derivativeFilterTime, 0.2);
            testCase.verifyEqual(config.outputLimitDeg, pidConfig().outputLimitDeg);
        end

        function valuesOutsideTheBoundsAreRejected(testCase)
            parameters = testCase.Settings.searches.pid.parameters;
            testCase.verifyError(@() applyParameters(pidConfig(), parameters, [1000 1 30 0.2]), ...
                "fuzzyPitch:applyParameters:outOfBounds");
            testCase.verifyError(@() applyParameters(pidConfig(), parameters, [20 1]), ...
                "fuzzyPitch:applyParameters:wrongNumber");
        end

        function unitRangeIsReversible(testCase, searchName)
            parameters = testCase.Settings.searches.(searchName).parameters;
            unitValues = sampleCandidates(numel(parameters), 50, 3);
            values = convertFromUnitRange(parameters, unitValues);
            testCase.verifyEqual(convertToUnitRange(parameters, values), unitValues, AbsTol=1e-12);
            lowest = convertFromUnitRange(parameters, zeros(1, numel(parameters)));
            highest = convertFromUnitRange(parameters, ones(1, numel(parameters)));
            testCase.verifyEqual(lowest, [parameters.lower], RelTol=1e-12);
            testCase.verifyEqual(highest, [parameters.upper], RelTol=1e-12);
        end

        function logarithmicMiddleIsTheGeometricMean(testCase)
            parameter = struct("lower", 1, "upper", 100, "isLogarithmic", true);
            testCase.verifyEqual(convertFromUnitRange(parameter, 0.5), 10, RelTol=1e-12);
            parameter.isLogarithmic = false;
            testCase.verifyEqual(convertFromUnitRange(parameter, 0.5), 50.5, RelTol=1e-12);
        end

        function samplesCoverEveryPartOnce(testCase)
            unitValues = sampleCandidates(4, 25, 1);
            testCase.verifySize(unitValues, [25 4]);
            testCase.verifyEqual(sort(ceil(unitValues * 25)), repmat((1:25).', 1, 4));
        end

        function seedSelectsTheSamples(testCase)
            stateBefore = rng;
            first = sampleCandidates(3, 20, 1);
            testCase.verifyEqual(sampleCandidates(3, 20, 1), first);
            testCase.verifyNotEqual(sampleCandidates(3, 20, 2), first);
            testCase.verifyEqual(rng, stateBefore); % the global generator is untouched
        end

        function swingingLoopIsRejectedWithoutSimulation(testCase)
            config = pidConfig();
            config.gains.derivative = 0;
            evaluation = evaluateCandidate("pid", config, ...
                testCase.QuickSettings.tuningCases, testCase.QuickSettings);
            testCase.verifyEqual(evaluation.status, "rejected");
            testCase.verifySubstring(evaluation.reason, "damping");
            testCase.verifyEqual(evaluation.score, Inf);
            testCase.verifyEmpty(evaluation.results);
        end

        function invalidConfigurationIsRejected(testCase)
            config = pidConfig();
            config.gains.proportional = -1;
            [isAccepted, reason] = checkCandidate("pid", config, testCase.Settings.limits);
            testCase.verifyFalse(isAccepted);
            testCase.verifySubstring(reason, "proportional");
        end

        function stoppedSimulationCountsAsFailed(testCase)
            % A drop from 25 to 12 m/s stops the rotor with the fuzzy controller.
            settings = testCase.QuickSettings;
            settings.tuningCases.scenario.windType = "step";
            settings.tuningCases.scenario.windSpeeds = [25 12];
            settings.tuningCases.scenario.startTime = 1;
            settings.tuningCases.scenario.duration = 60;
            evaluation = testCase.verifyWarningFree(@() evaluateCandidate("fuzzy", fuzzyConfig(), ...
                settings.tuningCases, settings));
            testCase.verifyEqual(evaluation.status, "failed");
            testCase.verifySubstring(evaluation.reason, "constant_wind");
            testCase.verifyEqual(evaluation.score, Inf);
        end

        function ratingUsesTheExistingSimulation(testCase)
            item = testCase.QuickSettings.tuningCases;
            evaluation = evaluateCandidate("pid", pidConfig(), item, testCase.QuickSettings);
            results = simulateExperiment(createExperiment(item.scenario, "pid"));
            metrics = calculatePerformanceMetrics(results, getTurbineParameters(), ...
                getPitchActuatorParameters());
            testCase.verifyEqual(evaluation.status, "valid");
            testCase.verifyEqual(evaluation.results.SpeedRmse, metrics.speedRmse);
            testCase.verifyEqual(evaluation.results.PitchTravel, metrics.pitchTravel);
            testCase.verifyEqual(evaluation.score, ...
                calculateObjective(metrics, testCase.Settings.objective));
        end

        function groupsCountTheSame(testCase)
            results = table(["a"; "b"; "b"; "b"], [1; 2; 3; 4], 'VariableNames', ["Group", "Score"]);
            testCase.verifyEqual(combineCaseScores(results), (1 + 3) / 2);
        end

        function bestCandidateIsTheLowestValidScore(testCase)
            history = table([3; 1; 2; 2; Inf], ["valid"; "failed"; "valid"; "valid"; "rejected"], ...
                'VariableNames', ["Score", "Status"]);
            testCase.verifyEqual(selectBestCandidate(history), 3);
            history.Status(:) = "failed";
            testCase.verifyError(@() selectBestCandidate(history), ...
                "fuzzyPitch:selectBestCandidate:noValidCandidate");
        end

        function searchIsRepeatableAndNeverWorseThanTheOriginal(testCase)
            search = testCase.quickSearch("pid");
            first = searchParameters("quick", search, testCase.QuickSettings, ShowsProgress=false);
            second = searchParameters("quick", search, testCase.QuickSettings, ShowsProgress=false);

            columns = setdiff(string(first.history.Properties.VariableNames), "Duration");
            testCase.verifyEqual(second.history(:, columns), first.history(:, columns));
            testCase.verifyEqual(second.best, first.best);
            testCase.verifyLessThanOrEqual(first.best.score, first.history.Score(1));

            % The first row is the original, and every value stays in its range.
            testCase.verifyEqual(first.history.Phase(1), "baseline");
            testCase.verifyEqual(first.history.Kp(1), pidConfig().gains.proportional);
            testCase.verifyEqual(unique(first.history.Phase, "stable"), ...
                ["baseline"; "sampling"; "refinement"]);
            values = first.history{:, [search.parameters.name]};
            testCase.verifyTrue(all(values >= [search.parameters.lower] & ...
                values <= [search.parameters.upper], "all"));
            testCase.verifyEqual(readParameters(first.best.config, search.parameters), ...
                first.best.values, RelTol=1e-12);
        end

        function searchLeavesTheOriginalConfigurationsAlone(testCase)
            pidBefore = pidConfig();
            fuzzyBefore = fuzzyConfig();
            search = testCase.quickSearch("fuzzyScaling");
            study = searchParameters("quick", search, testCase.QuickSettings, ShowsProgress=false);
            testCase.verifyEqual(pidConfig(), pidBefore);
            testCase.verifyEqual(fuzzyConfig(), fuzzyBefore);
            testCase.verifyEqual(study.baseConfig, fuzzyBefore);
            % Only the scaling may differ from the original.
            best = study.best.config;
            best.scaling = fuzzyBefore.scaling;
            testCase.verifyEqual(best, fuzzyBefore);
        end

        function secondStepKeepsTheResultOfTheFirst(testCase)
            base = fuzzyConfig();
            base.scaling.pitchRateScaleDeg = 5;
            study = searchParameters("quick", testCase.quickSearch("fuzzyShape"), ...
                testCase.QuickSettings, BaseConfig=base, ShowsProgress=false);
            testCase.verifyEqual(study.best.config.scaling, base.scaling);
            testCase.verifyEqual(study.best.config.rules, base.rules);
        end

        function unusableOriginalStopsTheSearch(testCase)
            base = pidConfig();
            base.gains.derivative = 5;
            testCase.verifyError(@() searchParameters("quick", testCase.quickSearch("pid"), ...
                testCase.QuickSettings, BaseConfig=base, ShowsProgress=false), ...
                "fuzzyPitch:searchParameters:unusableBaseline");
        end

        function storedStudyIsCompleteAndNeverReplaced(testCase)
            folder = string(testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture).Folder);
            study = searchParameters("quick", testCase.quickSearch("pid"), ...
                testCase.QuickSettings, ShowsProgress=false);
            first = saveStudy(study, Folder=folder);
            second = saveStudy(study, Folder=folder);
            testCase.verifyNotEqual(first.data, second.data);
            testCase.verifyEqual(loadStudy("quick", Folder=folder), study);
            testCase.verifyEqual(height(readtable(first.history)), height(study.history));
            testCase.verifyError(@() loadStudy("missing", Folder=folder), ...
                "fuzzyPitch:loadStudy:notFound");
            % The stored case, with its seed, and the configuration repeat the score.
            evaluation = evaluateCandidate("pid", study.best.config, ...
                study.settings.tuningCases, study.settings);
            testCase.verifyEqual(evaluation.score, study.best.score);
        end

        function otherWeightsNeedNoSimulation(testCase)
            study = searchParameters("quick", testCase.quickSearch("pid"), ...
                testCase.QuickSettings, ShowsProgress=false);
            objective = testCase.Settings.objective;
            testCase.verifyEqual(rescoreCandidates(study, objective), study.history.Score, ...
                AbsTol=1e-12);

            for name = string(fieldnames(objective.weights)).'
                objective.weights.(name) = double(name == "speed");
            end
            scores = rescoreCandidates(study, objective);
            testCase.verifyEqual(scores(1), study.results{1}.SpeedRmse, AbsTol=1e-12);
            objective.tolerance = 2;
            testCase.verifyError(@() rescoreCandidates(study, objective), ...
                "fuzzyPitch:rescoreCandidates:otherTolerance");
        end

        function tuningAndValidationShareNothing(testCase)
            tuning = testCase.Settings.tuningCases;
            validation = testCase.Settings.validationCases;
            testCase.verifyEmpty(intersect([tuning.name], [validation.name]));
            testCase.verifyNumElements(unique([tuning.name]), numel(tuning));
            testCase.verifyNumElements(unique([validation.name]), numel(validation));
            testCase.verifyEmpty(intersect(findSeeds(tuning), findSeeds(validation)));
            % Two seeds for each random group of the tuning.
            testCase.verifyNumElements(findSeeds(tuning), 2);
            for item = validation
                isSame = arrayfun(@(other) isequal(describeWind(item), describeWind(other)), tuning);
                testCase.verifyFalse(any(isSame), item.name);
            end
        end
    end

    methods
        function search = quickSearch(testCase, name)
            search = testCase.Settings.searches.(name);
            search.sampleCount = 4;
            search.refinementCount = 4;
        end
    end
end

function config = getOriginal(controllerType)
%GETORIGINAL Configuration of the project for one type of controller.
if controllerType == "pid"
    config = pidConfig();
else
    config = fuzzyConfig();
end
end

function seeds = findSeeds(cases)
%FINDSEEDS Seeds of all cases that use random numbers.
seeds = [];
for item = cases
    if item.scenario.turbulence.isEnabled || item.scenario.sensor.noise.isEnabled
        seeds(end + 1) = item.scenario.sensor.noise.seed; %#ok<AGROW>
    end
end
seeds = unique(seeds);
end

function wind = describeWind(item)
%DESCRIBEWIND What the turbine and the sensor experience in one case.
wind = {item.scenario.windType, item.scenario.windSpeeds, item.scenario.turbulence, ...
    item.scenario.sensor};
end
