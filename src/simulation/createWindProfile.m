function wind = createWindProfile(type, windSpeeds, options)
%CREATEWINDPROFILE Describe a wind speed that stays constant or changes.
%   WIND = CREATEWINDPROFILE("constant", SPEED)
%   WIND = CREATEWINDPROFILE("step", [BEFORE AFTER], StartTime=T)
%   WIND = CREATEWINDPROFILE("ramp", [BEFORE AFTER], StartTime=T, RampDuration=D)
%   WIND = CREATEWINDPROFILE("sequence", SPEEDS, StartTime=T, RampDuration=D)
%
%   A sequence contains any number of changes. SPEEDS lists the first wind speed
%   and the one after each change. T and D have one value per change. A duration
%   of zero makes the change sudden.
%
%   Inputs:
%     windSpeeds   - Wind speed averaged over the rotor (m/s), above zero. A
%                    lower second value describes decreasing wind.
%     StartTime    - Moment at which the wind changes, or starts to (s).
%     RampDuration - Time that the change takes (s).
%
%   WIND has the fields of a profile from createInputProfile. WIND.valueAt(time)
%   returns the wind speed at any time. WIND.time lists the moments at which it
%   jumps or bends, and WIND.values the wind speed from these moments on.
%
%   Example: wind that rises from 13 to 20 m/s between 10 and 50 s.
%     wind = createWindProfile("ramp", [13 20], StartTime=10, RampDuration=40);
%   Example: a sudden increase at 10 s and a slow decrease from 30 to 45 s.
%     wind = createWindProfile("sequence", [14 17 15], ...
%         StartTime=[10 30], RampDuration=[0 15]);

arguments
    type (1,1) string {mustBeMember(type, ["constant", "step", "ramp", "sequence"])}
    windSpeeds (1,:) double {mustBeReal, mustBeFinite, mustBePositive}
    options.StartTime (1,:) double = NaN
    options.RampDuration (1,:) double = NaN
end

if type == "sequence"
    wind = createSequence(windSpeeds, options.StartTime, options.RampDuration);
    return
end

neededSpeeds = 1 + (type ~= "constant");
if numel(windSpeeds) ~= neededSpeeds
    error("fuzzyPitch:createWindProfile:wrongNumberOfSpeeds", ...
        "A %s profile needs %d wind speed(s), but %d were given.", ...
        type, neededSpeeds, numel(windSpeeds));
end
if type ~= "constant"
    checkTime(options.StartTime, "StartTime", type);
end

switch type
    case "constant"
        % Every value before, between and after the two points is the same.
        wind = createInputProfile([0 1], windSpeeds * [1 1]);
    case "step"
        wind = createInputProfile([0 options.StartTime], windSpeeds, "previous");
    case "ramp"
        checkTime(options.RampDuration, "RampDuration", type);
        wind = createInputProfile(options.StartTime + [0 options.RampDuration], windSpeeds);
end
end

function checkTime(value, name, type)
%CHECKTIME Stop when a time is missing or cannot be used.
if ~isscalar(value) || ~isfinite(value) || value <= 0
    error("fuzzyPitch:createWindProfile:invalidTime", ...
        "A %s profile needs one %s of more than 0 s.", type, name);
end
end

function wind = createSequence(windSpeeds, startTimes, rampDurations)
%CREATESEQUENCE Several changes, one after the other.
changeCount = numel(windSpeeds) - 1;
if changeCount < 1 || numel(startTimes) ~= changeCount || numel(rampDurations) ~= changeCount
    error("fuzzyPitch:createWindProfile:wrongNumberOfChanges", ...
        "A sequence needs one StartTime and one RampDuration for each wind speed after the first.");
end
endTimes = startTimes + rampDurations;
isUsable = all(isfinite(endTimes)) && all(startTimes > 0) && all(rampDurations >= 0) && ...
    all(diff(startTimes) > 0) && all(startTimes(2:end) >= endTimes(1:end - 1));
if ~isUsable
    error("fuzzyPitch:createWindProfile:invalidTime", ...
        "Every change of a sequence must start after 0 s and after the end of the one before.");
end

wind.time = unique([0, startTimes, endTimes]).';
wind.method = "sequence";
wind.valueAt = @(time) evaluateSequence(time, windSpeeds, startTimes, rampDurations);
wind.values = wind.valueAt(wind.time);
end

function windSpeed = evaluateSequence(time, windSpeeds, startTimes, rampDurations)
%EVALUATESEQUENCE Wind speed of a sequence at the given times.
windSpeed = repmat(windSpeeds(1), size(time));
for change = 1:numel(startTimes)
    hasStarted = time >= startTimes(change);
    completedShare = min((time(hasStarted) - startTimes(change)) / rampDurations(change), 1);
    completedShare(isnan(completedShare)) = 1; % 0 / 0 at the moment of a sudden change
    windSpeed(hasStarted) = windSpeeds(change) * (1 - completedShare) + ...
        windSpeeds(change + 1) * completedShare;
end
end
