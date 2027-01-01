classdef WindProfileTest < matlab.unittest.TestCase
    %WINDPROFILETEST Check the wind profiles and the configured scenarios.

    methods (TestClassSetup)
        function addSourceFolders(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/simulation", "src/utilities"])));
        end
    end

    methods (Test)
        function constantWindNeverChanges(testCase)
            wind = createWindProfile("constant", 18);
            testCase.verifyEqual(wind.valueAt([0; 0.5; 1; 1000]), 18 * ones(4, 1));
        end

        function stepChangesExactlyAtTheStartTime(testCase)
            wind = createWindProfile("step", [14 16], StartTime=10);
            testCase.verifyEqual(wind.valueAt([0; 10 - 1e-6; 10; 50]), [14; 14; 16; 16]);
        end

        function rampChangesEvenly(testCase)
            wind = createWindProfile("ramp", [13 20], StartTime=10, RampDuration=40);
            testCase.verifyEqual(wind.valueAt([0; 10; 30; 50; 80]), [13; 13; 16.5; 20; 20], ...
                AbsTol=1e-12);
        end

        function windCanDecrease(testCase)
            wind = createWindProfile("ramp", [20 13], StartTime=10, RampDuration=40);
            testCase.verifyEqual(wind.valueAt([0; 30; 80]), [20; 16.5; 13], AbsTol=1e-12);
        end

        function sequenceCombinesJumpsAndRamps(testCase)
            wind = createWindProfile("sequence", [14 17 15], StartTime=[10 30], RampDuration=[0 15]);
            testCase.verifyEqual(wind.valueAt([0; 10 - 1e-6; 10; 30; 37.5; 45; 90]), ...
                [14; 14; 17; 17; 16; 15; 15], AbsTol=1e-12);
            testCase.verifyEqual(wind.time, [0; 10; 30; 45]);
            testCase.verifyEqual(wind.values, [14; 17; 17; 15]);
            testCase.verifySize(wind.valueAt(0:5), [1 6]);
        end

        function sequenceAgreesWithStepAndRamp(testCase)
            time = (0:0.25:80).';
            step = createWindProfile("step", [14 16], StartTime=10);
            ramp = createWindProfile("ramp", [20 13], StartTime=10, RampDuration=40);
            oneJump = createWindProfile("sequence", [14 16], StartTime=10, RampDuration=0);
            oneRamp = createWindProfile("sequence", [20 13], StartTime=10, RampDuration=40);
            testCase.verifyEqual(oneJump.valueAt(time), step.valueAt(time));
            testCase.verifyEqual(oneRamp.valueAt(time), ramp.valueAt(time), AbsTol=1e-12);
        end

        function changesMayFollowWithoutPause(testCase)
            wind = createWindProfile("sequence", [14 18 15], StartTime=[5 10], RampDuration=[5 0]);
            testCase.verifyEqual(wind.valueAt([7.5; 10 - 1e-9; 10]), [16; 18; 15], AbsTol=1e-6);
        end

        function unusableSequencesAreRejected(testCase)
            create = @(speeds, startTimes, durations) createWindProfile( ...
                "sequence", speeds, StartTime=startTimes, RampDuration=durations);
            wrongNumber = "fuzzyPitch:createWindProfile:wrongNumberOfChanges";
            invalidTime = "fuzzyPitch:createWindProfile:invalidTime";
            testCase.verifyError(@() create(14, 5, 0), wrongNumber);
            testCase.verifyError(@() create([14 16 15], 5, 0), wrongNumber);
            testCase.verifyError(@() create([14 16 15], [5 10], 0), wrongNumber);
            testCase.verifyError(@() create([14 16 15], [10 5], [0 0]), invalidTime);
            testCase.verifyError(@() create([14 16 15], [5 10], [6 0]), invalidTime);
            testCase.verifyError(@() create([14 16], 0, 0), invalidTime);
            testCase.verifyError(@() create([14 16], 5, -1), invalidTime);
            testCase.verifyError(@() create([14 16], NaN, 0), invalidTime);
        end

        function unusableProfilesAreRejected(testCase)
            wrongNumber = "fuzzyPitch:createWindProfile:wrongNumberOfSpeeds";
            invalidTime = "fuzzyPitch:createWindProfile:invalidTime";
            testCase.verifyError(@() createWindProfile("constant", [14 16]), wrongNumber);
            testCase.verifyError(@() createWindProfile("step", 14, StartTime=5), wrongNumber);
            testCase.verifyError(@() createWindProfile("step", [14 16]), invalidTime);
            testCase.verifyError(@() createWindProfile("step", [14 16], StartTime=0), invalidTime);
            testCase.verifyError(@() createWindProfile("step", [14 16], StartTime=[5 10]), invalidTime);
            testCase.verifyError(@() createWindProfile("ramp", [14 16], StartTime=5), invalidTime);
            testCase.verifyError(@() createWindProfile("constant", 0), ...
                "MATLAB:validators:mustBePositive");
            testCase.verifyError(@() createWindProfile("constant", NaN), ...
                "MATLAB:validators:mustBeFinite");
        end

        function everyScenarioGivesAboveRatedWind(testCase)
            % The model must not be used below rated wind speed.
            ratedWindSpeed = turbineConfig().reference.ratedWindSpeed;
            cutOutWindSpeed = turbineConfig().reference.cutOutWindSpeed;
            for scenario = simulationConfig().scenarios
                wind = createWindProfile(scenario.windType, scenario.windSpeeds, ...
                    StartTime=scenario.startTime, RampDuration=scenario.rampDuration);
                values = wind.valueAt((0:0.1:scenario.duration).');
                testCase.verifyGreaterThan(min(values), ratedWindSpeed, scenario.name);
                testCase.verifyLessThanOrEqual(max(values), cutOutWindSpeed, scenario.name);
            end
        end

        function scenarioNamesAreUniqueFieldNames(testCase)
            names = [simulationConfig().scenarios.name];
            testCase.verifyEqual(numel(unique(names)), numel(names));
            testCase.verifyTrue(all(arrayfun(@isvarname, names)));
        end
    end
end
