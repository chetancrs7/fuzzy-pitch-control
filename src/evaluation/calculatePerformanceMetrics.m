function metrics = calculatePerformanceMetrics(results, turbine, actuator, options)
%CALCULATEPERFORMANCEMETRICS Measure how well one simulation went.
%   METRICS = CALCULATEPERFORMANCEMETRICS(RESULTS, TURBINE, ACTUATOR) returns a
%   structure of numbers. Every number is zero in a perfect simulation and grows
%   when the result gets worse. All speeds are actual speeds of the rotor, never
%   measured ones, so a wrong sensor cannot make a result look good.
%
%   Inputs:
%     results  - Structure from simulateExperiment or simulateClosedLoop.
%     turbine  - Structure from getTurbineParameters.
%     actuator - Structure from getPitchActuatorParameters.
%
%   Optional name-value inputs:
%     StartTime - Moment of the disturbance (s). Everything before it is ignored.
%                 Default: 0.
%     Tolerance - Half width of the band around the reference in which the rotor
%                 counts as settled (% of the reference). Default: 1.
%
%   Rotor speed, in % of the reference unless stated otherwise:
%     speedRmse     - Root mean square error. Large errors count more.
%     speedIae      - Integral of the absolute error (% * s).
%     maxSpeedError - Largest error in either direction.
%     overshoot     - Largest speed above the reference after the disturbance. If
%                     the rotor starts away from the reference, counting begins
%                     when it first reaches it. Otherwise the start value would be
%                     counted, which no controller can change.
%     undershoot    - The same below the reference.
%     settlingTime  - Time from the disturbance until the speed stays within the
%                     band (s). Zero if it never leaves, and the complete
%                     remaining time if it does not settle.
%     hasSettled    - False if the speed is outside the band at the end.
%   Electrical power, in % of rated power:
%     powerRmse        - Root mean square deviation from rated power.
%     powerFluctuation - Standard deviation, which ignores a constant offset.
%   Blades:
%     pitchTravel     - Distance turned in both directions (deg).
%     pitchTravelRate - The same per minute (deg/min).
%     pitchRateRms    - Root mean square of the actual pitch rate (deg/s).
%     pitchAngleSpread - Standard deviation of the pitch angle (deg).
%   Limits:
%     limitRequestShare - Share of the time in which the controller asks for the
%                         fastest pitch rate or more, before its own limit (%).
%     angleLimitShare   - Share of the time at an angle limit (%).
%     rateViolation, angleViolation - How far the blades really exceeded a limit
%                         (deg/s and deg). The actuator prevents this, so anything
%                         but zero means an error in the simulation.

arguments
    results (1,1) struct
    turbine (1,1) struct
    actuator (1,1) struct
    options.StartTime (1,1) double {mustBeFinite, mustBeNonnegative} = 0
    options.Tolerance (1,1) double {mustBeFinite, mustBePositive} = 1
end

isUsed = results.time >= options.StartTime;
if nnz(isUsed) < 2
    error("fuzzyPitch:calculatePerformanceMetrics:emptyRange", ...
        "The simulation has no data after the disturbance at %g s.", options.StartTime);
end
time = results.time(isUsed);
duration = time(end) - time(1);

% --- Rotor speed ---
speedError = 100 * results.speedError(isUsed) ./ results.referenceRotorSpeed(isUsed);
metrics.speedRmse = sqrt(mean(speedError .^ 2));
metrics.speedIae = trapz(time, abs(speedError));
metrics.maxSpeedError = max(abs(speedError));
[metrics.overshoot, metrics.undershoot] = findOvershoot(speedError, options.Tolerance);
[metrics.settlingTime, metrics.hasSettled] = findSettling(time, speedError, options.Tolerance);

% --- Electrical power ---
powerError = 100 * (results.electricalPower(isUsed) / turbine.ratedElectricalPower - 1);
metrics.powerRmse = sqrt(mean(powerError .^ 2));
metrics.powerFluctuation = std(powerError);

% --- Blades ---
pitchAngleDeg = results.pitchAngleDeg(isUsed);
metrics.pitchTravel = sum(abs(diff(pitchAngleDeg)));
metrics.pitchTravelRate = metrics.pitchTravel / duration * 60;
metrics.pitchRateRms = sqrt(mean(results.pitchRateDeg(isUsed) .^ 2));
metrics.pitchAngleSpread = std(pitchAngleDeg);

% --- Limits ---
% The PID controller limits its own command, so the request is taken from before
% that limit. The tolerance covers rounding.
fastestRateDeg = rad2deg(actuator.maxPitchRate);
rounding = 1e-9;
requestDeg = abs(results.controllerOutputDeg(isUsed));
metrics.limitRequestShare = 100 * mean(requestDeg >= fastestRateDeg * (1 - rounding));
metrics.angleLimitShare = 100 * mean(results.isAngleLimited(isUsed));
metrics.rateViolation = max([0; abs(results.pitchRateDeg(isUsed)) - fastestRateDeg - rounding]);
metrics.angleViolation = max([0; ...
    rad2deg(actuator.minPitchAngle) - pitchAngleDeg - rounding; ...
    pitchAngleDeg - rad2deg(actuator.maxPitchAngle) - rounding]);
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

function [settlingTime, hasSettled] = findSettling(time, speedError, tolerance)
%FINDSETTLING Time from the first value until the error stays within the band.
lastOutside = find(abs(speedError) > tolerance, 1, "last");
hasSettled = isempty(lastOutside) || lastOutside < numel(time);
if isempty(lastOutside)
    settlingTime = 0;
elseif hasSettled
    settlingTime = time(lastOutside + 1) - time(1);
else
    settlingTime = time(end) - time(1);
end
end
