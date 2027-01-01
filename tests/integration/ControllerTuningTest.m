classdef ControllerTuningTest < matlab.unittest.TestCase
    %CONTROLLERTUNINGTEST Check the tuned configurations and the figures of the tuning.
    %   The tuned values come from a stored search. These tests make sure that they
    %   still belong to the original configuration from which the search started.

    properties
        Settings
    end

    properties (TestParameter)
        controllerType = {"pid", "fuzzy"}
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/fis", ...
                "src/optimisation", "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Settings = optimisationConfig();
        end
    end

    methods (Test)
        function tunedValuesBelongToTheCurrentOriginal(testCase, controllerType)
            % Fails when somebody changes the original without a new search.
            [original, tuned, record] = loadConfigurations(controllerType);
            parameters = testCase.findParameters(controllerType);
            testCase.verifyEqual([record.parameters.name], [parameters.name]);
            testCase.verifyEqual([record.parameters.original], ...
                readParameters(original, parameters), RelTol=1e-12);
            testCase.verifyEqual([record.parameters.tuned], ...
                readParameters(tuned, parameters), RelTol=1e-12);
        end

        function onlySearchedParametersDiffer(testCase, controllerType)
            [original, tuned] = loadConfigurations(controllerType);
            parameters = testCase.findParameters(controllerType);
            restored = applyParameters(tuned, parameters, readParameters(original, parameters));
            if controllerType == "pid"
                restored.gainStatus = original.gainStatus;
            end
            testCase.verifyEqual(restored, original);
        end

        function tunedConfigurationMeetsAllConditions(testCase, controllerType)
            [~, tuned] = loadConfigurations(controllerType);
            [isAccepted, reason] = checkCandidate(controllerType, tuned, testCase.Settings.limits);
            testCase.verifyTrue(isAccepted, reason);
        end

        function originalStaysTheDefault(testCase, controllerType)
            [original, tuned] = loadConfigurations(controllerType);
            testCase.verifyNotEqual(tuned, original);
            experiment = createExperiment("wind_step", controllerType);
            testCase.verifyEqual(experiment.controllerConfig, original);
            experiment = createExperiment("wind_step", controllerType, ControllerConfig=tuned);
            testCase.verifyEqual(experiment.controllerConfig, tuned);
        end

        function recordedScoresCanBeRepeated(testCase, controllerType)
            % One unseen case is enough to notice a change in model or measures.
            [original, tuned, record] = loadConfigurations(controllerType);
            cases = testCase.Settings.validationCases;
            item = cases([cases.name] == record.check.case);
            comparison = compareConfigurations(controllerType, ...
                struct("original", original, "tuned", tuned), item, testCase.Settings);
            testCase.verifyEqual(comparison.Score.', record.check.scores, AbsTol=5e-4);
        end

        function figuresCanBeDrawn(testCase)
            settings = testCase.Settings;
            item = settings.tuningCases(1);
            item.scenario.duration = 3;
            settings.tuningCases = item;
            search = settings.searches.pid;
            search.sampleCount = 4;
            search.refinementCount = 4;
            study = searchParameters("quick", search, settings, ShowsProgress=false);
            configs = struct("original", pidConfig(), "tuned", study.best.config);
            comparison = compareConfigurations("pid", configs, item, settings);
            run = simulateExperiment(createExperiment(item.scenario, "pid"));

            testCase.verifyDrawing(@() plotParameterSearch(study, "Test"), 5);
            testCase.verifyDrawing(@() plotTradeOff(study, "Test"), 1);
            testCase.verifyDrawing(@() plotConfigurationComparison(comparison, "Test"), 5);
            testCase.verifyDrawing(@() plotConfigurationResponses( ...
                struct("original", run, "tuned", run), "Test", [1 2]), 4);
            testCase.verifyDrawing(@() plotMembershipComparison(fuzzyConfig(), fuzzyConfig()), 3);
        end

        function unusableConfigurationStopsTheComparison(testCase)
            unusable = pidConfig();
            unusable.gains.derivative = 0;
            testCase.verifyError(@() compareConfigurations("pid", struct("unusable", unusable), ...
                testCase.Settings.tuningCases(1), testCase.Settings), ...
                "fuzzyPitch:compareConfigurations:unusableConfiguration");
        end
    end

    methods
        function parameters = findParameters(testCase, controllerType)
            searches = testCase.Settings.searches;
            if controllerType == "pid"
                parameters = searches.pid.parameters;
            else
                parameters = [searches.fuzzyScaling.parameters, searches.fuzzyShape.parameters];
            end
        end

        function verifyDrawing(testCase, draw, panelCount)
            %VERIFYDRAWING The figure has all panels, and every one names its axes.
            defaultVisibility = get(groot, "defaultFigureVisible");
            set(groot, "defaultFigureVisible", "off");
            restore = onCleanup(@() set(groot, "defaultFigureVisible", defaultVisibility));
            figureHandle = draw();
            closeFigure = onCleanup(@() close(figureHandle));
            panels = findobj(figureHandle, "Type", "axes");
            testCase.verifyNumElements(panels, panelCount);
            for panel = panels.'
                label = string(panel.XLabel.String);
                if isa(panel.Parent, "matlab.graphics.layout.TiledChartLayout")
                    label = label + string(panel.Parent.XLabel.String);
                end
                testCase.verifyNotEqual(label, "");
            end
        end
    end
end

function [original, tuned, record] = loadConfigurations(controllerType)
%LOADCONFIGURATIONS Both settings of one controller, and the origin of the tuned one.
if controllerType == "pid"
    original = pidConfig();
    [tuned, record] = tunedPidConfig();
else
    original = fuzzyConfig();
    [tuned, record] = tunedFuzzyConfig();
end
end
