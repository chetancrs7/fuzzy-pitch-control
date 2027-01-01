function wind = createWindProfile(type, windSpeeds, options)
%CREATEWINDPROFILE Describe a constant, stepping or ramping wind speed.
%   WIND = CREATEWINDPROFILE("constant", SPEED)
%   WIND = CREATEWINDPROFILE("step", [BEFORE AFTER], StartTime=T)
%   WIND = CREATEWINDPROFILE("ramp", [BEFORE AFTER], StartTime=T, RampDuration=D)
%
%   Inputs:
%     windSpeeds   - Wind speed averaged over the rotor (m/s), above zero. A
%                    lower second value describes decreasing wind.
%     StartTime    - Moment at which the wind changes, or starts to (s).
%     RampDuration - Time that the change takes (s).
%
%   WIND is a profile from createInputProfile. WIND.valueAt(time) returns the
%   wind speed at any time.
%
%   Example: wind that rises from 13 to 20 m/s between 10 and 50 s.
%     wind = createWindProfile("ramp", [13 20], StartTime=10, RampDuration=40);

arguments
    type (1,1) string {mustBeMember(type, ["constant", "step", "ramp"])}
    windSpeeds (1,:) double {mustBeReal, mustBeFinite, mustBePositive}
    options.StartTime (1,1) double = NaN
    options.RampDuration (1,1) double = NaN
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
if ~isfinite(value) || value <= 0
    error("fuzzyPitch:createWindProfile:invalidTime", ...
        "A %s profile needs a %s of more than 0 s.", type, name);
end
end
