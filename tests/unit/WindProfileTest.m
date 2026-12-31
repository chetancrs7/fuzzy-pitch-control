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

        function unusableProfilesAreRejected(testCase)
            wrongNumber = "fuzzyPitch:createWindProfile:wrongNumberOfSpeeds";
            invalidTime = "fuzzyPitch:createWindProfile:invalidTime";
            testCase.verifyError(@() createWindProfile("constant", [14 16]), wrongNumber);
            testCase.verifyError(@() createWindProfile("step", 14, StartTime=5), wrongNumber);
            testCase.verifyError(@() createWindProfile("step", [14 16]), invalidTime);
            testCase.verifyError(@() createWindProfile("step", [14 16], StartTime=0), invalidTime);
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
