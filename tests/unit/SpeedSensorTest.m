classdef SpeedSensorTest < matlab.unittest.TestCase
    %SPEEDSENSORTEST Check noise, bias and filter of the rotor speed sensor.
    %   The sensor is used alone, without a turbine or a controller.

    properties (Constant)
        TimeStep = 0.0125   % s
        RotorSpeed = 1.27   % rad/s, close to rated speed
    end

    properties
        Ideal
    end

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/simulation", "src/utilities"])));
            testCase.Ideal = disturbanceConfig().sensor;
        end
    end

    methods (Test)
        function defaultSensorIsExact(testCase)
            time = testCase.times(5);
            speed = testCase.RotorSpeed + 0.1 * sin(time);
            signals = measure(createSpeedSensor(), speed, time);
            testCase.verifyEqual(signals.measuredRotorSpeed, speed);
            testCase.verifyEqual(signals.filteredRotorSpeed, speed);
            testCase.verifyEqual([signals.noise, signals.bias], zeros(numel(time), 2));
            testCase.verifyFalse(any(signals.isFilterActive));
        end

        % --- Noise ---
        function zeroStandardDeviationMeansNoNoise(testCase)
            signals = testCase.measureConstant(testCase.withNoise(0, 1), 5);
            testCase.verifyEqual(signals.measuredRotorSpeed, ...
                repmat(testCase.RotorSpeed, numel(signals.time), 1));
        end

        function noiseHasTheRequestedSpread(testCase)
            signals = testCase.measureConstant(testCase.withNoise(0.02, 1), 250);
            noise = signals.noise;
            count = numel(noise);
            testCase.verifyEqual(signals.measuredRotorSpeed, testCase.RotorSpeed + noise);
            testCase.verifyEqual(mean(noise), 0, AbsTol=4 * 0.02 / sqrt(count));
            testCase.verifyEqual(std(noise), 0.02, RelTol=4 / sqrt(2 * count));
            % Normal distribution: 68.3 % within one and 95.4 % within two standard deviations.
            testCase.verifyEqual(mean(abs(noise) < 0.02), 0.683, AbsTol=0.015);
            testCase.verifyEqual(mean(abs(noise) < 0.04), 0.954, AbsTol=0.01);
            % One error says nothing about the next.
            similarity = corrcoef(noise(1:end - 1), noise(2:end));
            testCase.verifyEqual(similarity(1, 2), 0, AbsTol=4 / sqrt(count));
        end

        function seedSelectsTheErrors(testCase)
            first = testCase.measureConstant(testCase.withNoise(0.02, 7), 5);
            testCase.verifyEqual(testCase.measureConstant(testCase.withNoise(0.02, 7), 5), first);
            other = testCase.measureConstant(testCase.withNoise(0.02, 8), 5);
            testCase.verifyGreaterThan(nnz(other.noise ~= first.noise), 0.99 * numel(first.noise));
        end

        function errorsDoNotDependOnTheRotor(testCase)
            % Otherwise, the two controllers would not get the same errors.
            sensor = createSpeedSensor(testCase.withNoise(0.02, 1), 5);
            time = testCase.times(5);
            first = measure(sensor, testCase.RotorSpeed + 0 * time, time);
            second = measure(sensor, 1 + 0.2 * cos(time), time);
            testCase.verifyEqual(second.noise, first.noise);
        end

        function longerRunStartsWithTheSameErrors(testCase)
            short = testCase.measureConstant(testCase.withNoise(0.02, 1), 5);
            long = testCase.measureConstant(testCase.withNoise(0.02, 1), 20);
            testCase.verifyEqual(long.noise(1:numel(short.noise)), short.noise);
        end

        function errorStaysForOneSampleTime(testCase)
            settings = testCase.withNoise(0.02, 1);
            settings.noise.sampleTime = 0.1;
            signals = testCase.measureConstant(settings, 10);
            blocks = reshape(signals.noise(1:800), 8, []);
            testCase.verifyEqual(blocks, repmat(blocks(1, :), 8, 1));
            testCase.verifyEqual(numel(unique(signals.noise)), 101);
        end

        % --- Bias ---
        function biasShiftsTheMeasurement(testCase)
            for value = [-0.0127 0 0.0127]
                signals = testCase.measureConstant(testCase.withBias(value, 0, Inf), 2);
                testCase.verifyEqual(signals.bias, repmat(value, numel(signals.time), 1));
                testCase.verifyEqual(signals.measuredRotorSpeed, testCase.RotorSpeed + signals.bias);
            end
        end

        function biasIsPresentOnlyWhenConfigured(testCase)
            signals = testCase.measureConstant(testCase.withBias(0.0127, 2, 4), 6);
            isPresent = signals.time >= 2 & signals.time < 4;
            testCase.verifyEqual(signals.bias, 0.0127 * isPresent);
            testCase.verifyEqual(nnz(isPresent), 160);
        end

        function noiseAndBiasAddUp(testCase)
            settings = testCase.withNoise(0.02, 1);
            settings.bias.value = 0.05;
            signals = testCase.measureConstant(settings, 5);
            testCase.verifyEqual(signals.measuredRotorSpeed, ...
                testCase.RotorSpeed + signals.bias + signals.noise);
            noiseOnly = testCase.measureConstant(testCase.withNoise(0.02, 1), 5);
            testCase.verifyEqual(signals.noise, noiseOnly.noise);
        end

        % --- Filter ---
        function filterFollowsItsFormula(testCase)
            settings = testCase.withNoise(0.02, 1);
            settings.filter = struct("isEnabled", true, "timeConstant", 0.5);
            signals = testCase.measureConstant(settings, 5);
            alpha = 1 - exp(-testCase.TimeStep / 0.5);
            expected = signals.measuredRotorSpeed;
            for k = 2:numel(expected)
                expected(k) = alpha * signals.measuredRotorSpeed(k) + (1 - alpha) * expected(k - 1);
            end
            testCase.verifyEqual(signals.filteredRotorSpeed, expected, AbsTol=1e-13);
            testCase.verifyTrue(all(signals.isFilterActive));
        end

        function filterStartsAtTheFirstMeasurement(testCase)
            signals = testCase.measureConstant(testCase.withFilter(0.5), 2);
            testCase.verifyEqual(signals.filteredRotorSpeed, signals.measuredRotorSpeed, AbsTol=1e-14);
        end

        function filterNeedsItsTimeConstantToRespond(testCase)
            % After one time constant, 63.2 % of a sudden change have arrived.
            time = testCase.times(3);
            speed = 1.2 + 0.1 * (time > 0);
            signals = measure(createSpeedSensor(testCase.withFilter(0.5), 3), speed, time);
            testCase.verifyEqual(signals.filteredRotorSpeed, 1.3 - 0.1 * exp(-time / 0.5), AbsTol=1e-12);
        end

        function filterDoesNotDependOnTheTimeStep(testCase)
            sensor = createSpeedSensor(testCase.withFilter(0.5), 3);
            outcomes = zeros(1, 3);
            for index = 1:3
                time = (0:0.1 / 2^index:3).';
                signals = measure(sensor, 1.2 + 0.1 * (time > 0), time);
                outcomes(index) = signals.filteredRotorSpeed(end);
            end
            testCase.verifyEqual(outcomes, repmat(outcomes(1), 1, 3), AbsTol=1e-12);
        end

        function filterDelaysAGrowingSpeed(testCase)
            % The delay approaches the time constant. Half a time step less remains,
            % because the newest measurement is already included.
            time = testCase.times(10);
            signals = measure(createSpeedSensor(testCase.withFilter(0.5), 10), 1 + 0.01 * time, time);
            delay = (1 + 0.01 * time(end) - signals.filteredRotorSpeed(end)) / 0.01;
            testCase.verifyEqual(delay, 0.5 - testCase.TimeStep / 2, AbsTol=1e-3);
        end

        function filterReducesTheNoiseAsExpected(testCase)
            % For independent errors, theory gives the factor sqrt(alpha / (2 - alpha)).
            settings = testCase.withNoise(0.02, 1);
            settings.filter = struct("isEnabled", true, "timeConstant", 0.2);
            signals = testCase.measureConstant(settings, 300);
            alpha = 1 - exp(-testCase.TimeStep / 0.2);
            testCase.verifyEqual(std(signals.filteredRotorSpeed(1000:end)), ...
                0.02 * sqrt(alpha / (2 - alpha)), RelTol=0.1);
        end

        % --- Rejected input ---
        function unusableSettingsAreRejected(testCase)
            changes = { ...
                "noise", "standardDeviation", -0.1
                "noise", "standardDeviation", NaN
                "noise", "sampleTime", 0
                "noise", "seed", 0.5
                "noise", "isEnabled", 1
                "bias", "value", Inf
                "bias", "value", [1 2]
                "bias", "startTime", -1
                "bias", "endTime", 0
                "bias", "endTime", NaN
                "filter", "timeConstant", 0
                "filter", "timeConstant", -1
                "filter", "timeConstant", NaN
                "filter", "isEnabled", "on"};
            for row = 1:size(changes, 1)
                settings = testCase.withNoise(0.02, 1);
                settings.filter.isEnabled = true;
                settings.(changes{row, 1}).(changes{row, 2}) = changes{row, 3};
                testCase.verifyError(@() createSpeedSensor(settings, 5), ...
                    "fuzzyPitch:validateSensorConfiguration:invalidValue", join([changes{row, 1:2}]));
            end
            testCase.verifyError(@() createSpeedSensor(rmfield(testCase.Ideal, "bias"), 5), ...
                "fuzzyPitch:validateSensorConfiguration:missingValue");
        end

        function impossibleMeasurementsStopTheRun(testCase)
            sensor = createSpeedSensor(testCase.withBias(-1, 0, Inf), 5);
            testCase.verifyError(@() sensor.update(sensor.initialState, 0.5, 0), ...
                "fuzzyPitch:updateSpeedSensor:negativeMeasurement");

            sensor = createSpeedSensor(testCase.withFilter(0.5), 5);
            state = sensor.update(sensor.initialState, 1.2, 1);
            testCase.verifyError(@() sensor.update(state, 1.2, 1), ...
                "fuzzyPitch:updateSpeedSensor:timeNotIncreasing");
        end
    end

    methods (Access = private)
        function time = times(testCase, duration)
            time = (0:round(duration / testCase.TimeStep)).' * testCase.TimeStep;
        end

        function signals = measureConstant(testCase, settings, duration)
            time = testCase.times(duration);
            signals = measure(createSpeedSensor(settings, duration), ...
                repmat(testCase.RotorSpeed, numel(time), 1), time);
        end

        function settings = withNoise(testCase, standardDeviation, seed)
            settings = testCase.Ideal;
            settings.noise.isEnabled = true;
            settings.noise.standardDeviation = standardDeviation;
            settings.noise.seed = seed;
        end

        function settings = withBias(testCase, value, startTime, endTime)
            settings = testCase.Ideal;
            settings.bias = struct("value", value, "startTime", startTime, "endTime", endTime);
        end

        function settings = withFilter(testCase, timeConstant)
            settings = testCase.Ideal;
            settings.filter = struct("isEnabled", true, "timeConstant", timeConstant);
        end
    end
end

function signals = measure(sensor, speed, time)
%MEASURE Use the sensor at every moment and collect its signals as columns.
state = sensor.initialState;
states = repmat(state, numel(time), 1);
for index = 1:numel(time)
    state = sensor.update(state, speed(index), time(index));
    states(index) = state;
end
for name = string(fieldnames(states)).'
    signals.(name) = vertcat(states.(name));
end
end
