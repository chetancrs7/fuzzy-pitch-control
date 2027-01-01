function responses = measureWindResponses(results, changeTimes)
%MEASUREWINDRESPONSES What followed each change of the wind.
%   RESPONSES = MEASUREWINDRESPONSES(RESULTS, CHANGETIMES) returns a table with
%   one row per change. A row covers the time from one change to the next one,
%   or to the end of the simulation.
%
%   Inputs:
%     results     - Structure from simulateClosedLoop.
%     changeTimes - Moments at which the wind starts to change (s). Use 0 for
%                   constant wind, to measure the reaction to the start values.
%
%   Columns of the table:
%     StartTime        - Start of the change (s).
%     WindSpeeds       - Wind speed before the change and at the end (m/s).
%     HighestSpeedRpm, LowestSpeedRpm - Extreme rotor speeds (rpm).
%     PeakDelay        - Time from the change to the largest speed error (s).
%     RecoveryTime     - Time from the change until the rotor speed stays within
%                        1 % of the reference (s). Zero when it never left, NaN
%                        when it did not recover.
%     PitchAnglesDeg   - Pitch angle at the change and at the end (deg).
%     LargestCommandDeg, LargestPitchRateDeg - Command and actual movement with
%                        the largest size, including the sign (deg/s).
%
%   These numbers describe one simulation. They are no rating of a controller.

arguments
    results (1,1) struct
    changeTimes (1,:) double {mustBeNonnegative}
end

changeTimes = changeTimes(changeTimes < results.time(end));
endTimes = [changeTimes(2:end), Inf];
rows = cell(numel(changeTimes), 9);
for change = 1:numel(changeTimes)
    isInside = results.time >= changeTimes(change) & results.time < endTimes(change);
    first = find(isInside, 1);
    last = find(isInside, 1, "last");
    speedError = results.speedError(isInside);
    time = results.time(isInside);
    [~, peak] = max(abs(speedError));
    section = struct("time", time, "speedError", speedError, ...
        "referenceRotorSpeed", results.referenceRotorSpeed(isInside));

    rows(change, :) = {changeTimes(change), ...
        results.windSpeed([max(first - 1, 1), last]).', ...
        max(results.rotorSpeedRpm(isInside)), min(results.rotorSpeedRpm(isInside)), ...
        time(peak) - changeTimes(change), ...
        max(findSettlingTime(section) - changeTimes(change), 0, "includenan"), ...
        results.pitchAngleDeg([first, last]).', ...
        findLargest(results.pitchRateCommandDeg(isInside)), ...
        findLargest(results.pitchRateDeg(isInside))};
end
responses = cell2table(rows, "VariableNames", ["StartTime", "WindSpeeds", ...
    "HighestSpeedRpm", "LowestSpeedRpm", "PeakDelay", "RecoveryTime", ...
    "PitchAnglesDeg", "LargestCommandDeg", "LargestPitchRateDeg"]);
end

function value = findLargest(values)
%FINDLARGEST Value with the largest size, including its sign.
[~, index] = max(abs(values));
value = values(index);
end
