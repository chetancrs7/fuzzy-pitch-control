function profile = createInputProfile(time, values, method)
%CREATEINPUTPROFILE Describe an input that changes over time.
%   PROFILE = CREATEINPUTPROFILE(TIME, VALUES) connects the points with
%   straight lines, which suits ramps and measured or turbulent wind.
%
%   PROFILE = CREATEINPUTPROFILE(TIME, VALUES, "previous") holds each value
%   until the next point, which gives exact steps.
%
%   Inputs:
%     time   - Increasing times (s), at least two.
%     values - One value per time, for example wind speed (m/s) or blade
%              pitch angle (rad).
%
%   Before the first and after the last point, the nearest value is held.
%   PROFILE.valueAt is a function that returns the value at any time.
%
%   Example: 14 m/s that steps up to 15 m/s after 20 s.
%     wind = createInputProfile([0 20], [14 15], "previous");
%     wind.valueAt(30)

arguments
    time (:,1) double {mustBeFinite}
    values (:,1) double {mustBeFinite}
    method (1,1) string {mustBeMember(method, ["linear", "previous"])} = "linear"
end

if numel(time) < 2 || numel(time) ~= numel(values)
    error("fuzzyPitch:createInputProfile:sizeMismatch", ...
        "Give at least two times and exactly one value for each time.");
end
if ~issorted(time, "strictascend")
    error("fuzzyPitch:createInputProfile:timeNotIncreasing", ...
        "The times must increase from one point to the next.");
end

interpolant = griddedInterpolant(time, values, char(method), 'nearest');

profile.time = time;
profile.values = values;
profile.method = method;
profile.valueAt = @(queryTime) interpolant(queryTime);
end
