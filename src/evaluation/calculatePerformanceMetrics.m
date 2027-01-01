function metrics = calculatePerformanceMetrics(results, turbine, actuator, options)
%CALCULATEPERFORMANCEMETRICS Measure how well one simulation went.
%   METRICS = CALCULATEPERFORMANCEMETRICS(RESULTS, TURBINE, ACTUATOR) returns a
%   structure of numbers. All speeds are actual speeds of the rotor, never measured
%   ones, so a wrong sensor cannot make a result look good. Formulas and limits are
%   in docs/validation/performance_metrics.md.
%
%   Inputs:
%     results  - Structure from simulateExperiment or simulateClosedLoop. Only the
%                signal electricalPower may be missing. Its measures are then NaN.
%     turbine  - Structure from getTurbineParameters.
%     actuator - Structure from getPitchActuatorParameters.
%
%   Optional name-value inputs:
%     StartTime      - Moment of the disturbance (s). Everything before it is
%                      ignored. Default: 0.
%     DisturbanceEnd - Moment at which the disturbance is over (s), such as the end
%                      of a wind ramp. Default: StartTime.
%     Tolerance      - Half width of the band around the reference in which the
%                      rotor counts as settled (% of the reference). Default: 1.
%     ReversalTolerance - Smallest counted movement in the other direction (deg).
%                      Default: 0.1, see comparisonConfig.
%
%   Rotor speed, in % of the reference unless stated otherwise:
%     speedRmse      - Root mean square error. Large errors count more.
%     speedMae       - Mean absolute error. All errors count the same.
%     speedIae       - Integral of the absolute error (% * s).
%     speedIse       - Integral of the squared error (%^2 * s).
%     maxSpeedError  - Largest error in either direction.
%     meanSpeedError - Mean error with its sign. Positive means too fast.
%   Reaction to a disturbance. keepMeaningfulMeasures says when they have a meaning:
%     overshoot      - Largest speed above the reference after the disturbance (%).
%                      If the rotor starts away from the reference, counting begins
%                      when it first reaches it. Otherwise the start value would be
%                      counted, which no controller can change.
%     undershoot     - The same below the reference.
%     riseTime       - Time in which an error at the start shrinks from 90 to 10 %
%                      of its size (s). NaN without an error at the start.
%     peakTime       - Time from the disturbance to the largest error (s).
%     settlingTime   - Time from the disturbance until the speed stays within the
%                      band (s). Zero if it never leaves, and the complete remaining
%                      time if it does not settle.
%     recoveryTime   - The same, counted from the end of the disturbance.
%     hasSettled     - False if the speed is outside the band at the end.
%   Electrical power, in % of rated power unless stated otherwise:
%     powerRmse        - Root mean square deviation from rated power.
%     meanPowerError   - Mean deviation with its sign.
%     maxPowerError    - Largest deviation in either direction.
%     powerFluctuation - Standard deviation, which ignores a constant offset.
%     powerIae         - Integral of the absolute deviation (% * s).
%   Actual movement of the blades:
%     pitchTravel     - Distance turned in both directions (deg).
%     pitchTravelRate - The same per minute (deg/min).
%     maxPitchRate, meanPitchRate - Largest and mean absolute pitch rate (deg/s).
%     pitchRateRms    - Root mean square of the pitch rate (deg/s).
%     pitchAngleSpread - Standard deviation of the pitch angle (deg).
%     pitchReversals  - Changes of direction, see countPitchReversals.
%     pitchReversalRate - The same per minute.
%     rateLimitShare  - Share of the time in which the blades turn with at least
%                       99 % of the fastest pitch rate (%). With its delay, the
%                       actuator never reaches the limit completely.
%     angleLimitShare - Share of the time at an angle limit (%).
%   Requests of the controller, before its own limit:
%     limitRequestShare - Share of the time in which it asks for the fastest pitch
%                         rate or more (%).
%     requestRms        - Root mean square of the requested pitch rate (deg/s).
%     requestTravelRate - Distance that the blades would turn per minute if they
%                         followed every request at once (deg/min).
%   Checks:
%     rateViolation, angleViolation - How far the blades really exceeded a limit
%                         (deg/s and deg). The actuator prevents this, so anything
%                         but zero means an error in the simulation.
%     duration          - Time that the measures cover (s).
%     isComplete        - False if the simulation stopped early. A warning says so,
%                         because the measures then describe only the first part.
%
%   Means weight every value with the time that it stands for, so the time steps
%   may have different lengths. Missing, infinite or unordered values are errors.

arguments
    results (1,1) struct
    turbine (1,1) struct
    actuator (1,1) struct
    options.StartTime (1,1) double {mustBeFinite, mustBeNonnegative} = 0
    options.DisturbanceEnd (1,1) double {mustBeNonnegative} = 0
    options.Tolerance (1,1) double {mustBeFinite, mustBePositive} = 1
    options.ReversalTolerance (1,1) double {mustBeFinite, mustBeNonnegative} = 0.1
end

checkSignals(results);
isUsed = results.time >= options.StartTime;
if nnz(isUsed) < 2
    error("fuzzyPitch:calculatePerformanceMetrics:emptyRange", ...
        "The simulation has no data after the disturbance at %g s.", options.StartTime);
end
time = results.time(isUsed);

speedError = 100 * results.speedError(isUsed) ./ results.referenceRotorSpeed(isUsed);
metrics = measureSpeed(time, speedError);
metrics = measureReaction(metrics, time, speedError, options);

powerError = NaN(size(time));
if isfield(results, "electricalPower")
    powerError = 100 * (results.electricalPower(isUsed) / turbine.ratedElectricalPower - 1);
end
metrics = measurePower(metrics, time, powerError);

metrics = measureBlades(metrics, time, results.pitchAngleDeg(isUsed), ...
    results.pitchRateDeg(isUsed), results.isAngleLimited(isUsed), actuator, options);
metrics = measureRequests(metrics, time, results.controllerOutputDeg(isUsed), actuator);

metrics.duration = time(end) - time(1);
metrics.isComplete = true;
if isfield(results, "isComplete") && ~results.isComplete
    metrics.isComplete = false;
    warning("fuzzyPitch:calculatePerformanceMetrics:incompleteSimulation", ...
        "The simulation stopped after %.1f s, so the measures describe only the part before.", ...
        time(end));
end
end

function checkSignals(results)
%CHECKSIGNALS Stop when a needed signal is missing or has unusable values.
%   Replacing a missing value with zero would look like perfect control.
needed = ["time", "speedError", "referenceRotorSpeed", "pitchAngleDeg", "pitchRateDeg", ...
    "controllerOutputDeg", "isAngleLimited"];
isMissing = ~isfield(results, needed);
if any(isMissing)
    error("fuzzyPitch:calculatePerformanceMetrics:missingSignal", ...
        "The results contain no signal called %s.", join(needed(isMissing), ", "));
end
present = needed;
if isfield(results, "electricalPower")
    present(end + 1) = "electricalPower";
end
for name = present
    values = results.(name);
    if ~iscolumn(values) || numel(values) ~= numel(results.time)
        error("fuzzyPitch:calculatePerformanceMetrics:sizeMismatch", ...
            "The signal %s must be a column with one value for each of the %d times.", ...
            name, numel(results.time));
    end
    if ~all(isfinite(values))
        error("fuzzyPitch:calculatePerformanceMetrics:nonFiniteValue", ...
            "The signal %s contains NaN or Inf, so the simulation cannot be measured.", name);
    end
end
if any(diff(results.time) <= 0)
    error("fuzzyPitch:calculatePerformanceMetrics:invalidTime", ...
        "The time must increase from one row to the next.");
end
end

function metrics = measureSpeed(time, speedError)
%MEASURESPEED Size of the speed error over the whole time.
metrics.speedRmse = sqrt(averageOverTime(time, speedError .^ 2));
metrics.speedMae = averageOverTime(time, abs(speedError));
metrics.speedIae = trapz(time, abs(speedError));
metrics.speedIse = trapz(time, speedError .^ 2);
metrics.maxSpeedError = max(abs(speedError));
metrics.meanSpeedError = averageOverTime(time, speedError);
end

function metrics = measureReaction(metrics, time, speedError, options)
%MEASUREREACTION What happens after the disturbance, and how long it takes.
[metrics.overshoot, metrics.undershoot] = findOvershoot(speedError, options.Tolerance);
metrics.riseTime = findRiseTime(time, speedError, options.Tolerance);
[~, peak] = max(abs(speedError));
metrics.peakTime = time(peak) - time(1);

% Last moment outside the band. The next value is the first one that stays inside.
lastOutside = find(abs(speedError) > options.Tolerance, 1, "last");
metrics.hasSettled = isempty(lastOutside) || lastOutside < numel(time);
insideSince = time(1);
if ~isempty(lastOutside)
    insideSince = time(min(lastOutside + 1, numel(time)));
end
metrics.settlingTime = insideSince - time(1);
metrics.recoveryTime = max(0, insideSince - max(time(1), options.DisturbanceEnd));
end

function [overshoot, undershoot] = findOvershoot(speedError, tolerance)
%FINDOVERSHOOT Largest error above and below the reference (%).
if abs(speedError(1)) > tolerance
    firstCrossing = find(speedError * sign(speedError(1)) <= 0, 1);
    speedError = speedError(firstCrossing:end); % empty if it never gets there
end
overshoot = max([0; speedError]);
undershoot = max([0; -speedError]);
end

function riseTime = findRiseTime(time, speedError, tolerance)
%FINDRISETIME Time in which the error at the start shrinks from 90 to 10 % (s).
riseTime = NaN;
if abs(speedError(1)) <= tolerance
    return
end
remaining = speedError / speedError(1);
begin = find(remaining <= 0.9, 1);
finish = find(remaining <= 0.1, 1);
if ~isempty(finish)
    riseTime = time(finish) - time(begin);
end
end

function metrics = measurePower(metrics, time, powerError)
%MEASUREPOWER Deviation of the electrical power from rated power. NaN stays NaN.
metrics.powerRmse = sqrt(averageOverTime(time, powerError .^ 2));
metrics.meanPowerError = averageOverTime(time, powerError);
metrics.maxPowerError = max(abs(powerError));
metrics.powerFluctuation = calculateSpread(time, powerError);
metrics.powerIae = trapz(time, abs(powerError));
end

function metrics = measureBlades(metrics, time, pitchAngleDeg, pitchRateDeg, isAngleLimited, ...
    actuator, options)
%MEASUREBLADES What the blades really did.
minutes = (time(end) - time(1)) / 60;
fastestRateDeg = rad2deg(actuator.maxPitchRate);
rounding = 1e-9;
metrics.pitchTravel = sum(abs(diff(pitchAngleDeg)));
metrics.pitchTravelRate = metrics.pitchTravel / minutes;
metrics.maxPitchRate = max(abs(pitchRateDeg));
metrics.meanPitchRate = averageOverTime(time, abs(pitchRateDeg));
metrics.pitchRateRms = sqrt(averageOverTime(time, pitchRateDeg .^ 2));
metrics.pitchAngleSpread = calculateSpread(time, pitchAngleDeg);
metrics.pitchReversals = countPitchReversals(pitchAngleDeg, options.ReversalTolerance);
metrics.pitchReversalRate = metrics.pitchReversals / minutes;
metrics.rateLimitShare = 100 * averageOverTime(time, abs(pitchRateDeg) >= 0.99 * fastestRateDeg);
metrics.angleLimitShare = 100 * averageOverTime(time, isAngleLimited);
metrics.rateViolation = max([0; abs(pitchRateDeg) - fastestRateDeg - rounding]);
metrics.angleViolation = max([0; ...
    rad2deg(actuator.minPitchAngle) - pitchAngleDeg - rounding; ...
    pitchAngleDeg - rad2deg(actuator.maxPitchAngle) - rounding]);
end

function metrics = measureRequests(metrics, time, requestDeg, actuator)
%MEASUREREQUESTS What the controller asked for. The PID controller limits its own
%   command, so the request is taken from before that limit. The tolerance covers
%   rounding.
fastestRateDeg = rad2deg(actuator.maxPitchRate);
isAtLimit = abs(requestDeg) >= fastestRateDeg * (1 - 1e-9);
metrics.limitRequestShare = 100 * averageOverTime(time, isAtLimit);
metrics.requestRms = sqrt(averageOverTime(time, requestDeg .^ 2));
metrics.requestTravelRate = 60 * averageOverTime(time, abs(requestDeg));
end

function average = averageOverTime(time, values)
%AVERAGEOVERTIME Mean in which every value counts for the time around it.
%   With equal time steps, this is the ordinary mean.
average = sum(gradient(time) .* values) / sum(gradient(time));
end

function spread = calculateSpread(time, values)
%CALCULATESPREAD Standard deviation with the same weights, equal to std for equal steps.
count = numel(values);
spread = sqrt(averageOverTime(time, (values - averageOverTime(time, values)) .^ 2) * ...
    count / (count - 1));
end
