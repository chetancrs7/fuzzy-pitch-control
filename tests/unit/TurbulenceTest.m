classdef TurbulenceTest < matlab.unittest.TestCase
    %TURBULENCETEST Check the turbulent wind against its specification.
    %   The expected values come from the formulas and not from an earlier run.

    properties
        Settings
        Radius = 63     % m
    end

    properties (TestParameter)
        meanWindSpeed = {12, 18, 24}
        intensity = {0.05, 0.10, 0.16}
    end

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/simulation", "src/utilities"])));
            testCase.Settings = disturbanceConfig().turbulence;
            testCase.Settings.isEnabled = true;
        end
    end

    methods (Test)
        function sameSeedGivesTheSameWind(testCase)
            [firstTime, first] = testCase.generate(testCase.Settings);
            rand(5); % must not matter
            [secondTime, second] = testCase.generate(testCase.Settings);
            testCase.verifyEqual(secondTime, firstTime);
            testCase.verifyEqual(second, first);
        end

        function everySeedGivesAnotherWind(testCase)
            signals = zeros(2000, 4);
            for seed = 1:4
                [~, turbulence] = testCase.generate(testCase.with("seed", seed));
                signals(:, seed) = turbulence(1:2000);
            end
            testCase.verifyEqual(size(unique(signals.', "rows"), 1), 4);
            testCase.verifyGreaterThan(min(vecnorm(signals(:, 2:end) - signals(:, 1))), 1);
        end

        function globalGeneratorIsNeitherReadNorChanged(testCase)
            stateBefore = rng;
            testCase.addTeardown(@() rng(stateBefore));
            [~, first] = testCase.generate(testCase.Settings);
            testCase.verifyEqual(rng, stateBefore);
            rng(99);
            [~, second] = testCase.generate(testCase.Settings);
            testCase.verifyEqual(second, first);
        end

        function signalCoversTheDuration(testCase)
            % 60.02 s is not a multiple of the sample time, and 0.3 is not exactly
            % six times 0.05 in binary numbers.
            for duration = [0.3 60 60.02 600]
                [time, turbulence] = generateTurbulence(testCase.Settings, 18, testCase.Radius, duration);
                testCase.verifySize(turbulence, size(time));
                testCase.verifyEqual(time(1), 0);
                testCase.verifyGreaterThanOrEqual(time(end), duration - 1e-9);
                testCase.verifyLessThan(time(end), duration + testCase.Settings.sampleTime);
                testCase.verifyEqual(diff(time), ...
                    repmat(testCase.Settings.sampleTime, numel(time) - 1, 1), AbsTol=1e-9);
                testCase.verifyTrue(all(isfinite(turbulence)) && isreal(turbulence));
            end
        end

        function meanAndSpreadAreExact(testCase, meanWindSpeed, intensity)
            settings = testCase.with("intensity", intensity);
            settings.isRotorAveraged = false;
            for seed = [3 4]
                settings.seed = seed;
                [~, turbulence] = generateTurbulence(settings, meanWindSpeed, testCase.Radius, 600);
                oneCycle = turbulence(1:end - 1);
                testCase.verifyEqual(mean(oneCycle), 0, AbsTol=1e-12);
                testCase.verifyEqual(std(oneCycle, 1), intensity * meanWindSpeed, RelTol=1e-10);
            end
        end

        function frequenciesFollowTheKaimalSpectrum(testCase)
            settings = testCase.with("isRotorAveraged", false);
            [time, turbulence] = testCase.generate(settings);
            count = numel(turbulence) - 1;
            waveNumbers = (1:count / 2 - 1).';
            transform = fft(turbulence(1:count)) / count;
            density = 2 * abs(transform(waveNumbers + 1)) .^ 2 * time(end);

            frequencies = waveNumbers / time(end);
            timeScale = settings.lengthScale / 18;
            kaimal = 4 * 1.8 ^ 2 * timeScale ./ (1 + 6 * frequencies * timeScale) .^ (5/3);
            % The limited number of waves is scaled to the full intensity, so the
            % shape is exact and the level slightly higher.
            ratio = density ./ kaimal;
            testCase.verifyEqual(ratio, repmat(ratio(1), size(ratio)), RelTol=1e-9);
            testCase.verifyEqual(ratio(1), 1, AbsTol=0.15);
        end

        function neighbouringValuesAreRelated(testCase)
            % Independent random values would have a similarity near zero.
            settings = testCase.with("isRotorAveraged", false);
            [~, turbulence] = testCase.generate(settings);
            similarity = corrcoef(turbulence(1:end - 20), turbulence(21:end)); % one second
            testCase.verifyGreaterThan(similarity(1, 2), 0.75);
            similarity = corrcoef(turbulence(1:end - 2), turbulence(2:end - 1));
            testCase.verifyGreaterThan(similarity(1, 2), 0.98);
        end

        function rotorAveragingRemovesSmallEddies(testCase)
            [~, averaged] = testCase.generate(testCase.Settings);
            [~, onePoint] = testCase.generate(testCase.with("isRotorAveraged", false));
            testCase.verifyEqual(mean(averaged(1:end - 1)), 0, AbsTol=1e-12);
            testCase.verifyLessThan(std(averaged), 0.75 * std(onePoint));
            testCase.verifyGreaterThan(std(averaged), 0.5 * std(onePoint));
            testCase.verifyLessThan(max(abs(diff(averaged))), 0.2 * max(abs(diff(onePoint))));
        end

        function averagingFactorMatchesRandomPointPairs(testCase)
            % The function integrates over the distances. Averaging over many
            % random pairs of points on the disc must give the same value.
            stream = RandStream("Threefry", Seed=5);
            points = testCase.Radius * sqrt(rand(stream, 2e5, 2)) .* exp(2i * pi * rand(stream, 2e5, 2));
            separation = abs(points(:, 1) - points(:, 2));
            for frequency = [0.003 0.03 0.1]
                coherence = exp(-12 * hypot(frequency * separation / 18, 0.12 * separation / 340.2));
                testCase.verifyEqual(calculateRotorAveraging(frequency, 18, testCase.Radius, ...
                    testCase.Settings), mean(coherence), AbsTol=3e-3);
            end
        end

        function averagingFactorBehavesAsExpected(testCase)
            frequencies = [0; logspace(-3, 1, 50).'];
            share = calculateRotorAveraging(frequencies, 18, testCase.Radius, testCase.Settings);
            testCase.verifySize(share, size(frequencies));
            testCase.verifyTrue(all(share > 0 & share < 1) && issorted(share, "descend"));
            tinyRotor = calculateRotorAveraging(frequencies(1:30), 18, 1e-3, testCase.Settings);
            testCase.verifyEqual(tinyRotor, ones(30, 1), AbsTol=1e-3);
        end

        function switchedOffTurbulenceChangesNothing(testCase)
            wind = createWindProfile("step", [14 16], StartTime=10);
            settings = testCase.with("isEnabled", false);
            testCase.verifyEqual(addTurbulence(wind, settings, testCase.Radius, 60), wind);
        end

        function plannedWindChangeIsKept(testCase)
            planned = createWindProfile("ramp", [14 20], StartTime=10, RampDuration=30);
            wind = addTurbulence(planned, testCase.Settings, testCase.Radius, 60);
            testCase.verifyEqual(wind.meanAt(wind.time), planned.valueAt(wind.time));
            testCase.verifyEqual(wind.values, wind.valueAt(wind.time));
            testCase.verifyTrue(all(ismember(planned.time, wind.time)) && issorted(wind.time, "strictascend"));
            testCase.verifyTrue(all(isfinite(wind.values) & wind.values > 0));

            % The fluctuations grow with the mean wind speed.
            averageSpeed = mean(planned.valueAt((0:0.05:60).'));
            [time, turbulence] = generateTurbulence(testCase.Settings, averageSpeed, testCase.Radius, 60);
            expected = planned.valueAt(time) .* (1 + turbulence / averageSpeed);
            testCase.verifyEqual(wind.valueAt(time), expected, RelTol=1e-12);
        end

        function windNeverBecomesNegative(testCase)
            % Cutting off low values would quietly change mean and intensity.
            settings = testCase.with("intensity", 0.5);
            settings.isRotorAveraged = false;
            testCase.verifyError(@() addTurbulence(createWindProfile("constant", 12), settings, ...
                testCase.Radius, 600), "fuzzyPitch:addTurbulence:windTooLow");
        end

        function unusableSettingsAreRejected(testCase)
            changes = { ...
                "intensity", 0
                "intensity", 10     % percent instead of a share
                "intensity", NaN
                "lengthScale", -1
                "lengthScale", [1 2]
                "coherenceDecrement", Inf
                "sampleTime", 0
                "seed", 1.5
                "seed", -1
                "seed", "one"
                "isRotorAveraged", 1
                "isEnabled", "yes"};
            for row = 1:size(changes, 1)
                settings = testCase.with(changes{row, 1}, changes{row, 2});
                testCase.verifyError(@() validateTurbulenceConfiguration(settings), ...
                    "fuzzyPitch:validateTurbulenceConfiguration:invalidValue", changes{row, 1});
            end
            testCase.verifyError(@() validateTurbulenceConfiguration(rmfield(testCase.Settings, "seed")), ...
                "fuzzyPitch:validateTurbulenceConfiguration:missingValue");
            testCase.verifyError(@() generateTurbulence(testCase.Settings, 18, 63, 0.1), ...
                "fuzzyPitch:generateTurbulence:tooShort");
        end

        function sourcesOfChanceAreIndependent(testCase)
            turbulence = randn(createRandomStream("turbulence", 1), 1e5, 1);
            noise = randn(createRandomStream("noise", 1), 1e5, 1);
            similarity = corrcoef(turbulence, noise);
            testCase.verifyEqual(similarity(1, 2), 0, AbsTol=0.015); % almost five standard errors
            testCase.verifyEqual(noise, randn(createRandomStream("noise", 1), 1e5, 1));
            testCase.verifyError(@() createRandomStream("weather", 1), "MATLAB:validators:mustBeMember");
        end
    end

    methods (Access = private)
        function settings = with(testCase, field, value)
            settings = testCase.Settings;
            settings.(field) = value;
        end

        function [time, turbulence] = generate(testCase, settings)
            [time, turbulence] = generateTurbulence(settings, 18, testCase.Radius, 600);
        end
    end
end
