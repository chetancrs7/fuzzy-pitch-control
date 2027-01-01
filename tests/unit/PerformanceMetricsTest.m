classdef PerformanceMetricsTest < matlab.unittest.TestCase
    %PERFORMANCEMETRICSTEST Check every measure on signals with known answers.
    %   The signals are made by hand, so that the correct result follows from the
    %   definition and not from a simulation.

    properties
        Turbine
        Actuator
        Objective
    end

    methods (TestClassSetup)
        function initialiseProject(testCase)
            projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(projectRoot, ...
                ["config", "src/actuator", "src/evaluation", "src/simulation", "src/turbine", ...
                "src/utilities"])));
            testCase.Turbine = getTurbineParameters();
            testCase.Actuator = getPitchActuatorParameters();
            testCase.Objective = optimisationConfig().objective;
        end
    end

    methods (Test)
        function perfectRunGivesZeroEverywhere(testCase)
            metrics = testCase.measure(testCase.describeRun());
            testCase.verifyTrue(metrics.hasSettled);
            testCase.verifyTrue(metrics.isComplete);
            testCase.verifyEqual(metrics.duration, 99.9, AbsTol=1e-9);
            testCase.verifyEqual(metrics.riseTime, NaN); % there was no error to remove
            values = structfun(@double, ...
                rmfield(metrics, ["hasSettled", "isComplete", "duration", "riseTime"]));
            testCase.verifyEqual(values, zeros(size(values)), AbsTol=1e-9);
        end

        function constantErrorHasKnownMeasures(testCase)
            % 2 % too fast for 99.9 s.
            metrics = testCase.measure(testCase.describeRun(SpeedError=2));
            testCase.verifyEqual(metrics.speedRmse, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.speedMae, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.meanSpeedError, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.speedIae, 199.8, AbsTol=1e-6);
            testCase.verifyEqual(metrics.speedIse, 399.6, AbsTol=1e-6);
            testCase.verifyEqual(metrics.maxSpeedError, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.powerRmse, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.meanPowerError, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.maxPowerError, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.powerIae, 199.8, AbsTol=1e-6);
            % A constant offset is no fluctuation.
            testCase.verifyEqual(metrics.powerFluctuation, 0, AbsTol=1e-9);
        end

        function swingHasKnownRootMeanSquare(testCase)
            swing = 3 * sin(2 * pi * (0:0.1:100).' / 10);
            metrics = testCase.measure(testCase.describeRun(SpeedError=swing(1:end - 1)));
            testCase.verifyEqual(metrics.speedRmse, 3 / sqrt(2), AbsTol=1e-9);
            % The mean absolute value of a sine is 2 / pi of its height.
            testCase.verifyEqual(metrics.speedMae, 3 * 2 / pi, RelTol=1e-3);
            testCase.verifyEqual(metrics.meanSpeedError, 0, AbsTol=1e-9);
            testCase.verifyEqual(metrics.speedIse, 9 / 2 * 99.9, RelTol=1e-3);
            testCase.verifyEqual(metrics.overshoot, 3, AbsTol=0.01);
            testCase.verifyEqual(metrics.undershoot, 3, AbsTol=0.01);
        end

        function signShowsTheDirectionOfTheError(testCase)
            metrics = testCase.measure(testCase.describeRun(SpeedError=-1.5));
            testCase.verifyEqual(metrics.meanSpeedError, -1.5, AbsTol=1e-9);
            testCase.verifyEqual(metrics.meanPowerError, -1.5, AbsTol=1e-9);
            testCase.verifyEqual(metrics.speedMae, 1.5, AbsTol=1e-9);
        end

        function unequalTimeStepsDoNotChangeTheResult(testCase)
            % The same ramp from 0 to 4 %, with many values in its first half only.
            even = testCase.describeRun(SpeedError=linspace(0, 4, 1000).');
            time = [linspace(0, 49, 950), linspace(50, 99.9, 50)].';
            uneven = even;
            for name = string(fieldnames(even)).'
                uneven.(name) = interp1(even.time, double(even.(name)), time);
            end
            uneven.isAngleLimited = false(size(time));
            expected = testCase.measure(even);
            actual = testCase.measure(uneven);
            for name = ["speedRmse", "speedMae", "meanSpeedError", "speedIae", "speedIse", ...
                    "powerRmse", "powerFluctuation"]
                testCase.verifyEqual(actual.(name), expected.(name), "RelTol", 0.01, name);
            end
            % An ordinary mean would be wrong by more than a third.
            testCase.verifyLessThan(mean(uneven.speedError) / mean(even.speedError), 0.65);
        end

        function riseTimeCoversTheRangeFrom90To10Percent(testCase)
            % Falls evenly from 5 % to zero in 50 s, so 80 % of it take 40 s.
            error = max(0, 5 - 0.1 * (0:0.1:99.9).');
            metrics = testCase.measure(testCase.describeRun(SpeedError=error));
            testCase.verifyEqual(metrics.riseTime, 40, AbsTol=0.11);
            % The same from below.
            metrics = testCase.measure(testCase.describeRun(SpeedError=-error));
            testCase.verifyEqual(metrics.riseTime, 40, AbsTol=0.11);
        end

        function speedThatNeverArrivesHasNoRiseTime(testCase)
            metrics = testCase.measure(testCase.describeRun(SpeedError=linspace(5, 2, 1000).'));
            testCase.verifyEqual(metrics.riseTime, NaN);
        end

        function peakTimeCountsFromTheDisturbance(testCase)
            error = interp1([0 20 26 40 99.9], [0 0 3 0 0], (0:0.1:99.9).');
            metrics = testCase.measure(testCase.describeRun(SpeedError=error), StartTime=20);
            testCase.verifyEqual(metrics.peakTime, 6, AbsTol=1e-9);
        end

        function recoveryTimeCountsFromTheEndOfTheDisturbance(testCase)
            % The wind changes from 20 to 60 s, and the rotor needs until 65 s.
            time = (0:0.1:99.9).';
            run = testCase.describeRun(SpeedError=3 * (time >= 20 & time < 65 - 1e-9));
            metrics = testCase.measure(run, StartTime=20, DisturbanceEnd=60);
            testCase.verifyEqual(metrics.settlingTime, 45, AbsTol=1e-9);
            testCase.verifyEqual(metrics.recoveryTime, 5, AbsTol=1e-9);
            % Back in the band before the wind is steady again.
            metrics = testCase.measure(run, StartTime=20, DisturbanceEnd=70);
            testCase.verifyEqual(metrics.recoveryTime, 0);
            % Without an end, both are the same.
            metrics = testCase.measure(run, StartTime=20);
            testCase.verifyEqual(metrics.recoveryTime, metrics.settlingTime);
        end

        function overshootIgnoresTheStartValue(testCase)
            % Starts 5 % too fast, falls to -2 % and ends 0.5 % too fast.
            error = interp1([0 10 20 99.9], [5 -2 0.5 0.5], (0:0.1:99.9).');
            metrics = testCase.measure(testCase.describeRun(SpeedError=error));
            testCase.verifyEqual(metrics.maxSpeedError, 5, AbsTol=1e-9);
            testCase.verifyEqual(metrics.overshoot, 0.5, AbsTol=1e-9);
            testCase.verifyEqual(metrics.undershoot, 2, AbsTol=1e-9);
        end

        function speedThatNeverReachesTheReferenceHasNoOvershoot(testCase)
            metrics = testCase.measure(testCase.describeRun(SpeedError=linspace(5, 2, 1000).'));
            testCase.verifyEqual(metrics.overshoot, 0);
            testCase.verifyEqual(metrics.undershoot, 0);
        end

        function settlingTimeCountsFromTheDisturbance(testCase)
            % Disturbance at 20 s, and outside the band of 1 % until 35 s.
            time = (0:0.1:99.9).';
            error = 4 * (time >= 20 & time < 35 - 1e-9);
            run = testCase.describeRun(SpeedError=error);
            metrics = testCase.measure(run, StartTime=20);
            testCase.verifyEqual(metrics.settlingTime, 15, AbsTol=1e-9);
            testCase.verifyTrue(metrics.hasSettled);
            metrics = testCase.measure(run, StartTime=20, Tolerance=5);
            testCase.verifyEqual(metrics.settlingTime, 0);
        end

        function runThatNeverSettlesCountsCompletely(testCase)
            metrics = testCase.measure(testCase.describeRun(SpeedError=2), StartTime=40);
            testCase.verifyFalse(metrics.hasSettled);
            testCase.verifyEqual(metrics.settlingTime, 59.9, AbsTol=1e-9);
        end

        function everythingBeforeTheDisturbanceIsIgnored(testCase)
            error = zeros(1000, 1);
            error(1:100) = 50;
            metrics = testCase.measure(testCase.describeRun(SpeedError=error), StartTime=10);
            testCase.verifyEqual(metrics.speedRmse, 0);
        end

        function bladeTravelCountsBothDirections(testCase)
            % Up by 6 deg and down by 6 deg in 99.9 s.
            angle = interp1([0 50 99.9], [10 16 10], (0:0.1:99.9).');
            metrics = testCase.measure(testCase.describeRun(PitchAngleDeg=angle));
            testCase.verifyEqual(metrics.pitchTravel, 12, AbsTol=1e-9);
            testCase.verifyEqual(metrics.pitchTravelRate, 12 / 99.9 * 60, AbsTol=1e-9);
        end

        function pitchRateHasKnownMeasures(testCase)
            rate = repmat([3; -4], 500, 1);
            metrics = testCase.measure(testCase.describeRun(PitchRateDeg=rate));
            testCase.verifyEqual(metrics.maxPitchRate, 4);
            testCase.verifyEqual(metrics.meanPitchRate, 3.5, AbsTol=1e-9);
            testCase.verifyEqual(metrics.pitchRateRms, sqrt(12.5), AbsTol=1e-9);
            testCase.verifyEqual(metrics.rateLimitShare, 0);
            metrics = testCase.measure(testCase.describeRun(PitchRateDeg=repmat([8; 0; 0; -7.95], 250, 1)));
            testCase.verifyEqual(metrics.rateLimitShare, 50, AbsTol=1e-9);
        end

        function changesOfDirectionIgnoreTrembling(testCase)
            testCase.verifyEqual(countPitchReversals([0 2 1.95 4], 0.1), 0);
            testCase.verifyEqual(countPitchReversals([0 2 1 4], 0.1), 2);
            testCase.verifyEqual(countPitchReversals([5 5 5], 0.1), 0);
            % Small steps in one direction add up to a real movement.
            testCase.verifyEqual(countPitchReversals([0:0.05:2, 1.95:-0.05:0], 0.1), 1);
            % Ten complete swings turn around twenty times. The start at zero is no turn.
            time = linspace(0, 10, 1000);
            testCase.verifyEqual(countPitchReversals(sin(2 * pi * time), 0.1), 20);
            % The direction at the start makes no difference.
            testCase.verifyEqual(countPitchReversals(-sin(2 * pi * time), 0.1), 20);
        end

        function requestsDifferFromMovements(testCase)
            % The controller asks for 20 deg/s, and the blades turn with 8 deg/s.
            metrics = testCase.measure(testCase.describeRun(RequestDeg=-20, PitchRateDeg=-8));
            testCase.verifyEqual(metrics.requestRms, 20, AbsTol=1e-9);
            testCase.verifyEqual(metrics.requestTravelRate, 1200, AbsTol=1e-6);
            testCase.verifyEqual(metrics.pitchRateRms, 8, AbsTol=1e-9);
        end

        function requestsAndRealViolationsAreSeparate(testCase)
            % A quarter of the requests is too fast, and the blades obey the limit.
            request = repmat([0; 3; -20; 7.9], 250, 1);
            metrics = testCase.measure(testCase.describeRun(RequestDeg=request, PitchRateDeg=8));
            testCase.verifyEqual(metrics.limitRequestShare, 25);
            testCase.verifyEqual(metrics.rateViolation, 0);
            testCase.verifyEqual(metrics.angleViolation, 0);

            metrics = testCase.measure(testCase.describeRun(PitchRateDeg=9, PitchAngleDeg=-1));
            testCase.verifyEqual(metrics.rateViolation, 1, AbsTol=1e-6);
            testCase.verifyEqual(metrics.angleViolation, 1, AbsTol=1e-6);
        end

        function emptyRangeIsRejected(testCase)
            run = testCase.describeRun();
            testCase.verifyError(@() testCase.measure(run, StartTime=100), ...
                "fuzzyPitch:calculatePerformanceMetrics:emptyRange");
        end

        function missingPowerGivesNoPowerMeasures(testCase)
            complete = testCase.measure(testCase.describeRun(SpeedError=2));
            run = rmfield(testCase.describeRun(SpeedError=2), "electricalPower");
            metrics = testCase.measure(run);
            for name = ["powerRmse", "meanPowerError", "maxPowerError", "powerFluctuation", "powerIae"]
                testCase.verifyEqual(metrics.(name), NaN, name);
                metrics.(name) = complete.(name);
            end
            testCase.verifyEqual(metrics, complete); % nothing else is affected
        end

        function unusableSignalsAreRejected(testCase)
            run = testCase.describeRun();
            name = "fuzzyPitch:calculatePerformanceMetrics:";
            testCase.verifyError(@() testCase.measure(rmfield(run, "speedError")), ...
                name + "missingSignal");
            changed = run;
            changed.pitchAngleDeg(500) = NaN;
            testCase.verifyError(@() testCase.measure(changed), name + "nonFiniteValue");
            changed = run;
            changed.electricalPower(end) = Inf;
            testCase.verifyError(@() testCase.measure(changed), name + "nonFiniteValue");
            changed = run;
            changed.pitchRateDeg(end) = [];
            testCase.verifyError(@() testCase.measure(changed), name + "sizeMismatch");
            changed = run;
            changed.time(3) = changed.time(2);
            testCase.verifyError(@() testCase.measure(changed), name + "invalidTime");
        end

        function simulationThatStoppedIsReported(testCase)
            run = testCase.describeRun(SpeedError=2);
            run.isComplete = false;
            metrics = testCase.verifyWarning(@() testCase.measure(run), ...
                "fuzzyPitch:calculatePerformanceMetrics:incompleteSimulation");
            testCase.verifyFalse(metrics.isComplete);
            run.isComplete = true;
            metrics = testCase.verifyWarningFree(@() testCase.measure(run));
            testCase.verifyTrue(metrics.isComplete);
        end

        function shortRecordCanBeMeasured(testCase)
            run = structfun(@(values) values(1:2), testCase.describeRun(SpeedError=2), ...
                UniformOutput=false);
            metrics = testCase.measure(run);
            testCase.verifyEqual(metrics.speedRmse, 2, AbsTol=1e-9);
            testCase.verifyEqual(metrics.speedIae, 0.2, AbsTol=1e-9);
        end

        function onlyMeaningfulReactionsRemain(testCase)
            time = (0:0.1:99.9).';
            run = testCase.describeRun(SpeedError=max(0, 5 - 0.1 * time));
            metrics = testCase.measure(run);
            reactions = ["overshoot", "undershoot", "riseTime", "peakTime", "settlingTime", "recoveryTime"];
            listKept = @(result) reactions(arrayfun(@(name) ~isnan(result.(name)), reactions));
            testCase.verifyEqual(listKept(keepMeaningfulMeasures(metrics, "start_error")), ...
                ["overshoot", "undershoot", "riseTime", "settlingTime"]);
            testCase.verifyEqual(listKept(keepMeaningfulMeasures(metrics, "step")), ...
                ["overshoot", "undershoot", "peakTime", "settlingTime", "recoveryTime"]);
            testCase.verifyEqual(listKept(keepMeaningfulMeasures(metrics, "ramp")), ...
                ["overshoot", "undershoot", "peakTime", "recoveryTime"]);
            continuous = keepMeaningfulMeasures(metrics, "continuous");
            testCase.verifyEmpty(listKept(continuous));
            testCase.verifyEqual(continuous.speedRmse, metrics.speedRmse);
            % A rotor that has not settled has no settling time.
            metrics = testCase.measure(testCase.describeRun(SpeedError=2));
            metrics = keepMeaningfulMeasures(metrics, "step");
            testCase.verifyEqual([metrics.settlingTime, metrics.recoveryTime], [NaN NaN]);
        end

        function everyScaleCountsAsOne(testCase)
            % Measures as large as their scales must give a score of exactly 1.
            metrics = testCase.measuresAtScale();
            [score, parts] = calculateObjective(metrics, testCase.Objective);
            testCase.verifyEqual(structfun(@double, parts), ones(6, 1), AbsTol=1e-12);
            testCase.verifyEqual(score, 1, AbsTol=1e-12);
            testCase.verifyEqual(calculateObjective(metrics, testCase.Objective, false), ...
                1, AbsTol=1e-12);
        end

        function weightsDecideTheInfluence(testCase)
            objective = testCase.Objective;
            metrics = testCase.measuresAtScale();
            metrics.pitchTravelRate = 3 * metrics.pitchTravelRate;
            testCase.verifyEqual(calculateObjective(metrics, objective), ...
                1 + 2 * objective.weights.pitchActivity, AbsTol=1e-12);
            % Without the settling time, the rest shares its weight.
            testCase.verifyEqual(calculateObjective(metrics, objective, false), ...
                1 + 2 * objective.weights.pitchActivity / (1 - objective.weights.settling), ...
                AbsTol=1e-12);
        end

        function unitOfAMeasureDoesNotMatter(testCase)
            % Percent or parts per thousand must give the same score.
            objective = testCase.Objective;
            metrics = testCase.measuresAtScale();
            metrics.speedRmse = 0.4;
            expected = calculateObjective(metrics, objective);
            metrics.speedRmse = 10 * metrics.speedRmse;
            objective.scales.speed = 10 * objective.scales.speed;
            testCase.verifyEqual(calculateObjective(metrics, objective), expected, AbsTol=1e-12);
        end

        function weightsAddUpToOne(testCase)
            testCase.verifyEqual(sum(structfun(@double, testCase.Objective.weights)), 1, AbsTol=1e-12);
        end

        function unusableObjectivesAreRejected(testCase)
            metrics = testCase.measuresAtScale();
            objective = testCase.Objective;
            objective.scales.power = 0;
            testCase.verifyError(@() calculateObjective(metrics, objective), ...
                "fuzzyPitch:calculateObjective:invalidValue");
            objective = testCase.Objective;
            objective.weights.speed = -1;
            testCase.verifyError(@() calculateObjective(metrics, objective), ...
                "fuzzyPitch:calculateObjective:invalidValue");
            objective = testCase.Objective;
            objective.weights = rmfield(objective.weights, "limits");
            testCase.verifyError(@() calculateObjective(metrics, objective), ...
                "fuzzyPitch:calculateObjective:missingValue");
            metrics.speedRmse = NaN;
            testCase.verifyError(@() calculateObjective(metrics, testCase.Objective), ...
                "fuzzyPitch:calculateObjective:undefinedMeasure");
        end
    end

    methods
        function metrics = measure(testCase, run, varargin)
            metrics = calculatePerformanceMetrics(run, testCase.Turbine, testCase.Actuator, varargin{:});
        end

        function metrics = measuresAtScale(testCase)
            % Only the measures that the objective uses.
            scales = testCase.Objective.scales;
            metrics = struct("speedRmse", scales.speed, "overshoot", scales.overshoot, ...
                "settlingTime", scales.settling, "powerFluctuation", scales.power, ...
                "pitchTravelRate", scales.pitchActivity, ...
                "limitRequestShare", scales.limits / 2, "angleLimitShare", scales.limits / 2);
        end

        function run = describeRun(testCase, signals)
            %DESCRIBERUN Signals of a made-up simulation with 1000 values in 99.9 s.
            arguments
                testCase
                signals.SpeedError (:,1) double = 0     % % of the reference
                signals.PitchAngleDeg (:,1) double = 10
                signals.PitchRateDeg (:,1) double = 0
                signals.RequestDeg (:,1) double = 0
            end
            fill = @(values) values .* ones(1000, 1);
            reference = testCase.Turbine.ratedRotorSpeed;
            run.time = (0:999).' / 10;
            run.referenceRotorSpeed = fill(reference);
            run.speedError = fill(signals.SpeedError) / 100 * reference;
            % With a constant torque, power follows the speed.
            run.electricalPower = testCase.Turbine.ratedElectricalPower * ...
                (1 + fill(signals.SpeedError) / 100);
            run.pitchAngleDeg = fill(signals.PitchAngleDeg);
            run.pitchRateDeg = fill(signals.PitchRateDeg);
            run.controllerOutputDeg = fill(signals.RequestDeg);
            run.isAngleLimited = false(1000, 1);
        end
    end
end
