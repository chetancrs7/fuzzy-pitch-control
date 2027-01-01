classdef DisturbedSimulationTest < matlab.unittest.TestCase
    %DISTURBEDSIMULATIONTEST Every disturbance with both controllers.
    %   The experiments of experimentConfig run here in a shorter form. The tests
    %   check who receives which signal. They do not compare the quality of the
    %   controllers. The fuzzy runs need Fuzzy Logic Toolbox.

    properties
        Runs = struct()
        Turbine
        Actuator
    end

    properties (TestParameter)
        scenario = {"baseline", "turbulent_wind", "sensor_noise", "positive_bias", ...
            "negative_bias", "sensor_filter", "combined_disturbances"}
        controllerType = {"fuzzy", "pid"}
    end

    methods (TestClassSetup)
        function simulateEverything(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/controllers", "src/evaluation", "src/fis", ...
                "src/simulation", "src/turbine", "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
            types = ["fuzzy", "pid"];
            if isempty(which("mamfis"))
                types = "pid";
            end
            for name = [experimentConfig().scenarios.name]
                for type = types
                    experiment = createExperiment(shorten(findScenario(name)), type);
                    testCase.Runs.(name).(type) = struct("experiment", experiment, ...
                        "results", simulateExperiment(experiment));
                end
            end
        end
    end

    methods (Test)
        function everyExperimentIsTested(testCase)
            property = findprop(testCase, "scenario");
            testCase.verifyEqual(string(fieldnames(testCase.Runs)), [property.DefaultValue{:}].');
        end

        function simulationIsCompleteAndPhysical(testCase, scenario, controllerType)
            % The checks include the limits of pitch angle and pitch rate.
            run = testCase.getRun(scenario, controllerType);
            testCase.verifyTrue(run.results.isComplete);
            checks = checkPhysicalConsistency(run.results, testCase.Turbine, testCase.Actuator);
            testCase.verifyTrue(all(checks.IsPassed), join(checks.Check(~checks.IsPassed), ", "));
            testCase.verifyLessThanOrEqual(max(abs(run.results.pitchRateDeg)), 8 + 1e-9);
        end

        function controllerSeesOnlyTheMeasurement(testCase, scenario, controllerType)
            results = testCase.getRun(scenario, controllerType).results;
            testCase.verifyEqual(results.controller.speedError, ...
                results.filteredRotorSpeed - results.referenceRotorSpeed, AbsTol=1e-14);
            testCase.verifyEqual(results.speedError, results.rotorSpeed - results.referenceRotorSpeed);
        end

        function measurementIsTheSumOfItsParts(testCase, scenario, controllerType)
            results = testCase.getRun(scenario, controllerType).results;
            testCase.verifyEqual(results.measuredRotorSpeed, ...
                results.rotorSpeed + results.sensorBias + results.sensorNoise, AbsTol=1e-14);
            testCase.verifyEqual(results.measurementError, ...
                results.filteredRotorSpeed - results.rotorSpeed);
            if ~results.isFilterActive(1)
                testCase.verifyEqual(results.filteredRotorSpeed, results.measuredRotorSpeed);
            end
            testCase.verifyEqual(results.windSpeed, results.meanWindSpeed + results.turbulence, AbsTol=1e-13);
        end

        function turbineUsesItsActualState(testCase, scenario, controllerType)
            % Repeat the recorded commands without controller and without sensor
            % errors. If noise, bias or filter touched the turbine directly, the
            % motion would be different.
            run = testCase.getRun(scenario, controllerType);
            results = run.results;
            wind = createExperimentWind(run.experiment.wind, testCase.Turbine.rotorRadius, ...
                run.experiment.duration);
            repeated = simulateClosedLoop(testCase.Turbine, testCase.Actuator, ...
                replayController(results.pitchRateCommandDeg), wind, run.experiment.duration, ...
                InitialRotorSpeed=results.rotorSpeed(1), InitialPitchAngle=results.pitchAngle(1));
            testCase.verifyEqual(repeated.rotorSpeed, results.rotorSpeed);
            testCase.verifyEqual(repeated.pitchAngle, results.pitchAngle);
            testCase.verifyEqual(repeated.electricalPower, results.electricalPower);
        end

        function recordedDisturbancesMatchTheConfiguration(testCase, scenario, controllerType)
            run = testCase.getRun(scenario, controllerType);
            results = run.results;
            sensor = run.experiment.sensor;
            turbulence = run.experiment.wind.turbulence;

            testCase.verifyEqual(any(results.turbulence ~= 0), turbulence.isEnabled);
            testCase.verifyEqual(results.turbulenceIntensity(1), turbulence.intensity * turbulence.isEnabled);
            testCase.verifyEqual(any(results.sensorNoise ~= 0), sensor.noise.isEnabled);
            testCase.verifyEqual(results.isFilterActive(1), sensor.filter.isEnabled);
            isPresent = results.time >= sensor.bias.startTime & results.time < sensor.bias.endTime;
            testCase.verifyEqual(results.sensorBias, sensor.bias.value * isPresent);
            if turbulence.isEnabled
                [time, expected] = generateTurbulence(turbulence, 18, testCase.Turbine.rotorRadius, ...
                    run.experiment.duration);
                testCase.verifyEqual(interp1(results.time, results.turbulence, time), expected, AbsTol=1e-12);
            end
        end

        function bothControllersGetTheSameDisturbances(testCase, scenario)
            fuzzy = testCase.getRun(scenario, "fuzzy").results;
            pid = testCase.getRun(scenario, "pid").results;
            for name = ["time", "windSpeed", "turbulence", "sensorNoise", "sensorBias", "isFilterActive"]
                testCase.verifyEqual(fuzzy.(name), pid.(name), name);
            end
        end

        function repeatedExperimentIsIdentical(testCase, controllerType)
            % The state of the global random generator must not matter.
            run = testCase.getRun("combined_disturbances", controllerType);
            stateBefore = rng;
            testCase.addTeardown(@() rng(stateBefore));
            rng(1234);
            stateDuring = rng;
            testCase.verifyEqual(simulateExperiment(run.experiment), run.results);
            testCase.verifyEqual(rng, stateDuring);
        end

        function everySeedChangesOnlyItsOwnSource(testCase)
            run = testCase.getRun("combined_disturbances", "pid");
            experiment = run.experiment;
            experiment.sensor.noise.seed = 2;
            otherNoise = simulateExperiment(experiment);
            testCase.verifyEqual(otherNoise.windSpeed, run.results.windSpeed);
            testCase.verifyGreaterThan(std(otherNoise.sensorNoise - run.results.sensorNoise), 0.02);

            experiment = run.experiment;
            experiment.wind.turbulence.seed = 2;
            otherWind = simulateExperiment(experiment);
            testCase.verifyEqual(otherWind.sensorNoise, run.results.sensorNoise);
            testCase.verifyGreaterThan(std(otherWind.windSpeed - run.results.windSpeed), 0.3);
        end

        function silentDisturbancesChangeNothing(testCase, controllerType)
            % Switched on, but with the size zero.
            silent = shorten(findScenario("sensor_noise"));
            silent.initialSpeedRatio = 1.05;
            silent.sensor.noise.standardDeviation = 0;
            expected = testCase.getRun("baseline", controllerType).results;
            results = simulateExperiment(createExperiment(silent, controllerType));
            testCase.verifyEqual(results.rotorSpeed, expected.rotorSpeed);
            testCase.verifyEqual(results.pitchAngle, expected.pitchAngle);
        end

        function windChangesTheMotion(testCase, controllerType)
            steady = testCase.getRun("baseline", controllerType).results;
            turbulent = testCase.getRun("turbulent_wind", controllerType).results;
            isLate = steady.time > 30;
            testCase.verifyLessThan(std(steady.pitchAngleDeg(isLate)), 0.02);
            testCase.verifyGreaterThan(std(turbulent.pitchAngleDeg(isLate)), 0.2);
        end

        function biasMovesTheRotorTheOtherWay(testCase, controllerType)
            % The controller brings the measured speed to the reference. The
            % actual speed is then wrong by the bias, with the opposite sign.
            for name = ["positive_bias", "negative_bias"]
                run = testCase.getRun(name, controllerType);
                results = run.results;
                bias = run.experiment.sensor.bias;
                before = find(results.time < bias.startTime, 1, "last");
                during = find(results.time < bias.endTime, 1, "last");
                testCase.verifyEqual(results.speedError(before), 0, AbsTol=1e-5);
                testCase.verifyEqual(results.speedError(during), -bias.value, AbsTol=0.02 * abs(bias.value));
                testCase.verifyEqual(results.controller.speedError(during), 0, AbsTol=0.02 * abs(bias.value));
            end
        end

        function filterReducesTheMeasurementError(testCase, controllerType)
            unfiltered = testCase.getRun("sensor_noise", controllerType).results;
            filtered = testCase.getRun("sensor_filter", controllerType).results;
            testCase.verifyEqual(filtered.sensorNoise, unfiltered.sensorNoise);
            isLate = filtered.time > 5;
            testCase.verifyLessThan(std(filtered.measurementError(isLate)), ...
                0.5 * std(unfiltered.measurementError(isLate)));
        end
    end

    methods (Access = private)
        function run = getRun(testCase, scenario, type)
            runs = testCase.Runs.(scenario);
            testCase.assumeTrue(isfield(runs, type), "Fuzzy Logic Toolbox is not installed.");
            run = runs.(type);
        end
    end
end

function scenario = shorten(scenario)
%SHORTEN The same experiment in 45 s, with the bias from 5 to 40 s.
scenario.duration = 45;
if isfinite(scenario.sensor.bias.endTime)
    scenario.sensor.bias.startTime = 5;
    scenario.sensor.bias.endTime = 40;
end
end

function controller = replayController(commands)
%REPLAYCONTROLLER Repeat recorded commands, whatever the rotor does.
controller.name = "replay";
controller.initialState = struct("step", 0, "outputDeg", 0);
controller.update = @update;

    function [state, command] = update(state, ~, ~, ~)
        state.step = state.step + 1;
        command = commands(state.step);
        state.outputDeg = command;
    end
end
