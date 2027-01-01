classdef SimulinkAgreementTest < matlab.unittest.TestCase
    %SIMULINKAGREEMENTTEST Check that Simulink and MATLAB give the same motion.
    %   The Simulink model uses standard blocks and another solver, so it is an
    %   independent check of the MATLAB engine. The class needs Simulink and
    %   Fuzzy Logic Toolbox, and is skipped without them.

    properties (TestParameter)
        % The first one starts away from the reference, and the second one
        % contains a sudden change. The third one combines jumps and ramps.
        scenario = {"steady_state", "wind_step", "multiple_wind_changes"}
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "models", "src/actuator", "src/controllers", "src/fis", ...
                "src/simulation", "src/turbine", "src/utilities"])));
            testCase.assumeNotEmpty(which("simulink"), "Simulink is not installed.");
            testCase.assumeNotEmpty(which("mamfis"), "Fuzzy Logic Toolbox is not installed.");
            % Simulink writes cache files to the current folder.
            testCase.applyFixture(matlab.unittest.fixtures.WorkingFolderFixture);
        end
    end

    methods (Test)
        function bothVersionsAgree(testCase, scenario)
            settings = simulationConfig().scenarios([simulationConfig().scenarios.name] == scenario);
            modelName = buildClosedLoopModel(settings);
            testCase.addTeardown(@() close_system(modelName, 0));
            output = sim(modelName);
            results = simulateScenario(settings, createFuzzyController());

            % The tolerances are about ten times the differences measured by
            % runSimulinkComparison, and far below any effect of interest.
            testCase.verifyEqual(output.tout, results.time, AbsTol=1e-9);
            testCase.verifyEqual(output.yout(:, 1), results.rotorSpeed, AbsTol=1e-5);       % rad/s
            testCase.verifyEqual(output.yout(:, 2), results.pitchRateCommandDeg, AbsTol=2e-3);
            testCase.verifyEqual(rad2deg(output.yout(:, 3)), results.pitchAngleDeg, AbsTol=3e-4);
        end

        function disturbancesAreRejected(testCase)
            % Ignoring them would give a wrong result without any warning.
            for name = ["turbulent_wind", "sensor_noise", "positive_bias", "sensor_filter"]
                testCase.verifyError(@() buildClosedLoopModel(findScenario(name)), ...
                    "fuzzyPitch:buildClosedLoopModel:unsupportedDisturbance", name);
            end
        end
    end
end
